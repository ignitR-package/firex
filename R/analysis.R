# =============================================================================
# Analysis (module D): West-wide benchmarks, layer statistics, extraction by
# place, classification, hotspots, values relative to the West, correlations
# and raster -> data.frame conversion.
#
# Conventions
# * Inputs are terra SpatRasters whose layer names are WRI layer ids (as
#   returned by wri_get()); functions also work on any other raster, except
#   where a WRI id is needed (wri_relative(benchmark = "west")).
# * Large rasters are never pulled into memory whole: exact counts and means
#   come from terra::global() (streamed) and quantiles from a regular sample
#   of at most `max_cells` cells.
# * Network access only happens through .wri_analysis_fetch() (-> wri_get()),
#   one place to mock in tests.
# =============================================================================

# -----------------------------------------------------------------------------
# Cross-module adapter
# -----------------------------------------------------------------------------

#' Fetch layers for an area (module C), masked to the geometry
#'
#' Thin wrapper so analysis code has one network entry point to mock.
#' @keywords internal
#' @noRd
.wri_analysis_fetch <- function(ids, aoi = NULL, aoi_crs = NULL, res = NULL,
                                mask = TRUE, quiet = TRUE) {
  wri_get(ids, aoi = aoi, aoi_crs = aoi_crs, mask = mask, res = res,
          quiet = quiet)
}

# -----------------------------------------------------------------------------
# Small shared helpers
# -----------------------------------------------------------------------------

#' Stop unless `x` is a SpatRaster with at least `min_layers` layers
#' @keywords internal
#' @noRd
.wri_check_raster <- function(x, arg = "x", min_layers = 1L) {
  if (!inherits(x, "SpatRaster")) {
    stop("`", arg, "` must be a terra SpatRaster (e.g. from wri_get()), not ",
         class(x)[1], ".", call. = FALSE)
  }
  if (terra::nlyr(x) < min_layers) {
    stop("`", arg, "` needs at least ", min_layers, " layer",
         if (min_layers > 1L) "s", " (it has ", terra::nlyr(x), ").",
         call. = FALSE)
  }
  invisible(TRUE)
}

#' Validate a single positive number (Inf allowed when `inf_ok`)
#' @keywords internal
#' @noRd
.wri_check_count <- function(x, arg, inf_ok = FALSE) {
  ok <- is.numeric(x) && length(x) == 1L && !is.na(x) && x >= 1 &&
    (inf_ok || is.finite(x))
  if (!ok) {
    stop("`", arg, "` must be a single number >= 1",
         if (inf_ok) " (or Inf)", ".", call. = FALSE)
  }
  invisible(TRUE)
}

#' Non-missing values of one raster layer, sampled when large
#'
#' @param r Single-layer SpatRaster.
#' @param max_cells Read every cell up to this many; otherwise a regular
#'   sample of about `max_cells` cells.
#' @return list(values = finite values, n_cells = total cells,
#'   sampled = logical)
#' @keywords internal
#' @noRd
.wri_layer_values <- function(r, max_cells = 1e7) {
  n <- terra::ncell(r)
  if (n <= max_cells) {
    v <- terra::values(r, mat = FALSE)
    sampled <- FALSE
  } else {
    s <- terra::spatSample(r, size = max_cells, method = "regular",
                           na.rm = FALSE, as.df = TRUE)
    v <- s[[1]]
    sampled <- TRUE
  }
  if (is.factor(v)) v <- as.integer(v)
  v <- as.numeric(v)
  list(values = v[is.finite(v)], n_cells = n, sampled = sampled)
}

#' Mean / sd / min / max / quantiles of a numeric vector of valid values
#' @keywords internal
#' @noRd
.wri_describe_values <- function(v, probs = c(0.25, 0.5, 0.75)) {
  n <- length(v)
  q <- if (n) stats::quantile(v, probs, names = FALSE, type = 7) else
    rep(NA_real_, length(probs))
  list(
    n = n,
    mean = if (n) mean(v) else NA_real_,
    sd = if (n > 1L) stats::sd(v) else NA_real_,
    min = if (n) min(v) else NA_real_,
    max = if (n) max(v) else NA_real_,
    q = q
  )
}

#' Column names for quantiles: 0.1 -> "q10", 0.025 -> "q2.5"
#' @keywords internal
#' @noRd
.wri_q_names <- function(probs) {
  paste0("q", sub("\\.?0+$", "", formatC(probs * 100, format = "f",
                                          digits = 2)))
}

#' West-wide median for layer ids (NA where no benchmark); never errors
#' @keywords internal
#' @noRd
.wri_west_median <- function(ids) {
  b <- tryCatch(wri_benchmarks(), error = function(e) NULL)
  if (is.null(b)) return(rep(NA_real_, length(ids)))
  b$median[match(tolower(ids), tolower(b$id))]
}

#' Approximate West-wide percentile of values from benchmark quantiles
#'
#' Linear interpolation through (min, 0), (q10, 10), (q25, 25),
#' (median, 50), (q75, 75), (q90, 90), (max, 100).
#' @param value Numeric vector (native units).
#' @param b Benchmark rows aligned with `value` (data.frame).
#' @keywords internal
#' @noRd
.wri_west_percentile <- function(value, b) {
  cols <- c("min", "q10", "q25", "median", "q75", "q90", "max")
  pct <- c(0, 10, 25, 50, 75, 90, 100)
  vapply(seq_along(value), function(i) {
    if (!is.finite(value[i]) || is.null(b) || i > nrow(b)) return(NA_real_)
    knots <- suppressWarnings(as.numeric(unlist(b[i, cols])))
    ok <- is.finite(knots)
    if (!any(ok)) return(NA_real_)
    if (length(unique(knots[ok])) < 2L) {
      # degenerate distribution (one value West-wide): below / at / above
      k <- knots[ok][1]
      return(if (value[i] < k) 0 else if (value[i] > k) 100 else 50)
    }
    stats::approx(knots[ok], pct[ok], xout = value[i], rule = 2,
                  ties = mean)$y
  }, numeric(1))
}

