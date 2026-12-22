# =============================================================================
# Place profiles ("report cards") and comparisons (module D)
#
# wri_profile(place) fetches the WRI score and the domain-level layers
# (domain scores and status / resistance / resilience) for one area, and
# summarises each layer inside it next to the West-wide benchmark.
#
# Every value column of a profile is on 0-100 so rows can be compared and
# drawn on one axis: 0-1 layers are multiplied by 100 (column `scale` = 100;
# `units` keeps the layer's native units). plot() methods hand the viz module
# native units back (.wri_profile_native()), because wri_plot_profile() /
# wri_plot_compare() do the 0-1 -> 0-100 scaling themselves by layer id.
# =============================================================================

#' Order of dimensions in profiles
#' @keywords internal
#' @noRd
.wri_profile_dims <- c("domain_score", "status", "resistance", "recovery",
                       "resilience")

#' Layer ids that make up a profile for the requested dimensions
#' @keywords internal
#' @noRd
.wri_profile_ids <- function(include) {
  cat <- .wri_catalog()
  cat <- cat[!(cat$experimental %in% TRUE), , drop = FALSE]
  keep <- cat$id == "WRI_score" |
    (cat$level %in% c("domain", "dimension") & cat$dimension %in% include)
  cat$id[keep]
}

#' Missing / empty string -> NA
#' @keywords internal
#' @noRd
.wri_blank_na <- function(x) {
  x <- as.character(x)
  x[!is.na(x) & !nzchar(x)] <- NA_character_
  x
}

#' Summarise one layer (values already clamped) into a profile row
#' @keywords internal
#' @noRd
.wri_profile_row <- function(r, id, info, top, bench, place, computed = FALSE) {
  lv <- .wri_layer_values(r, max_cells = 2e7)
  vals <- .wri_clamp(lv$values, c(0, top))
  d <- .wri_describe_values(vals, c(0.25, 0.5, 0.75))
  n_valid <- length(vals)
  if (lv$sampled) {
    n_valid <- terra::global(r, "notNA")[1, 1]
  }
  scale <- 100 / top
  is_wri <- identical(id, "WRI_score")
  domain <- if (is_wri) "wri" else info$domain
  sub <- if (is_wri) NA_character_ else .wri_blank_na(info$subdomain)
  dlabel <- if (is_wri) {
    "WRI score"
  } else if (!is.na(sub)) {
    unname(.wri_subdomain_labels[sub])
  } else {
    unname(.wri_domain_labels[domain])
  }
  if (is.na(dlabel)) dlabel <- domain
  west_med <- if (is.null(bench)) NA_real_ else bench$median
  west_pct <- if (is.null(bench) || computed) NA_real_ else
    .wri_west_percentile(d$mean, bench)
  data.frame(
    place = place,
    domain = domain,
    domain_label = dlabel,
    subdomain = sub,
    dimension = if (is_wri) "domain_score" else info$dimension,
    id = if (computed) NA_character_ else id,
    label = if (computed) dlabel else .wri_layer_label(id),
    mean = d$mean * scale,
    median = d$q[2] * scale,
    q25 = d$q[1] * scale,
    q75 = d$q[3] * scale,
    west_median = west_med * scale,
    diff_vs_west = (d$mean - west_med) * scale,
    west_percentile = west_pct,
    n_cells = as.integer(n_valid),
    units = if (top == 100) "score 0-100" else "indicator 0-1",
    scale = scale,
    computed = computed,
    stringsAsFactors = FALSE
  )
}