#' Resolve places to a SpatVector plus one display name per feature
#' @keywords internal
#' @noRd
.wri_places_vect <- function(places, aoi_crs = NULL, quiet = TRUE) {
  if (is.null(places)) {
    stop("`places` is required: place names, a SpatVector / sf object, or ",
         "a file path.", call. = FALSE)
  }
  v <- if (is.character(places)) {
    .wri_as_spatvector(places, aoi_crs = aoi_crs, quiet = quiet)
  } else {
    .wri_as_spatvector(places, aoi_crs = aoi_crs)
  }
  if (!inherits(v, "SpatVector") || !nrow(v)) {
    stop("`places` has no features.", call. = FALSE)
  }
  list(v = v, names = .wri_feature_names(v, places))
}

#' One readable, unique name per feature
#' @keywords internal
#' @noRd
.wri_feature_names <- function(v, original = NULL) {
  n <- nrow(v)
  cand <- intersect(c("name", "NAME", "Name", "place", "label"), names(v))
  nm <- if (length(cand)) as.character(v[[cand[1]]][[1]]) else
    rep(NA_character_, n)
  if (is.character(original) && length(original) == n && !any(file.exists(original))) {
    nm[is.na(nm) | !nzchar(nm)] <- original[is.na(nm) | !nzchar(nm)]
  }
  miss <- is.na(nm) | !nzchar(nm)
  if (any(miss) && identical(terra::geomtype(v), "points")) {
    # unnamed points: "lon, lat" is more useful than a number
    xy <- tryCatch(terra::crds(terra::project(v[miss], "EPSG:4326")),
                   error = function(e) NULL)
    if (!is.null(xy) && nrow(xy) == sum(miss)) {
      nm[miss] <- sprintf("%.4f, %.4f", xy[, 1], xy[, 2])
      miss <- rep(FALSE, n)
    }
  }
  nm[miss] <- paste0("place_", which(miss))
  make.unique(nm, sep = " #")
}

# -----------------------------------------------------------------------------
# Benchmarks
# -----------------------------------------------------------------------------

#' West-wide benchmark statistics for every WRI layer
#'
#' The distribution of each layer across the whole index area (12 western
#' US states, British Columbia and Yukon), shipped with firex so places can
#' be compared with "the West" offline. Statistics are estimated at native
#' 90 m resolution from a fixed, seeded cluster sample of 48 blocks of
#' 512 x 512 cells (about 12.6 million cells), not from the coarse
#' overviews (which lose coverage for many layers). Built by
#' `data-raw/layer_facts.py`.
#'
#' Values are in each layer's own units: 0-100 for `WRI_score` and the
#' `*_domain_score` layers, 0-1 for everything else.
#'
#' @param ids Optional layer ids to return (case-insensitive; see
#'   [wri_layers()]). `NULL` (default) returns all layers.
#' @param refresh Logical; re-read the bundled file instead of using the
#'   copy cached for the session.
#'
#' @return A data.frame with one row per layer and columns `id`, `n` (cells
#'   sampled), `mean`, `sd`, `min`, `q10`, `q25`, `median`, `q75`, `q90`,
#'   `max`, plus any extra columns in the bundled file (e.g. the layer's
#'   native coverage relative to `WRI_score`).
#'
#' @examples
#' b <- wri_benchmarks()
#' head(b[, c("id", "median", "q25", "q75")])
#' wri_benchmarks(c("WRI_score", "water_domain_score"))
#' @family analysis
#' @export
wri_benchmarks <- function(ids = NULL, refresh = FALSE) {
  b <- .wri_env$benchmarks
  if (isTRUE(refresh) || is.null(b)) {
    path <- tryCatch(.wri_extdata("wri_benchmarks.csv"),
                     error = function(e) NA_character_)
    if (is.na(path) || !file.exists(path)) {
      stop("The West-wide benchmark table (wri_benchmarks.csv) is missing ",
           "from this firex installation.\nReinstall firex; package ",
           "developers can rebuild it with data-raw/layer_facts.py.",
           call. = FALSE)
    }
    b <- utils::read.csv(path, stringsAsFactors = FALSE,
                         check.names = FALSE, strip.white = TRUE)
    need <- c("id", "n", "mean", "sd", "min", "q10", "q25", "median", "q75",
              "q90", "max")
    miss <- setdiff(need, names(b))
    if (length(miss)) {
      stop("wri_benchmarks.csv is missing column(s): ",
           paste(miss, collapse = ", "),
           ". Rebuild it with data-raw/layer_facts.py.", call. = FALSE)
    }
    for (col in setdiff(names(b), "id")) {
      b[[col]] <- suppressWarnings(as.numeric(b[[col]]))
    }
    b$id <- as.character(b$id)
    b <- b[, c(need, setdiff(names(b), need)), drop = FALSE]
    rownames(b) <- NULL
    .wri_env$benchmarks <- b
  }
  if (!is.null(ids)) {
    ids <- .wri_resolve_ids(ids, arg = "ids")
    pos <- match(tolower(ids), tolower(b$id))
    out <- b[pos, , drop = FALSE]
    out$id <- ids
    rownames(out) <- NULL
    if (anyNA(pos)) {
      warning("No West-wide benchmark for: ",
              paste(ids[is.na(pos)], collapse = ", "), ".", call. = FALSE)
    }
    return(out)
  }
  b
}

# -----------------------------------------------------------------------------
# Statistics
# -----------------------------------------------------------------------------

#' Summary statistics for each layer
#'
#' One row of descriptive statistics per raster layer: how many cells have
#' data, and the mean, spread and quantiles of the values.
#'
#' Counts, mean, sd, min and max are exact. Quantiles are exact up to
#' `max_cells` cells and estimated from a regular sample of `max_cells`
#' cells beyond that (column `sampled` says which).
#'
#' @param x A `SpatRaster` (e.g. from [wri_get()]), a numeric vector, or a
#'   data.frame of numeric columns (one "layer" per column).
#' @param probs Quantile probabilities (0-1); each becomes a column named
#'   `q<percent>` (`0.1` -> `q10`).
#' @param max_cells Maximum number of cells read to compute quantiles.
#'
#' @return A data.frame with one row per layer: `layer`, `n_cells`,
#'   `n_valid` (non-missing cells), `pct_valid` (0-100), `mean`, `sd`, `min`,
#'   one `q..` column per `probs`, `max` and `sampled`.
#'
#' @examples
#' r <- terra::rast(nrows = 10, ncols = 10, vals = c(runif(90), rep(NA, 10)))
#' names(r) <- "water_status"
#' wri_stats(r)
#'
#' wri_stats(c(10, 20, 30, NA), probs = 0.5)
#' \donttest{
#' if (interactive()) {
#'   wri_stats(wri_get(c("WRI_score", "water_domain_score"),
#'                     aoi = "Butte County, CA", res = "auto"))
#' }
#' }
#' @family analysis
#' @export
wri_stats <- function(x, probs = c(0.1, 0.25, 0.5, 0.75, 0.9),
                      max_cells = 1e7) {
  if (!is.numeric(probs) || !length(probs) || anyNA(probs) ||
      any(probs < 0 | probs > 1)) {
    stop("`probs` must be numbers between 0 and 1, e.g. c(0.25, 0.5, 0.75).",
         call. = FALSE)
  }
  probs <- sort(unique(probs))
  .wri_check_count(max_cells, "max_cells")
  qn <- .wri_q_names(probs)

  row_of <- function(layer, v, n_cells, n_valid, exact, sampled) {
    d <- .wri_describe_values(v, probs)
    if (!is.null(exact)) {
      d$mean <- exact$mean
      d$sd <- exact$sd
      d$min <- exact$min
      d$max <- exact$max
    }
    out <- data.frame(layer = layer, n_cells = n_cells, n_valid = n_valid,
                      pct_valid = if (n_cells > 0) 100 * n_valid / n_cells else
                        NA_real_,
                      mean = d$mean, sd = d$sd, min = d$min,
                      stringsAsFactors = FALSE)
    for (j in seq_along(qn)) out[[qn[j]]] <- d$q[j]
    out$max <- d$max
    out$sampled <- sampled
    out
  }

  if (inherits(x, "SpatRaster")) {
    .wri_check_raster(x)
    rows <- lapply(seq_len(terra::nlyr(x)), function(i) {
      r <- x[[i]]
      lv <- .wri_layer_values(r, max_cells = max_cells)
      exact <- NULL
      n_valid <- length(lv$values)
      if (lv$sampled) {
        g <- terra::global(r, c("mean", "sd", "min", "max", "notNA"),
                           na.rm = TRUE)
        exact <- list(mean = g[1, "mean"], sd = g[1, "sd"],
                      min = g[1, "min"], max = g[1, "max"])
        n_valid <- g[1, "notNA"]
      }
      row_of(names(x)[i], lv$values, lv$n_cells, n_valid, exact, lv$sampled)
    })
  } else if (is.data.frame(x) || is.numeric(x)) {
    cols <- if (is.data.frame(x)) x else list(x = x)
    num <- vapply(cols, is.numeric, logical(1))
    if (!any(num)) stop("`x` has no numeric columns.", call. = FALSE)
    cols <- cols[num]
    rows <- lapply(names(cols), function(nm) {
      v <- as.numeric(cols[[nm]])
      ok <- v[is.finite(v)]
      row_of(nm, ok, length(v), length(ok), NULL, FALSE)
    })
  } else {
    stop("`x` must be a SpatRaster (e.g. from wri_get()), a numeric vector ",
         "or a data.frame, not ", class(x)[1], ".", call. = FALSE)
  }
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# -----------------------------------------------------------------------------
# Extraction by place
# -----------------------------------------------------------------------------

#' Resolve the `fun` argument of wri_extract() to a function of valid values
#' @keywords internal
#' @noRd
.wri_extract_fun <- function(fun) {
  if (is.function(fun)) {
    return(function(v) {
      if (!length(v)) return(NA_real_)
      out <- fun(v)
      if ((!is.numeric(out) && !is.logical(out)) || length(out) != 1L) {
        stop("`fun` must return a single number.", call. = FALSE)
      }
      as.numeric(out)
    })
  }
  builtin <- list(
    mean = mean, median = stats::median, min = min, max = max,
    sd = stats::sd, sum = sum
  )
  if (!is.character(fun) || length(fun) != 1L || !fun %in% names(builtin)) {
    stop("`fun` must be one of \"", paste(names(builtin), collapse = "\", \""),
         "\", or a function of a numeric vector.", call. = FALSE)
  }
  f <- builtin[[fun]]
  min_n <- if (fun == "sd") 2L else 1L
  function(v) if (length(v) < min_n) NA_real_ else as.numeric(f(v))
}

#' Values (or summaries) of layers for places
#'
#' Summarises WRI layers over polygons (counties, parcels, watersheds ...)
#' or reads them at points (sites, addresses), and returns a tidy table:
#' one row per place and layer.
#'
#' Two ways to use it:
#' * Give a raster `x` you already have (e.g. from [wri_get()] over a larger
#'   area): values are extracted from it, which is fast for many places.
#' * Give `x = NULL` and layer `ids`: each place is fetched separately from
#'   the hosted COGs at resolution `res` (good for a few places far apart).
#'
#' For polygons, a cell belongs to a polygon when its centre is inside it
#' (pass `touches = TRUE` through `...` to count every touched cell, useful
#' for very small polygons); missing cells are ignored and `n_cells` counts
#' the cells with data. For points, `value` is the value of the cell under
#' the point and `n_cells` is 1 (0 when the cell has no data).
#'
#' @param x A `SpatRaster` whose layers are WRI layers, or `NULL` to fetch
#'   `ids` for each place.
#' @param places Places: names (e.g. `"Butte County, CA"`, see
#'   [wri_place()]), a `SpatVector` or `sf` object of polygons or points, a
#'   data.frame of `lon` / `lat` columns, or a vector file path.
#' @param fun Summary for polygons: `"mean"` (default), `"median"`, `"min"`,
#'   `"max"`, `"sd"`, `"sum"`, or a function taking a numeric vector of the
#'   non-missing cell values and returning one number. Ignored for points.
#' @param ids Layer ids: required when `x` is `NULL`; otherwise an optional
#'   subset of the layers of `x`.
#' @param ... Passed to [terra::extract()] (e.g. `touches = TRUE`).
#' @param res Resolution for fetching when `x` is `NULL` (see [wri_get()]):
#'   `NULL` = native 90 m, a number in metres, or `"auto"`.
#' @param aoi_crs CRS of `places` when it carries none (e.g. a data.frame of
#'   coordinates in another CRS).
#'
#' @return A data.frame with columns `place`, `layer`, `value` and
#'   `n_cells`, ordered by place (input order) then layer.
#'
#' @examples
#' # Synthetic raster on the WRI grid (EPSG:5070)
#' r <- terra::rast(nrows = 20, ncols = 20, xmin = -2e6, xmax = -2e6 + 1800,
#'                  ymin = 2e6, ymax = 2e6 + 1800, crs = "EPSG:5070",
#'                  vals = 1:400 / 4)
#' names(r) <- "WRI_score"
#' sq <- terra::vect(c(
#'   "POLYGON((-2e6 2e6, -1999100 2e6, -1999100 2000900, -2e6 2000900, -2e6 2e6))",
#'   paste("POLYGON((-1999100 2000900, -1998200 2000900, -1998200 2001800,",
#'         "-1999100 2001800, -1999100 2000900))")),
#'   crs = "EPSG:5070")
#' sq$name <- c("South-west", "North-east")
#' wri_extract(r, sq)
#' wri_extract(r, sq, fun = "median")
#'
#' \donttest{
#' if (interactive()) {
#'   wri_extract(NULL, c("Butte County, CA", "Boulder County, CO"),
#'               ids = c("WRI_score", "water_domain_score"), res = "auto")
#' }
#' }
#' @family analysis
#' @export
wri_extract <- function(x, places, fun = "mean", ids = NULL, ..., res = NULL,
                        aoi_crs = NULL) {
  f <- .wri_extract_fun(fun)
  pv <- .wri_places_vect(places, aoi_crs = aoi_crs)
  v <- pv$v
  nms <- pv$names
  gtype <- terra::geomtype(v)
  is_pts <- identical(gtype, "points")

  if (is.null(x)) {
    if (is.null(ids)) {
      stop("Give a raster `x`, or `x = NULL` with layer `ids` to fetch, ",
           "e.g. ids = \"WRI_score\".", call. = FALSE)
    }
    ids <- .wri_resolve_ids(ids, arg = "ids")
    rows <- lapply(seq_len(nrow(v)), function(i) {
      vi <- v[i]
      if (is_pts) {
        # a small square around the point; read native-ish cells, no mask
        vi5070 <- terra::project(vi, .wri_grid$crs)
        box <- terra::buffer(vi5070, width = 250)
        r <- .wri_analysis_fetch(ids, aoi = box, res = res, mask = FALSE)
        .wri_extract_points(r, vi5070, nms[i], ...)
      } else {
        r <- .wri_analysis_fetch(ids, aoi = vi, res = res, mask = TRUE)
        .wri_extract_summarise_raster(r, nms[i], f)
      }
    })
    out <- do.call(rbind, rows)
  } else {
    .wri_check_raster(x)
    if (!is.null(ids)) x <- .wri_subset_layers(x, ids)
    vx <- terra::project(v, terra::crs(x))
    out <- if (is_pts) {
      .wri_extract_points(x, vx, nms, ...)
    } else {
      .wri_extract_polys(x, vx, nms, f, ...)
    }
  }
  out$place <- as.character(out$place)
  out <- out[order(match(out$place, nms)), , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Select layers of `x` by id (case-insensitive) with a helpful error
#' @keywords internal
#' @noRd
.wri_subset_layers <- function(x, ids) {
  if (is.data.frame(ids) && "id" %in% names(ids)) ids <- ids$id
  ids <- as.character(ids)
  pos <- match(tolower(ids), tolower(names(x)))
  if (anyNA(pos)) {
    stop("Layer(s) not in `x`: ", paste(ids[is.na(pos)], collapse = ", "),
         ". `x` has: ", paste(names(x), collapse = ", "), ".", call. = FALSE)
  }
  x[[pos]]
}

#' Point values -> tidy rows
#' @keywords internal
#' @noRd
.wri_extract_points <- function(x, v, nms, ...) {
  ex <- terra::extract(x, v, ID = TRUE, ...)
  lyr <- names(x)
  out <- lapply(lyr, function(id) {
    val <- ex[[id]]
    if (is.factor(val)) val <- as.integer(val)
    val <- as.numeric(val)
    val[!is.finite(val)] <- NA_real_
    data.frame(place = nms[ex$ID], layer = id, value = val,
               n_cells = as.integer(!is.na(val)), stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

#' Polygon summaries from one raster -> tidy rows
#' @keywords internal
#' @noRd
.wri_extract_polys <- function(x, v, nms, f, ...) {
  ex <- terra::extract(x, v, ID = TRUE, ...)
  ids <- factor(ex$ID, levels = seq_len(nrow(v)))
  lyr <- names(x)
  out <- lapply(lyr, function(id) {
    val <- ex[[id]]
    if (is.factor(val)) val <- as.integer(val)
    val <- as.numeric(val)
    groups <- split(val, ids)
    res <- vapply(groups, function(g) f(g[is.finite(g)]), numeric(1))
    n <- vapply(groups, function(g) sum(is.finite(g)), integer(1))
    data.frame(place = nms, layer = id, value = unname(res),
               n_cells = unname(n), stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

#' Summaries of a whole (already masked) raster for one place -> tidy rows
#' @keywords internal
#' @noRd
.wri_extract_summarise_raster <- function(r, name, f) {
  out <- lapply(seq_len(terra::nlyr(r)), function(i) {
    lv <- .wri_layer_values(r[[i]], max_cells = Inf)
    data.frame(place = name, layer = names(r)[i], value = f(lv$values),
               n_cells = length(lv$values), stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

# -----------------------------------------------------------------------------
# Classification and hotspots
# -----------------------------------------------------------------------------

#' Is `id` a WRI layer id from the catalog (case-insensitive)? Never errors.
#' @keywords internal
#' @noRd
.wri_is_wri_id <- function(id) {
  ids <- tryCatch(.wri_catalog()$id, error = function(e) character())
  length(id) == 1L && !is.na(id) && tolower(id) %in% tolower(ids)
}

#' Native scale (1 or 100) of a layer, from its id or its values
#' @keywords internal
#' @noRd
.wri_layer_top <- function(r) {
  nm <- names(r)
  # Case-insensitive, like .wri_is_wri_id() below: "wri_score" is 0-100 too.
  lnm <- tolower(nm)
  if (identical(lnm, "wri_score") || grepl("domain_score$", lnm)) return(100)
  # A known WRI id decides by itself: coarse reads of 0-1 layers can
  # overshoot 1 slightly (SPEC section 8), which must not flip the scale.
  if (.wri_is_wri_id(nm)) return(1)
  mm <- tryCatch(terra::minmax(r, compute = TRUE), error = function(e) NULL)
  hi <- if (is.null(mm)) NA_real_ else suppressWarnings(max(mm[2, ], na.rm = TRUE))
  if (is.finite(hi) && hi <= 1 + 1e-6) 1 else 100
}

#' Classify scores into ordered classes
#'
#' Turns continuous scores into a categorical raster (e.g. "Very low" ...
#' "Very high") for maps and area tallies. Classes are right-closed
#' intervals (`(20, 40]`), the lowest one also includes its lower bound.
#'
#' `breaks` are given on the 0-100 score scale. For layers on 0-1 (all
#' indicators and status / resistance / recovery / resilience) they are
#' divided by 100 automatically, so the same call works for every WRI layer;
#' breaks that are all <= 1 are used as given. A single number `n` instead
#' asks for `n` classes with (about) equal numbers of cells (quantile
#' breaks), computed per layer.
#'
#' @param x A `SpatRaster` (one or more layers, e.g. from [wri_get()]).
#' @param breaks Class boundaries on 0-100 (default: five equal classes of
#'   20 points), or a single integer >= 2 for quantile classes.
#' @param labels Class labels, one per class (length `length(breaks) - 1`).
#'   When the number of classes is not 5 and `labels` is not given, labels
#'   like `"0-20"` are generated.
#'
#' @return A categorical `SpatRaster` with the same layer names; cell values
#'   are class numbers 1..k with `labels` as levels (see
#'   [terra::levels()]). Values outside the breaks become `NA`, except
#'   that a WRI layer's slight overshoot of its valid range (coarse
#'   overviews) is clamped first when the breaks span the whole range.
#'
#' @examples
#' r <- terra::rast(nrows = 5, ncols = 5, vals = seq(0, 100, length.out = 25))
#' names(r) <- "WRI_score"
#' k <- wri_classify(r)
#' terra::levels(k)[[1]]
#' table(terra::values(k))
#'
#' # The same default breaks work on a 0-1 layer
#' r01 <- r / 100
#' names(r01) <- "water_status"
#' terra::freq(wri_classify(r01))
#'
#' # Quartile classes
#' terra::levels(wri_classify(r, breaks = 4))[[1]]
#' @family analysis
#' @export
wri_classify <- function(x, breaks = c(0, 20, 40, 60, 80, 100),
                         labels = c("Very low", "Low", "Moderate", "High",
                                    "Very high")) {
  .wri_check_raster(x)
  quantile_n <- is.numeric(breaks) && length(breaks) == 1L
  if (quantile_n) {
    if (is.na(breaks) || breaks < 2 || breaks != round(breaks)) {
      stop("A single `breaks` value must be a whole number of classes >= 2.",
           call. = FALSE)
    }
  } else if (!is.numeric(breaks) || length(breaks) < 2L || anyNA(breaks) ||
             is.unsorted(breaks, strictly = TRUE)) {
    stop("`breaks` must be increasing numbers (at least two), e.g. ",
         "c(0, 20, 40, 60, 80, 100), or a single number of classes.",
         call. = FALSE)
  }
  k <- if (quantile_n) as.integer(breaks) else length(breaks) - 1L
  auto_labels <- missing(labels) && k != length(labels)
  if (!auto_labels) {
    if (is.null(labels) || length(labels) != k || anyNA(labels)) {
      stop("`labels` must have one label per class (", k, "), got ",
           length(labels), ".", call. = FALSE)
    }
    if (anyDuplicated(labels)) stop("`labels` must be unique.", call. = FALSE)
    labels <- as.character(labels)
  }

  out <- lapply(seq_len(terra::nlyr(x)), function(i) {
    r <- x[[i]]
    if (quantile_n) {
      v <- .wri_layer_values(r, max_cells = 1e6)$values
      if (!length(v)) {
        stop("Layer '", names(r), "' has no values to compute quantile ",
             "breaks from.", call. = FALSE)
      }
      b <- unique(stats::quantile(v, seq(0, 1, length.out = k + 1L),
                                  names = FALSE))
      if (length(b) - 1L < k) {
        stop("Layer '", names(r), "' has too many tied values for ", k,
             " quantile classes; use fewer classes or explicit breaks.",
             call. = FALSE)
      }
      # Quantiles of a sample: label the outer classes with the layer's
      # exact range when it is cheap to get ...
      mm <- tryCatch(terra::minmax(r, compute = TRUE),
                     error = function(e) NULL)
      if (!is.null(mm) && all(is.finite(mm[, 1]))) {
        b[1] <- min(b[1], mm[1, 1])
        b[length(b)] <- max(b[length(b)], mm[2, 1])
      }
    } else {
      b <- breaks
      top <- .wri_layer_top(r)
      if (max(abs(b)) > 1 && top == 1) b <- b / 100
      # Breaks spanning a WRI layer's whole range (the default): clamp the
      # slight overshoot of coarse reads so edge cells are not dropped as NA.
      if (b[1] == 0 && b[length(b)] == top && .wri_is_wri_id(names(r))) {
        r <- .wri_clamp(r, c(0, top))
      }
    }
    lab <- if (auto_labels) .wri_break_labels(b) else labels
    # ... and classify with open outer ends, so cells beyond the sampled
    # extremes are not dropped as NA.
    if (quantile_n) b[c(1L, length(b))] <- c(-Inf, Inf)
    rcl <- cbind(b[-length(b)], b[-1], seq_len(k))
    out <- terra::classify(r, rcl, include.lowest = TRUE, right = TRUE,
                           others = NA)
    out <- terra::categories(out, layer = 1,
                             value = data.frame(value = seq_len(k),
                                                class = lab))
    names(out) <- names(r)
    out
  })
  do.call(c, out)
}

#' "0-20" style labels from breaks
#' @keywords internal
#' @noRd
.wri_break_labels <- function(b) {
  f <- function(z) format(signif(z, 3), trim = TRUE, scientific = FALSE)
  paste0(f(b[-length(b)]), "-", f(b[-1]))
}

#' Hotspots: the lowest (or highest) scoring share of an area
#'
#' Flags the cells in the lowest (`direction = "low"`, the least resilient)
#' or highest `prob` share of each layer's values, e.g. the 10% least
#' resilient land in a county. The threshold is the `prob` quantile of the
#' layer's values within `x`, so hotspots are relative to the area you
#' fetched (fetch the whole West for West-wide hotspots). All cells tied
#' at the threshold are flagged, so the flagged share can be well above
#' `prob` for layers with many equal values (communities, livelihoods and
#' infrastructure domain scores are constant over whole census areas: the
#' "lowest 10%" can be most of a small area). A warning is given when the
#' flagged share clearly exceeds `prob`.
#'
#' @param x A `SpatRaster` (one or more layers).
#' @param prob Share of cells to flag, between 0 and 1 (default 0.1).
#' @param direction `"low"` (default: lowest values = least resilient) or
#'   `"high"`.
#' @param as_polygons Logical; `TRUE` returns dissolved polygons instead of
#'   a raster.
#'
#' @return With `as_polygons = FALSE`, a `SpatRaster` with the same layer
#'   names holding 1 for hotspot cells and `NA` elsewhere; the thresholds
#'   are in `attr(, "threshold")`. With `as_polygons = TRUE`, a `SpatVector`
#'   with one (multi-)polygon per layer and columns `layer`, `direction`,
#'   `prob`, `threshold`, `area_km2`.
#'
#' @examples
#' r <- terra::rast(nrows = 10, ncols = 10, vals = 1:100,
#'                  xmin = 0, xmax = 900, ymin = 0, ymax = 900,
#'                  crs = "EPSG:5070")
#' names(r) <- "WRI_score"
#' h <- wri_hotspots(r, prob = 0.2)
#' terra::global(h, "notNA")     # 20 cells
#' attr(h, "threshold")
#' wri_hotspots(r, prob = 0.2, direction = "high", as_polygons = TRUE)
#' @family analysis
#' @export
wri_hotspots <- function(x, prob = 0.1, direction = c("low", "high"),
                         as_polygons = FALSE) {
  .wri_check_raster(x)
  direction <- match.arg(direction)
  if (!is.numeric(prob) || length(prob) != 1L || is.na(prob) ||
      prob <= 0 || prob >= 1) {
    stop("`prob` must be a single share between 0 and 1, e.g. 0.1 for ",
         "the 10% lowest cells.", call. = FALSE)
  }
  if (!is.logical(as_polygons) || length(as_polygons) != 1L ||
      is.na(as_polygons)) {
    stop("`as_polygons` must be TRUE or FALSE.", call. = FALSE)
  }
  ts <- vapply(seq_len(terra::nlyr(x)), function(i) {
    v <- .wri_layer_values(x[[i]], max_cells = 1e7)$values
    if (!length(v)) return(c(NA_real_, NA_real_, NA_real_))
    q <- stats::quantile(v, if (direction == "low") prob else 1 - prob,
                         names = FALSE, type = 7)
    share <- if (direction == "low") mean(v <= q) else mean(v >= q)
    c(q, share, length(v))
  }, numeric(3))
  thr <- ts[1, ]
  names(thr) <- names(x)
  # Without ties the share is at most prob + 1/n; more means ties.
  over <- !is.na(thr) &
    ts[2, ] - prob > pmax(0.02, 0.25 * prob) + 1 / ts[3, ]
  if (any(over)) {
    warning("Ties at the threshold: ",
            paste0(sprintf("%.0f%%", 100 * ts[2, over]), " of cells in '",
                   names(x)[over], "'", collapse = ", "),
            " are flagged, not ", signif(100 * prob, 3), "% (many cells ",
            "share the threshold value).", call. = FALSE)
  }
  if (anyNA(thr)) {
    warning("No values in layer(s): ", paste(names(x)[is.na(thr)],
                                             collapse = ", "),
            "; no hotspots there.", call. = FALSE)
  }

  hot <- lapply(seq_len(terra::nlyr(x)), function(i) {
    r <- x[[i]]
    h <- if (is.na(thr[i])) {
      r * NA
    } else if (direction == "low") {
      terra::ifel(r <= thr[i], 1, NA)
    } else {
      terra::ifel(r >= thr[i], 1, NA)
    }
    names(h) <- names(x)[i]
    h
  })
  hot <- do.call(c, hot)

  if (!isTRUE(as_polygons)) {
    attr(hot, "threshold") <- thr
    return(hot)
  }
  polys <- lapply(seq_len(terra::nlyr(hot)), function(i) {
    if (is.na(thr[i])) return(NULL)
    p <- terra::as.polygons(hot[[i]], dissolve = TRUE, na.rm = TRUE)
    if (!nrow(p)) return(NULL)
    p <- terra::aggregate(p)
    terra::values(p) <- data.frame(
      layer = names(hot)[i], direction = direction, prob = prob,
      threshold = unname(thr[i]),
      area_km2 = terra::expanse(p, unit = "km"),
      stringsAsFactors = FALSE
    )
    p
  })
  polys <- polys[!vapply(polys, is.null, logical(1))]
  if (!length(polys)) {
    warning("No hotspot cells found.", call. = FALSE)
    return(terra::vect())
  }
  do.call(rbind, polys)
}

# -----------------------------------------------------------------------------
# Relative to a benchmark
# -----------------------------------------------------------------------------

#' Values relative to the West (or to the area itself)
#'
#' Subtracts a benchmark from every cell, layer by layer, so positive values
#' mean "more resilient than typical" and negative values "less resilient".
#' This is what diverging maps (`wri_map(relative = TRUE)`,
#' [scale_fill_wri_diverging()]) show.
#'
#' * `benchmark = "west"`: the West-wide median of the layer (from
#'   [wri_benchmarks()]); layers must be named by WRI id (as returned by
#'   [wri_get()]).
#' * `benchmark = "aoi"`: the median of the layer within `x` itself (where
#'   is this area better or worse than its own typical value?).
#'
#' Differences are in the layer's own units (points on 0-100 for scores,
#' 0-1 units for indicators and dimensions).
#'
#' @param x A `SpatRaster` (e.g. from [wri_get()]).
#' @param benchmark `"west"` (default) or `"aoi"`.
#'
#' @return A `SpatRaster` with the same layer names; the benchmark used for
#'   each layer is in `attr(, "benchmark")`.
#'
#' @examples
#' r <- terra::rast(nrows = 4, ncols = 4, vals = seq(60, 90, length.out = 16))
#' names(r) <- "WRI_score"
#' rel <- wri_relative(r)              # minus the West-wide median
#' attr(rel, "benchmark")
#' range(terra::values(wri_relative(r, "aoi")))
#' @family analysis
#' @export
wri_relative <- function(x, benchmark = c("west", "aoi")) {
  .wri_check_raster(x)
  benchmark <- match.arg(benchmark)
  ref <- if (benchmark == "west") {
    med <- .wri_west_median(names(x))
    if (anyNA(med)) {
      stop("No West-wide benchmark for layer(s): ",
           paste(names(x)[is.na(med)], collapse = ", "), ".\n",
           "Name layers by WRI id (as wri_get() does), or use ",
           "benchmark = \"aoi\".", call. = FALSE)
    }
    med
  } else {
    vapply(seq_len(terra::nlyr(x)), function(i) {
      v <- .wri_layer_values(x[[i]], max_cells = 1e7)$values
      if (length(v)) stats::median(v) else NA_real_
    }, numeric(1))
  }
  names(ref) <- names(x)
  out <- lapply(seq_len(terra::nlyr(x)), function(i) {
    o <- x[[i]] - ref[i]
    names(o) <- names(x)[i]
    o
  })
  out <- do.call(c, out)
  attr(out, "benchmark") <- ref
  out
}

# -----------------------------------------------------------------------------
# Correlation
# -----------------------------------------------------------------------------

#' Correlation between layers
#'
#' How strongly WRI layers move together across an area, computed on a
#' regular sample of cells. Spearman (rank) correlation is the default
#' because WRI layers are bounded and often skewed.
#'
#' @param x A `SpatRaster` with at least two layers (e.g. from [wri_get()]),
#'   or a data.frame / matrix of numeric columns.
#' @param method `"spearman"` (default), `"pearson"` or `"kendall"`.
#'   Kendall is slow on large samples and is limited to 5,000 cells.
#' @param sample Number of cells to sample (regular grid) from a raster.
#'
#' @return A square correlation matrix of class `wri_correlation` (pairwise
#'   complete observations), with attributes `method` and `n` (cells with
#'   data in every layer). It has `print()` and `plot()` methods
#'   ([wri_plot_correlation()]).
#'
#' @examples
#' a <- terra::rast(nrows = 30, ncols = 30, vals = runif(900))
#' b <- terra::rast(nrows = 30, ncols = 30, vals = runif(900))
#' r <- c(a, a * 0.6 + b * 0.4, b)
#' names(r) <- c("water_status", "water_resistance", "species_status")
#' cm <- wri_correlation(r)
#' cm
#' if (requireNamespace("ggplot2", quietly = TRUE)) plot(cm)
#' @family analysis
#' @export
wri_correlation <- function(x, method = c("spearman", "pearson", "kendall"),
                            sample = 1e5) {
  method <- match.arg(method)
  .wri_check_count(sample, "sample")
  if (method == "kendall" && sample > 5000) sample <- 5000
  if (inherits(x, "SpatRaster")) {
    .wri_check_raster(x, min_layers = 2L)
    if (anyDuplicated(names(x))) {
      stop("Layer names of `x` must be unique.", call. = FALSE)
    }
    size <- min(sample, terra::ncell(x))
    s <- terra::spatSample(x, size = size, method = "regular", na.rm = FALSE,
                           as.df = TRUE)
    names(s) <- names(x)
  } else if (is.data.frame(x) || is.matrix(x)) {
    s <- as.data.frame(x)
    s <- s[vapply(s, is.numeric, logical(1))]
    if (ncol(s) < 2L) {
      stop("`x` needs at least two numeric columns.", call. = FALSE)
    }
    if (nrow(s) > sample) {
      s <- s[unique(round(seq(1, nrow(s), length.out = sample))), ,
             drop = FALSE]
    }
  } else {
    stop("`x` must be a multi-layer SpatRaster (e.g. from wri_get()) or a ",
         "data.frame of numeric columns.", call. = FALSE)
  }
  s <- as.matrix(s)
  s[!is.finite(s)] <- NA_real_
  # constant / empty layers give NA correlations; say so once, not per pair
  m <- suppressWarnings(stats::cor(s, use = "pairwise.complete.obs",
                                   method = method))
  varies <- apply(s, 2, function(v) length(unique(v[!is.na(v)])) > 1L)
  diag(m) <- ifelse(varies, 1, NA_real_)
  if (any(!varies)) {
    warning("Layer(s) without variation (constant or empty): ",
            paste(colnames(s)[!varies], collapse = ", "),
            "; their correlations are NA.", call. = FALSE)
  }
  attr(m, "method") <- method
  attr(m, "n") <- sum(stats::complete.cases(s))
  class(m) <- c("wri_correlation", "matrix", "array")
  m
}

#' @rdname wri_correlation
#' @param digits Number of decimals to print.
#' @export
print.wri_correlation <- function(x, digits = 2, ...) {
  meth <- attr(x, "method") %||% "unknown"
  n <- attr(x, "n")
  cat("<wri_correlation> ", tools::toTitleCase(meth), " correlation of ",
      nrow(x), " layers", if (!is.null(n)) {
        paste0(" (", format(n, big.mark = ",", scientific = FALSE),
               " cells with data in every layer)")
      }, "\n", sep = "")
  m <- matrix(as.numeric(x), nrow(x))
  ids <- rownames(x) %||% paste0("V", seq_len(nrow(x)))
  txt <- formatC(m, format = "f", digits = digits)
  txt[is.na(m)] <- "NA"
  txt[upper.tri(txt)] <- ""
  # number the columns so wide layer ids do not wrap the table
  dimnames(txt) <- list(paste0("[", seq_along(ids), "] ",
                               .wri_trunc(ids, 40L)),
                        paste0("[", seq_along(ids), "]"))
  print(noquote(txt), right = TRUE)
  invisible(x)
}

#' @rdname wri_correlation
#' @param ... Passed to [wri_plot_correlation()] (e.g. `title`).
#' @export
plot.wri_correlation <- function(x, ...) {
  wri_plot_correlation(x, ...)
}

# -----------------------------------------------------------------------------
# Raster -> data.frame
# -----------------------------------------------------------------------------

#' Raster cells as a data.frame
#'
#' Converts a raster to a plain table (one row per cell, one column per
#' layer) for ggplot2, modelling or export. Large rasters are thinned to a
#' regular grid of about `max_cells` cells first, so the result stays a
#' manageable size (and still maps correctly).
#'
#' @param x A `SpatRaster`.
#' @param xy Logical; include cell-centre coordinates `x` and `y` (in the
#'   raster's CRS, EPSG:5070 for WRI layers).
#' @param na.rm Passed to [terra::as.data.frame()]: `TRUE` drops cells that
#'   are `NA` in any layer, `NA` drops cells that are `NA` in every layer,
#'   `FALSE` keeps all cells.
#' @param max_cells Maximum number of cells before regular sampling; `Inf`
#'   never samples.
#'
#' @return A data.frame with columns `x`, `y` (if `xy = TRUE`) and one
#'   column per layer, named exactly as the layers. Attribute `sampled` is
#'   `TRUE` when the raster was thinned.
#'
#' @examples
#' r <- terra::rast(nrows = 100, ncols = 100, xmin = 0, xmax = 9000,
#'                  ymin = 0, ymax = 9000, crs = "EPSG:5070",
#'                  vals = runif(1e4))
#' names(r) <- "water_status"
#' head(wri_as_df(r))
#' nrow(wri_as_df(r, max_cells = 1000))   # about 1,000 cells
#' @family analysis
#' @export
wri_as_df <- function(x, xy = TRUE, na.rm = TRUE, max_cells = 5e5) {
  .wri_check_raster(x)
  if (!is.logical(xy) || length(xy) != 1L || is.na(xy)) {
    stop("`xy` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.logical(na.rm) || length(na.rm) != 1L) {
    stop("`na.rm` must be TRUE, FALSE or NA.", call. = FALSE)
  }
  .wri_check_count(max_cells, "max_cells", inf_ok = TRUE)
  lyr <- names(x)
  sampled <- terra::ncell(x) > max_cells
  if (sampled) {
    x <- terra::spatSample(x, size = max_cells, method = "regular",
                           as.raster = TRUE)
    names(x) <- lyr
  }
  out <- terra::as.data.frame(x, xy = xy, na.rm = na.rm)
  names(out) <- c(if (xy) c("x", "y"), lyr)
  rownames(out) <- NULL
  attr(out, "sampled") <- sampled
  out
}