#' Build a profile table from a raster whose layers are WRI ids
#' @keywords internal
#' @noRd
.wri_profile_table <- function(r, place, include) {
  cat <- .wri_catalog()
  pos <- match(tolower(names(r)), tolower(cat$id))
  known <- !is.na(pos)
  if (!any(known)) {
    stop("None of the layers are WRI layers (names: ",
         paste(utils::head(names(r), 5), collapse = ", "), "). ",
         "Name layers by WRI id, as wri_get() does.", call. = FALSE)
  }
  bench <- tryCatch(wri_benchmarks(), error = function(e) NULL)
  bench_row <- function(id) {
    if (is.null(bench)) return(NULL)
    i <- match(tolower(id), tolower(bench$id))
    if (is.na(i)) NULL else bench[i, , drop = FALSE]
  }

  rows <- list()
  for (i in which(known)) {
    info <- cat[pos[i], , drop = FALSE]
    id <- info$id
    # the WRI score is always part of a profile
    if (id != "WRI_score" && !info$dimension %in% include) next
    rows[[length(rows) + 1L]] <- .wri_profile_row(
      r[[i]], id, info, top = .wri_value_range(id)[[2]],
      bench = bench_row(id), place = place
    )
  }

  # Sense of place = mean of its two sub-domain domain scores, cell by cell
  sop_ids <- c("sense_of_place_iconic_places_domain_score",
               "sense_of_place_iconic_species_domain_score")
  sp <- match(sop_ids, tolower(names(r)))
  if ("domain_score" %in% include && !anyNA(sp)) {
    sop <- .wri_nanmean(list(r[[sp[1]]], r[[sp[2]]]), na.rm = TRUE)
    info <- data.frame(domain = "sense_of_place", subdomain = NA_character_,
                       dimension = "domain_score", stringsAsFactors = FALSE)
    rows[[length(rows) + 1L]] <- .wri_profile_row(
      sop, "sense_of_place_domain_score", info, top = 100, bench = NULL,
      place = place, computed = TRUE
    )
  }
  if (!length(rows)) {
    stop("No layers for the requested dimension(s): ",
         paste(include, collapse = ", "), ".", call. = FALSE)
  }
  out <- do.call(rbind, rows)

  dom_order <- ifelse(out$domain == "wri", 0L,
                      match(out$domain, .wri_domain_ids))
  sub_order <- ifelse(is.na(out$subdomain), 0L,
                      match(out$subdomain, names(.wri_subdomain_labels)))
  dim_order <- match(out$dimension, .wri_profile_dims)
  out <- out[order(dim_order, dom_order, sub_order), , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Resolve the `place` of wri_profile() to one area (SpatVector) and a name
#' @keywords internal
#' @noRd
.wri_profile_area <- function(place, aoi_crs = NULL, quiet = FALSE) {
  if (is.null(place)) {
    return(list(v = NULL, name = "Western US, British Columbia and Yukon"))
  }
  if (is.character(place) && length(place) > 1L) {
    stop("wri_profile() profiles one place; got ", length(place), ".\n",
         "Use wri_compare(c(", paste0("\"", utils::head(place, 2), "\"",
                                       collapse = ", "),
         if (length(place) > 2L) ", ...", ")) to profile several.",
         call. = FALSE)
  }
  pv <- .wri_places_vect(place, aoi_crs = aoi_crs, quiet = quiet)
  v <- pv$v
  gt <- terra::geomtype(v)
  if (!gt %in% c("polygons")) {
    stop("wri_profile() needs an area (polygons), not ", gt, ".\n",
         "For a point use wri_point(lon, lat, buffer_km = 5), or ",
         "wri_extract() for point values.", call. = FALSE)
  }
  name <- if (nrow(v) > 1L) {
    .wri_msg("Profiling ", nrow(v), " features as one area; use ",
             "wri_compare() to profile them separately.", quiet = quiet)
    nm <- pv$names
    if (length(nm) > 3L) paste0(paste(nm[1:3], collapse = " + "), " + ...")
    else paste(nm, collapse = " + ")
  } else {
    pv$names[1]
  }
  if (nrow(v) > 1L) v <- terra::aggregate(v)
  list(v = v, name = name)
}

#' Profile of a place across all WRI domains (a "report card")
#'
#' Summarises the WRI score and every domain for one area: the mean, median
#' and interquartile range of each layer inside the area, next to the
#' West-wide median (from [wri_benchmarks()]) and how far above or below it
#' the area is. Printing gives a compact text scorecard; `plot()` draws it
#' ([wri_plot_profile()] or [wri_plot_scorecard()]).
#'
#' **All values are on 0-100.** Domain scores and the WRI score already are;
#' 0-1 dimensions (status, resistance, recovery, resilience) are multiplied
#' by 100 so every row can be read and compared on one scale. Column
#' `scale` records the multiplier (1 or 100) and `units` the layer's native
#' units; divide by `scale` to get native values back.
#'
#' Sense of place has two sub-domains, iconic places and iconic species,
#' each reported in its own rows (`subdomain`). The profile also has a
#' combined "Sense of place" domain-score row (`computed = TRUE`, `id` =
#' `NA`): the cell-by-cell mean of the two sub-domain scores, which is the
#' sense-of-place value that enters the WRI score. There is no published
#' West-wide benchmark for it.
#'
#' By default layers are fetched with `res = "auto"`: the finest resolution
#' that keeps the download small (see [wri_get()]). Use `res = NULL` for
#' native 90 m (slow for large areas) or a number of metres.
#'
#' @param place The area: a place name (e.g. `"Butte County, CA"`,
#'   `"Oregon"`, see [wri_place()]), a `SpatVector` / `sf` polygon, or a
#'   vector file path. Several features are combined into one area.
#'   `NULL` profiles the whole index area (requires `raster` or a coarse
#'   `res`).
#' @param res Resolution passed to [wri_get()]: `"auto"` (default), `NULL`
#'   (native 90 m) or metres.
#' @param include Dimensions to include, any of `"domain_score"`,
#'   `"status"`, `"resistance"`, `"recovery"`, `"resilience"`. The WRI
#'   score is always included. The WRI publishes recovery only as
#'   indicators (no domain-level recovery layers), so `"recovery"` adds no
#'   rows and gives a warning.
#' @param aoi_crs CRS of `place` when it carries none.
#' @param quiet Logical; suppress progress messages.
#' @param raster Optional `SpatRaster` you already fetched (layer names =
#'   WRI ids, e.g. from [wri_get()] over a larger area). It is masked to
#'   `place` and summarised instead of downloading.
#' @param name Optional display name for the place (default: from the place
#'   name or the `name` column of the polygon).
#'
#' @return A data.frame of class `wri_profile`, one row per layer, with
#'   columns:
#'   * `place`, `domain` (`"wri"` for the WRI score), `domain_label`,
#'     `subdomain` (sense of place only), `dimension`, `id`, `label`;
#'   * `mean`, `median`, `q25`, `q75`: the layer inside the area (0-100);
#'   * `west_median`: West-wide median (0-100); `diff_vs_west` = `mean` -
#'     `west_median`; `west_percentile`: approximate share (0-100) of the
#'     West scoring below the area's mean;
#'   * `n_cells`: cells with data in the area (at the fetched resolution);
#'   * `units`, `scale`, `computed` (see Details).
#'
#'   Attribute `res` holds the cell size (m) the profile was computed at.
#'   `as.data.frame()` drops the class.
#'
#' @examples
#' # Offline: a profile from a raster you already have (synthetic here)
#' ids <- c("WRI_score", "water_domain_score", "species_domain_score",
#'          "water_status", "water_resilience")
#' r <- terra::rast(nrows = 20, ncols = 20, nlyrs = length(ids),
#'                  xmin = -2e6, xmax = -2e6 + 1800, ymin = 2e6,
#'                  ymax = 2e6 + 1800, crs = "EPSG:5070")
#' terra::values(r) <- cbind(runif(400, 60, 80), runif(400, 55, 85),
#'                           runif(400, 70, 90), runif(400), runif(400))
#' names(r) <- ids
#' p <- wri_profile(NULL, raster = r, name = "Example area")
#' p
#' if (requireNamespace("ggplot2", quietly = TRUE)) plot(p)
#'
#' \donttest{
#' if (interactive()) {
#'   butte <- wri_profile("Butte County, CA")
#'   butte
#'   plot(butte)
#'   plot(butte, type = "scorecard")
#' }
#' }
#' @family analysis
#' @export
wri_profile <- function(place, res = "auto",
                        include = c("domain_score", "status", "resistance",
                                    "resilience"),
                        aoi_crs = NULL, quiet = FALSE, raster = NULL,
                        name = NULL) {
  if (missing(place)) {
    stop("Give a place, e.g. wri_profile(\"Butte County, CA\").",
         call. = FALSE)
  }
  include <- .wri_match_dimension(include)
  if (!is.null(name) && (!is.character(name) || length(name) != 1L ||
                         is.na(name))) {
    stop("`name` must be a single string.", call. = FALSE)
  }
  area <- .wri_profile_area(place, aoi_crs = aoi_crs, quiet = quiet)
  place_name <- name %||% area$name
  ids <- .wri_profile_ids(include)
  # e.g. "recovery": the WRI publishes recovery only as indicators, so there
  # is no domain-level layer to profile. Say so instead of dropping silently.
  cat_dims <- .wri_catalog()$dimension[match(ids, .wri_catalog()$id)]
  no_layers <- setdiff(include, cat_dims)
  if (length(no_layers)) {
    warning("No domain-level layers are published for dimension(s): ",
            paste(no_layers, collapse = ", "), " (only indicators); ",
            "they are left out of the profile. See wri_layers(dimension = \"",
            no_layers[1], "\").", call. = FALSE)
  }

  if (is.null(raster)) {
    .wri_msg("Profiling ", place_name, ": fetching ", length(ids),
             " layers (res = ", if (is.null(res)) "native" else
               format(res), ") ...", quiet = quiet)
    r <- .wri_analysis_fetch(ids, aoi = area$v, res = res, mask = TRUE,
                             quiet = quiet)
  } else {
    .wri_check_raster(raster, "raster")
    keep <- tolower(names(raster)) %in% tolower(ids)
    if (!any(keep)) {
      stop("`raster` has none of the profile layers. Its layers must be ",
           "named by WRI id, e.g. \"WRI_score\", \"water_domain_score\".",
           call. = FALSE)
    }
    r <- raster[[which(keep)]]
    if (!is.null(area$v)) {
      vp <- terra::project(area$v, terra::crs(r))
      if (is.null(terra::intersect(terra::ext(r), terra::ext(vp)))) {
        stop("`place` does not overlap `raster`.", call. = FALSE)
      }
      r <- terra::mask(terra::crop(r, vp), vp)
    }
  }
  out <- .wri_profile_table(r, place_name, include)
  if (!any(is.finite(out$mean))) {
    warning("No WRI data inside ", place_name, ": every cell is missing. ",
            "Check that the place is inside the index area ",
            "(wri_study_area()).", call. = FALSE)
  }
  attr(out, "res") <- terra::res(r)[1]
  class(out) <- c("wri_profile", "data.frame")
  out
}

#' Profiles of several places, side by side
#'
#' Runs [wri_profile()] for each place and stacks the results, so places can
#' be compared domain by domain. Printing gives a table of places by
#' domain; `plot()` draws a dot plot ([wri_plot_compare()]).
#'
#' All place names are resolved before any data is downloaded, so a typo
#' fails fast. To compare many places in one region, fetch the region once
#' and pass it as `raster` (through `...`): every place is then cut from it
#' instead of downloaded separately.
#'
#' @param places Places to compare: a character vector of place names, a
#'   `SpatVector` / `sf` object (one place per feature, named by its `name`
#'   column), or a list of any area inputs accepted by [wri_profile()].
#' @param ... Passed to [wri_profile()]: `res`, `include`, `raster`.
#' @param aoi_crs CRS of `places` when it carries none.
#' @param quiet Logical; suppress progress messages.
#'
#' @return A data.frame of class `wri_comparison`: the rows of every
#'   profile (same columns as [wri_profile()]), places in input order.
#'
#' @examples
#' ids <- c("WRI_score", "water_domain_score", "species_domain_score")
#' r <- terra::rast(nrows = 20, ncols = 20, nlyrs = 3, xmin = 0,
#'                  xmax = 1800, ymin = 0, ymax = 1800, crs = "EPSG:5070")
#' terra::values(r) <- runif(1200, 50, 90)
#' names(r) <- ids
#' halves <- terra::vect(c("POLYGON((0 0, 900 0, 900 1800, 0 1800, 0 0))",
#'                         "POLYGON((900 0, 1800 0, 1800 1800, 900 1800, 900 0))"),
#'                       crs = "EPSG:5070")
#' halves$name <- c("West half", "East half")
#' cmp <- wri_compare(halves, raster = r, quiet = TRUE)
#' cmp
#' if (requireNamespace("ggplot2", quietly = TRUE)) plot(cmp)
#'
#' \donttest{
#' if (interactive()) {
#'   cmp <- wri_compare(c("Butte County, CA", "Boulder County, CO",
#'                        "Missoula County, MT"))
#'   plot(cmp)
#' }
#' }
#' @family analysis
#' @export
wri_compare <- function(places, ..., aoi_crs = NULL, quiet = FALSE) {
  if (missing(places) || is.null(places)) {
    stop("Give places to compare, e.g. wri_compare(c(\"Butte County, CA\", ",
         "\"Boulder County, CO\")).", call. = FALSE)
  }
  dots <- list(...)
  if ("name" %in% names(dots)) {
    stop("Places are named automatically; rename them in `places` ",
         "(e.g. a `name` column) instead of passing `name`.", call. = FALSE)
  }
  if (is.list(places) && !is.data.frame(places) &&
      !inherits(places, c("SpatVector", "sf", "sfc"))) {
    items <- lapply(places, function(p) {
      .wri_profile_area(p, aoi_crs = aoi_crs, quiet = TRUE)
    })
    nm <- names(places)
    if (!is.null(nm)) {
      for (i in seq_along(items)) {
        if (!is.na(nm[i]) && nzchar(nm[i])) items[[i]]$name <- nm[i]
      }
    }
  } else {
    pv <- .wri_places_vect(places, aoi_crs = aoi_crs, quiet = quiet)
    if (terra::geomtype(pv$v) != "polygons") {
      stop("wri_compare() needs areas (polygons), not ",
           terra::geomtype(pv$v), ". For points, use wri_point() buffers ",
           "or wri_extract().", call. = FALSE)
    }
    items <- lapply(seq_len(nrow(pv$v)), function(i) {
      list(v = pv$v[i], name = pv$names[i])
    })
  }
  if (!length(items)) stop("`places` is empty.", call. = FALSE)
  nms <- make.unique(vapply(items, function(it) it$name, character(1)),
                     sep = " #")

  profs <- lapply(seq_along(items), function(i) {
    p <- do.call(wri_profile, c(list(place = items[[i]]$v, aoi_crs = NULL,
                                     quiet = quiet, name = nms[i]), dots))
    list(df = as.data.frame(p), res = attr(p, "res"))
  })
  out <- do.call(rbind, lapply(profs, function(p) p$df))
  rownames(out) <- NULL
  attr(out, "res") <- vapply(profs, function(p) p$res %||% NA_real_,
                             numeric(1))
  names(attr(out, "res")) <- nms
  class(out) <- c("wri_comparison", "data.frame")
  out
}

# -----------------------------------------------------------------------------
# Methods
# -----------------------------------------------------------------------------

#' Profile values back in native units (for the viz module)
#' @keywords internal
#' @noRd
.wri_profile_native <- function(x) {
  d <- x
  class(d) <- "data.frame"
  if ("scale" %in% names(d)) {
    s <- as.numeric(d$scale)
    s[is.na(s) | s == 0] <- 1
    for (col in intersect(c("mean", "median", "q25", "q75", "west_median",
                            "diff_vs_west"), names(d))) {
      d[[col]] <- d[[col]] / s
    }
    d$scale <- 1  # now native units: plotting must not divide again
  }
  d
}

#' Printing symbols for scorecards (UTF-8 with ASCII fallback)
#' @keywords internal
#' @noRd
.wri_card_symbols <- function(utf8 = .wri_utf8()) {
  if (utf8) {
    list(full = "\u2588", empty = "\u2591", up = "\u25b2", down = "\u25bc",
         same = "=", dot = " \u00b7 ", dash = "\u2014")
  } else {
    list(full = "#", empty = ".", up = "^", down = "v", same = "=",
         dot = " - ", dash = "-")
  }
}

#' A text bar for a 0-100 value
#' @keywords internal
#' @noRd
.wri_text_bar <- function(value, width, sym) {
  vapply(value, function(v) {
    if (!is.finite(v)) return(strrep(" ", width))
    k <- max(0L, min(width, as.integer(round(v / 100 * width))))
    paste0(strrep(sym$full, k), strrep(sym$empty, width - k))
  }, character(1))
}

#' Arrow + signed difference vs the West
#' @keywords internal
#' @noRd
.wri_diff_text <- function(diff, sym, digits = 1, tol = 0.5) {
  vapply(diff, function(d) {
    if (!is.finite(d)) return("")
    arrow <- if (d >= tol) sym$up else if (d <= -tol) sym$down else sym$same
    paste(arrow, formatC(d, format = "f", digits = digits, flag = "+"))
  }, character(1))
}

#' @rdname wri_profile
#' @param x A `wri_profile`.
#' @param digits Decimals shown.
#' @param width Width of the bars in characters.
#' @export
print.wri_profile <- function(x, digits = 1, width = 20, ...) {
  need <- c("place", "domain_label", "dimension", "mean")
  if (!all(need %in% names(x)) || !nrow(x)) {
    print(as.data.frame(x), ...)
    return(invisible(x))
  }
  sym <- .wri_card_symbols()
  fmt <- function(v) ifelse(is.finite(v),
                            formatC(v, format = "f", digits = digits,
                                    width = 5), "   NA")
  res <- attr(x, "res")
  for (pl in unique(x$place)) {
    d <- x[x$place == pl, , drop = FALSE]
    class(d) <- "data.frame"
    cat(.wri_text(paste0("WRI profile", sym$dot, pl)), "\n", sep = "")
    n <- d$n_cells[d$domain %in% "wri"]
    info <- c(
      if (length(n) && is.finite(n[1])) paste0(
        format(n[1], big.mark = ",", scientific = FALSE), " cells"),
      if (length(res) == 1L && is.finite(res)) paste0("at ", round(res), " m"),
      "scores 0-100 (0-1 dimensions x 100)"
    )
    cat(.wri_text(paste(info, collapse = sym$dot)), "\n", sep = "")
    lab <- ifelse(is.na(d$subdomain %||% NA), d$domain_label,
                  paste0("  ", d$domain_label))
    lab <- .wri_text(lab)
    lw <- max(nchar(lab, type = "width"), 14L)
    has_west <- "west_median" %in% names(d) && any(is.finite(d$west_median))
    dims <- unique(d$dimension)
    for (dm in dims) {
      rows <- which(d$dimension == dm)
      title <- if (dm %in% names(.wri_dimension_labels))
        .wri_dimension_labels[[dm]] else dm
      cat("\n", formatC(title, width = -(lw + 2L)),
          formatC("Mean", width = 5), " ", strrep(" ", width),
          if (has_west) "   West  vs West", "\n", sep = "")
      # indent sub-domains only under their "Sense of place" row
      parent <- any(d$computed[rows] %in% TRUE)
      for (i in rows) {
        lab_i <- if (!parent && !is.na(d$subdomain[i] %||% NA)) {
          trimws(lab[i])
        } else lab[i]
        diff <- if (has_west) .wri_diff_text(d$diff_vs_west[i], sym, digits)
        else ""
        west <- if (has_west) {
          if (is.finite(d$west_median[i])) fmt(d$west_median[i]) else
            formatC(sym$dash, width = 5)
        }
        note <- if (isTRUE(d$computed[i])) {
          "  (cell-wise mean of sub-domains)"
        } else ""
        cat("  ", formatC(lab_i, width = -lw), fmt(d$mean[i]), " ",
            .wri_text_bar(d$mean[i], width, sym),
            if (has_west) paste0("  ", west, "  ", diff),
            note, "\n", sep = "")
      }
    }
    if (has_west) {
      cat("\n", .wri_text(paste0(
        "West = West-wide median; ", sym$up, "/", sym$down,
        " = at least 0.5 points above/below it.")), "\n", sep = "")
    }
  }
  invisible(x)
}

#' @rdname wri_profile
#' @param type Plot type: `"lollipop"` ([wri_plot_profile()], default) or
#'   `"scorecard"` ([wri_plot_scorecard()]).
#' @param ... Passed to the plotting function (e.g. `show_west`, `title`);
#'   ignored by `as.data.frame()`.
#' @export
plot.wri_profile <- function(x, type = c("lollipop", "scorecard"), ...) {
  type <- match.arg(type)
  d <- .wri_profile_native(x)
  if (type == "scorecard") wri_plot_scorecard(d, ...) else
    wri_plot_profile(d, ...)
}

#' @rdname wri_profile
#' @param row.names,optional Ignored (for compatibility with the generic).
#' @export
as.data.frame.wri_profile <- function(x, row.names = NULL, optional = FALSE,
                                      ...) {
  class(x) <- "data.frame"
  x
}

#' @rdname wri_compare
#' @param x A `wri_comparison`.
#' @param digits Decimals shown.
#' @export
print.wri_comparison <- function(x, digits = 1, ...) {
  need <- c("place", "domain_label", "dimension", "mean")
  if (!all(need %in% names(x)) || !nrow(x)) {
    print(as.data.frame(x), ...)
    return(invisible(x))
  }
  d <- x
  class(d) <- "data.frame"
  places <- unique(d$place)
  sym <- .wri_card_symbols()
  cat(.wri_text(paste0("WRI comparison", sym$dot, length(places),
                       " places", sym$dot,
                       "scores 0-100 (0-1 dimensions x 100)")), "\n", sep = "")
  pw <- max(8L, min(16L, max(nchar(places, type = "width"))))
  short <- .wri_trunc(places, pw)
  for (dm in unique(d$dimension)) {
    dd <- d[d$dimension == dm, , drop = FALSE]
    key <- paste(dd$domain, dd$subdomain, dd$domain_label)
    rows <- unique(key)
    lab <- dd$domain_label[match(rows, key)]
    sub <- dd$subdomain[match(rows, key)]
    lab <- .wri_text(ifelse(is.na(sub), lab, paste0("  ", lab)))
    lw <- max(nchar(lab, type = "width"), 14L)
    title <- if (dm %in% names(.wri_dimension_labels))
      .wri_dimension_labels[[dm]] else dm
    west <- dd$west_median[match(rows, key)]
    cat("\n", formatC(title, width = -lw),
        paste(formatC(.wri_text(short), width = pw), collapse = " "),
        " ", formatC("West", width = 6), "\n", sep = "")
    for (j in seq_along(rows)) {
      vals <- vapply(places, function(pl) {
        v <- dd$mean[key == rows[j] & dd$place == pl]
        if (length(v) && is.finite(v[1])) {
          formatC(v[1], format = "f", digits = digits, width = pw)
        } else formatC("-", width = pw)
      }, character(1))
      w <- if (is.finite(west[j])) formatC(west[j], format = "f",
                                             digits = digits, width = 6) else
        formatC("-", width = 6)
      cat(formatC(lab[j], width = -lw), paste(vals, collapse = " "), " ", w,
          "\n", sep = "")
    }
  }
  wri <- d[d$domain == "wri" & is.finite(d$mean), , drop = FALSE]
  if (nrow(wri) > 1L) {
    best <- wri$place[which.max(wri$mean)]
    cat("\n", .wri_text(paste0("Highest WRI score: ", best, " (",
                               formatC(max(wri$mean), format = "f",
                                       digits = digits), ").")), "\n",
        sep = "")
  }
  invisible(x)
}

#' @rdname wri_compare
#' @param dimension Dimension to plot (default `"domain_score"`).
#' @param ... Passed to [wri_plot_compare()] (e.g. `show_west`); ignored by
#'   `as.data.frame()`.
#' @export
plot.wri_comparison <- function(x, dimension = "domain_score", ...) {
  wri_plot_compare(.wri_profile_native(x), dimension = dimension, ...)
}

#' @rdname wri_compare
#' @param row.names,optional Ignored (for compatibility with the generic).
#' @export
as.data.frame.wri_comparison <- function(x, row.names = NULL,
                                         optional = FALSE, ...) {
  class(x) <- "data.frame"
  x
}
