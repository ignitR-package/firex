# =============================================================================
# WRI formulas (module D)
#
# The exact arithmetic of the WRI pipeline
# (wri-public/templates_and_functions/score_calculation_template.R), so users
# can rebuild or re-weight scores from the published layers:
#
#   status / resistance / recovery = mean of their indicators (na.rm)
#   resilience   = 1 - (1 - resistance) * (1 - recovery)
#   domain_score = mean(status, resilience, na.rm = TRUE) * 100, except
#                  communities, infrastructure and iconic places, whose
#                  status is only a presence mask: there domain_score =
#                  resilience * 100 (infrastructure_status is 1 everywhere
#                  and must not be averaged in)
#   WRI_score    = mean of the 8 domain scores (na.rm), where
#                  sense_of_place = mean(iconic_places, iconic_species, na.rm)
#
# Verified against the hosted COGs (2026-12-09, native 256 x 256 window near
# Sacramento): the na.rm composite reproduces WRI_score to < 4e-6 and the
# water domain score to < 7e-6.
#
# Every function works on plain numerics (vectorised, recycled) AND on terra
# SpatRasters (cell-wise, layer-wise for multi-layer inputs); numerics and
# rasters can be mixed (a number acts as a constant layer).
# =============================================================================

#' Is `x` a usable formula input (numeric or SpatRaster)?
#' @keywords internal
#' @noRd
.wri_check_formula_arg <- function(x, arg) {
  if (inherits(x, "SpatRaster")) {
    if (terra::nlyr(x) < 1L) stop("`", arg, "` has no layers.", call. = FALSE)
    return(invisible(TRUE))
  }
  if (is.logical(x) && all(is.na(x))) return(invisible(TRUE)) # bare NA
  if (!is.numeric(x)) {
    stop("`", arg, "` must be numeric or a terra SpatRaster, not ",
         class(x)[1], ".", call. = FALSE)
  }
  if (!length(x)) stop("`", arg, "` is empty.", call. = FALSE)
  invisible(TRUE)
}

#' Common length of numeric inputs (R recycling rules, but strict)
#' @keywords internal
#' @noRd
.wri_common_length <- function(xs, args) {
  num <- !vapply(xs, inherits, logical(1), what = "SpatRaster")
  if (!any(num)) return(NA_integer_)
  lens <- vapply(xs[num], length, integer(1))
  if (!all(num) && any(lens > 1L)) {
    # terra would recycle a vector over the layers of the raster (one value
    # per layer), silently turning one layer into several: refuse instead.
    bad <- which(lens > 1L)
    stop("Numbers combined with a SpatRaster must be single values (",
         paste0("`", args[num][bad], "` has ", lens[bad], collapse = ", "),
         "). Use one number, or make it a raster on the same grid.",
         call. = FALSE)
  }
  n <- max(lens)
  bad <- lens != 1L & lens != n
  if (any(bad)) {
    stop("Inputs have incompatible lengths (",
         paste0("`", args[num], "` = ", lens, collapse = ", "),
         "). Give vectors of the same length, or single values.",
         call. = FALSE)
  }
  n
}

#' Warn when numeric inputs fall outside the expected range
#'
#' Catches the most common mistake: passing 0-100 scores where 0-1 values are
#' expected (or the reverse). Rasters are checked only when terra already
#' knows their min/max (no extra pass over the data).
#' @keywords internal
#' @noRd
.wri_check_range <- function(x, arg, range = c(0, 1), tol = 1e-6) {
  rng <- if (inherits(x, "SpatRaster")) {
    if (!all(terra::hasMinMax(x))) return(invisible(TRUE))
    mm <- terra::minmax(x)
    c(min(mm[1, ], na.rm = TRUE), max(mm[2, ], na.rm = TRUE))
  } else {
    v <- suppressWarnings(as.numeric(x))
    v <- v[is.finite(v)]
    if (!length(v)) return(invisible(TRUE))
    range(v)
  }
  if (any(!is.finite(rng))) return(invisible(TRUE))
  if (rng[1] < range[1] - tol || rng[2] > range[2] + tol) {
    hint <- if (range[2] == 1 && rng[2] <= 100) {
      " Did you pass 0-100 scores? Divide them by 100 first."
    } else ""
    warning("`", arg, "` has values outside ", range[1], "-", range[2],
            " (", signif(rng[1], 4), " to ", signif(rng[2], 4), ").", hint,
            call. = FALSE)
  }
  invisible(TRUE)
}

#' Run terra arithmetic with a helpful error when grids do not match
#' @keywords internal
#' @noRd
.wri_raster_math <- function(expr) {
  tryCatch(expr, error = function(e) {
    msg <- conditionMessage(e)
    if (grepl("extent|resolution|geometr|dimension|number of", msg,
              ignore.case = TRUE)) {
      stop("The rasters are not on the same grid (", msg, ").\n",
           "Fetch them together with wri_get(c(...), aoi = ...) so they ",
           "are aligned, or align them with terra::resample().",
           call. = FALSE)
    }
    stop(e)
  })
}

#' Mean of several inputs, cell-wise / element-wise, with na.rm semantics
#'
#' mean(x1, ..., xk, na.rm = TRUE) for each cell or element: the average of
#' the non-missing inputs, NA when all are missing. Works layer-wise for
#' multi-layer rasters (terra::mean() would collapse all layers into one),
#' and for any mix of numerics and SpatRasters.
#'
#' @param xs List of numerics and/or SpatRasters.
#' @param na.rm Logical; FALSE gives the plain mean (NA if any input is NA).
#' @keywords internal
#' @noRd
.wri_nanmean <- function(xs, na.rm = TRUE) {
  if (length(xs) == 1L) {
    x <- xs[[1]]
    if (!inherits(x, "SpatRaster")) x <- as.numeric(x)
    return(x)
  }
  is_r <- vapply(xs, inherits, logical(1), what = "SpatRaster")
  if (!any(is_r)) {
    n <- .wri_common_length(xs, paste0("input ", seq_along(xs)))
    m <- vapply(xs, function(v) rep_len(as.numeric(v), n), numeric(n))
    if (!is.matrix(m)) m <- matrix(m, nrow = n)
    out <- rowMeans(m, na.rm = na.rm)
    out[is.nan(out)] <- NA_real_
    return(out)
  }
  .wri_raster_math({
    if (!isTRUE(na.rm)) {
      return(Reduce(`+`, xs) / length(xs))
    }
    zero <- lapply(xs, function(v) {
      if (inherits(v, "SpatRaster")) terra::ifel(is.na(v), 0, v) else
        ifelse(is.na(v), 0, v)
    })
    cnt <- lapply(xs, function(v) {
      if (inherits(v, "SpatRaster")) !is.na(v) else as.numeric(!is.na(v))
    })
    s <- Reduce(`+`, zero)
    k <- Reduce(`+`, cnt)
    # 0 / 0 -> NaN -> NA for cells where every input is missing
    terra::ifel(k == 0, NA, s / k)
  })
}

#' Rename output layers following the WRI naming pattern
#' @keywords internal
#' @noRd
.wri_rename_like <- function(out, template, pattern, replacement, default) {
  if (!inherits(out, "SpatRaster")) return(out)
  nm <- if (inherits(template, "SpatRaster")) names(template) else character()
  if (length(nm) == terra::nlyr(out) && all(grepl(pattern, nm))) {
    names(out) <- sub(pattern, replacement, nm)
  } else if (terra::nlyr(out) == 1L) {
    names(out) <- default
  } else {
    names(out) <- paste0(default, "_", seq_len(terra::nlyr(out)))
  }
  out
}

#' Resilience from resistance and recovery
#'
#' Applies the WRI resilience formula
#' \deqn{resilience = 1 - (1 - resistance) \times (1 - recovery)}{resilience
#' = 1 - (1 - resistance) * (1 - recovery)}
#' A place is resilient when it either resists fire well *or* recovers well:
#' resilience is high unless both are low.
#'
#' Works cell-wise on `SpatRaster`s (layer by layer for multi-layer inputs)
#' and element-wise on numeric vectors; a single number can be combined with
#' a raster. Missing values propagate (a cell without resistance or recovery
#' has no resilience), exactly as in the WRI pipeline.
#'
#' @param resistance,recovery Resistance and recovery on the 0-1 scale:
#'   numeric vectors (recycled if one has length 1) or `SpatRaster`s on the
#'   same grid (e.g. from [wri_get()]).
#'
#' @return Same type as the inputs: a numeric vector, or a `SpatRaster`
#'   (layers named `<domain>_resilience` when the inputs follow the WRI
#'   naming, else `"resilience"`). Values are on 0-1.
#'
#' @examples
#' wri_resilience(resistance = 0.4, recovery = 0.5)  # 0.7
#' wri_resilience(c(0.2, 0.9, NA), 0.5)
#'
#' # On rasters (synthetic example)
#' r1 <- terra::rast(nrows = 2, ncols = 2, vals = c(0.1, 0.4, 0.8, NA))
#' r2 <- terra::rast(nrows = 2, ncols = 2, vals = 0.5)
#' terra::values(wri_resilience(r1, r2))
#' @family formulas
#' @export
wri_resilience <- function(resistance, recovery) {
  .wri_check_formula_arg(resistance, "resistance")
  .wri_check_formula_arg(recovery, "recovery")
  .wri_common_length(list(resistance, recovery), c("resistance", "recovery"))
  .wri_check_range(resistance, "resistance")
  .wri_check_range(recovery, "recovery")
  if (!inherits(resistance, "SpatRaster") && !inherits(recovery, "SpatRaster")) {
    return(1 - (1 - as.numeric(resistance)) * (1 - as.numeric(recovery)))
  }
  out <- .wri_raster_math(1 - (1 - resistance) * (1 - recovery))
  .wri_rename_like(out, resistance, "resistance$", "resilience", "resilience")
}

#' Domain score from status and resilience
#'
#' Applies the WRI domain-score formula
#' \deqn{domain\_score = 100 \times mean(status, resilience)}{domain_score =
#' 100 * mean(status, resilience)}
#' where the mean ignores a missing input (as `terra::mean(..., na.rm =
#' TRUE)` does in the WRI pipeline): if only one of the two is available the
#' score is that value times 100.
#'
#' This holds for air quality, livelihoods, natural habitats, species,
#' water and iconic species. Three published domain scores are instead
#' 100 x resilience, because their status is only a presence mask and is
#' not averaged in: communities (no status layer), infrastructure
#' (`infrastructure_status` is 1 wherever it is defined) and iconic places
#' (`sense_of_place_iconic_places_status_presence`). To rebuild those, pass
#' `status = NA`, e.g. `wri_domain_score(NA, r$infrastructure_resilience)`.
#' Passing the mask as `status` gives 100 x mean(1, resilience), about 20
#' points above the published infrastructure score West-wide, so
#' `wri_domain_score()` warns when `status` is one of these mask layers.
#'
#' @param status,resilience Status and resilience on the 0-1 scale: numeric
#'   vectors or `SpatRaster`s on the same grid. Pass `NA` for a missing
#'   component (and for communities, infrastructure and iconic places, see
#'   Details).
#'
#' @return A numeric vector or `SpatRaster` of domain scores on 0-100
#'   (raster layers named `<domain>_domain_score` when the inputs follow the
#'   WRI naming).
#'
#' @examples
#' wri_domain_score(status = 0.8, resilience = 0.6)   # 70
#' wri_domain_score(status = NA, resilience = 0.6)    # 60 (status missing)
#'
#' # Infrastructure, communities, iconic places: 100 x resilience
#' wri_domain_score(status = NA, resilience = 0.59)   # 59
#'
#' # Rebuild a domain score from its parts
#' res <- wri_resilience(resistance = 0.5, recovery = 0.4)
#' wri_domain_score(status = 0.9, resilience = res)
#' @family formulas
#' @export
wri_domain_score <- function(status, resilience) {
  .wri_check_formula_arg(status, "status")
  .wri_check_formula_arg(resilience, "resilience")
  .wri_common_length(list(status, resilience), c("status", "resilience"))
  .wri_check_range(status, "status")
  .wri_check_range(resilience, "resilience")
  if (inherits(status, "SpatRaster")) {
    mask_nm <- grepl("^(infrastructure|communities)_status$|iconic_places_status",
                     tolower(names(status)))
    if (any(mask_nm)) {
      warning("`status` layer(s) ", paste(names(status)[mask_nm],
                                          collapse = ", "),
              " only mark where the domain is evaluated; the published ",
              "domain score is 100 x resilience. Use `status = NA` to ",
              "reproduce it.", call. = FALSE)
    }
  }
  out <- .wri_nanmean(list(status, resilience), na.rm = TRUE)
  out <- if (inherits(out, "SpatRaster")) .wri_raster_math(out * 100) else
    out * 100
  tmpl <- if (inherits(resilience, "SpatRaster")) resilience else status
  .wri_rename_like(out, tmpl, "(status|resilience)$", "domain_score",
                   "domain_score")
}

#' Dimension score (status, resistance or recovery) from indicators
#'
#' In the WRI, each dimension of a domain is the plain mean of its
#' indicators, ignoring missing indicators cell by cell. Use this to
#' recompute a dimension, or to build a custom one from a subset of
#' indicators.
#'
#' @param ... Indicators on the 0-1 scale: numeric vectors or `SpatRaster`s
#'   on the same grid, or a single multi-layer `SpatRaster` (each layer is
#'   one indicator) or a list of them.
#' @param na.rm Logical. `TRUE` (default, as in the WRI pipeline) averages
#'   the indicators that are available; `FALSE` gives `NA` when any is
#'   missing.
#'
#' @return A numeric vector or single-layer `SpatRaster` on 0-1.
#'
#' @examples
#' wri_dimension_score(0.2, 0.4, NA)   # 0.3
#' wri_dimension_score(c(0.2, 0.5), c(0.4, NA))
#' @family formulas
#' @export
wri_dimension_score <- function(..., na.rm = TRUE) {
  xs <- .wri_formula_inputs(list(...))
  if (!length(xs)) stop("Give at least one indicator.", call. = FALSE)
  for (i in seq_along(xs)) {
    .wri_check_formula_arg(xs[[i]], names(xs)[i])
    .wri_check_range(xs[[i]], names(xs)[i])
  }
  .wri_common_length(xs, names(xs))
  out <- .wri_nanmean(xs, na.rm = na.rm)
  if (inherits(out, "SpatRaster") && terra::nlyr(out) == 1L) {
    names(out) <- "dimension_score"
  }
  out
}

#' Flatten formula inputs: a list, or one multi-layer SpatRaster -> list
#'
#' Returns a named list (names from the arguments, list elements or raster
#' layer names; "input_<i>" where none).
#' @keywords internal
#' @noRd
.wri_formula_inputs <- function(dots) {
  unnamed_one <- length(dots) == 1L &&
    (is.null(names(dots)) || !nzchar(names(dots)[1]))
  if (unnamed_one) {
    one <- dots[[1]]
    if (inherits(one, "SpatRaster") && terra::nlyr(one) > 1L) {
      dots <- lapply(seq_len(terra::nlyr(one)), function(i) one[[i]])
      names(dots) <- names(one)
    } else if (is.list(one) && !inherits(one, "SpatRaster")) {
      dots <- as.list(one)
    }
  }
  if (!length(dots)) return(list())
  nm <- names(dots)
  if (is.null(nm)) nm <- rep("", length(dots))
  for (i in seq_along(dots)) {
    if (!nzchar(nm[i]) && inherits(dots[[i]], "SpatRaster") &&
        terra::nlyr(dots[[i]]) == 1L) {
      nm[i] <- names(dots[[i]])
    }
  }
  nm[!nzchar(nm)] <- paste0("input_", which(!nzchar(nm)))
  names(dots) <- nm
  dots
}

#' Map composite input names to canonical domain / sub-domain ids
#'
#' Accepts domain ids, labels and layer ids ("water_domain_score",
#' "sense_of_place_iconic_places_domain_score").
#' @keywords internal
#' @noRd
.wri_composite_names <- function(nm) {
  key <- .wri_norm_key(nm)
  key <- sub("_domain_score$", "", key)
  key <- sub("^sense_of_place_(iconic_places|iconic_species)$", "\\1", key)
  vapply(seq_along(key), function(i) {
    tryCatch(.wri_match_domain(key[i]), error = function(e) {
      stop("Cannot tell which domain `", nm[i], "` is.\n",
           "Name each input by its domain, e.g. wri_composite(",
           "air_quality = ..., water = ...), or pass a SpatRaster whose ",
           "layers are WRI domain-score ids (from wri_get()).",
           call. = FALSE)
    })
  }, character(1))
}

#' WRI score (composite) from domain scores
#'
#' Combines domain scores into the overall Wildfire Resilience Index exactly
#' as the WRI pipeline does: the unweighted mean of the 8 domain scores,
#' ignoring missing domains cell by cell. The two sense-of-place sub-domains
#' are averaged first (`sense_of_place = mean(iconic_places,
#' iconic_species)`), so they count as one domain.
#'
#' Inputs are matched by name, so any order works and labels or layer ids
#' are fine: `water`, `"Air quality"`, `water_domain_score`,
#' `sense_of_place_iconic_places_domain_score`. The easiest call is
#' `wri_composite(wri_get(<domain score ids>, aoi = ...))`.
#'
#' Supplying fewer than 8 domains is allowed (e.g. to see the index without
#' one domain) but gives a warning, because the result is then not the
#' published WRI score. Use `weights` for a custom, weighted index.
#'
#' @param ... Domain scores on 0-100, named by domain: numerics, single-layer
#'   `SpatRaster`s, a named list of them, or one multi-layer `SpatRaster`
#'   whose layer names are domain-score ids. A `WRI_score` layer, if
#'   present, is ignored.
#' @param na.rm Logical. `TRUE` (default, as in the pipeline) averages the
#'   available domains; `FALSE` gives `NA` wherever any domain is missing.
#' @param weights Optional named numeric vector of domain weights (names =
#'   domain ids, e.g. `c(water = 2)`); unnamed domains get weight 1. Weights
#'   are normalised over the domains available in each cell. `NULL`
#'   (default) = the published, unweighted index.
#'
#' @return A numeric vector or single-layer `SpatRaster` named `"WRI_score"`
#'   on 0-100.
#'
#' @examples
#' scores <- c(air_quality = 75, communities = 60, infrastructure = 70,
#'             livelihoods = 65, natural_habitats = 80, iconic_places = 84,
#'             iconic_species = 78, species = 77, water = 69)
#' wri_composite(as.list(scores))
#'
#' # Same thing, by hand: sense of place is the mean of its two sub-domains
#' mean(c(75, 60, 70, 65, 80, mean(c(84, 78)), 77, 69))
#'
#' # A what-if index that doubles the weight of water
#' wri_composite(as.list(scores), weights = c(water = 2))
#'
#' \donttest{
#' if (interactive()) {
#'   ids <- wri_layers(level = "domain")$id
#'   r <- wri_get(ids, aoi = "Butte County, CA", res = "auto")
#'   wri_composite(r)
#' }
#' }
#' @family formulas
#' @export
wri_composite <- function(..., na.rm = TRUE, weights = NULL) {
  xs <- .wri_formula_inputs(list(...))
  if (!length(xs)) {
    stop("Give domain scores, e.g. wri_composite(air_quality = 70, ",
         "water = 65, ...), or a SpatRaster of domain-score layers.",
         call. = FALSE)
  }
  drop <- tolower(names(xs)) %in% c("wri_score", "wri")
  if (any(drop)) xs <- xs[!drop]
  if (!length(xs)) stop("Only a WRI_score was supplied; give domain scores.",
                        call. = FALSE)
  for (i in seq_along(xs)) .wri_check_formula_arg(xs[[i]], names(xs)[i])
  .wri_common_length(xs, names(xs))

  dom <- .wri_composite_names(names(xs))
  if (anyDuplicated(dom)) {
    stop("Domain(s) given more than once: ",
         paste(unique(dom[duplicated(dom)]), collapse = ", "), ".",
         call. = FALSE)
  }
  names(xs) <- dom
  for (i in seq_along(xs)) .wri_check_range(xs[[i]], dom[i], c(0, 100))
  num_max <- suppressWarnings(max(unlist(lapply(xs[!vapply(
    xs, inherits, logical(1), what = "SpatRaster")], as.numeric)),
    na.rm = TRUE))
  if (is.finite(num_max) && num_max <= 1 && length(xs) > 1L) {
    warning("All domain scores are <= 1; WRI domain scores are on 0-100. ",
            "Did you pass 0-1 values?", call. = FALSE)
  }

  # Sense of place = mean of its two sub-domains (computed first)
  sub <- intersect(c("iconic_places", "iconic_species"), dom)
  if (length(sub)) {
    if ("sense_of_place" %in% dom) {
      warning("Both `sense_of_place` and its sub-domain(s) (",
              paste(sub, collapse = ", "), ") were given; using ",
              "`sense_of_place` and ignoring the sub-domains.",
              call. = FALSE)
    } else {
      xs$sense_of_place <- .wri_nanmean(unname(xs[sub]), na.rm = na.rm)
    }
    xs <- xs[setdiff(names(xs), sub)]
  }
  xs <- xs[intersect(.wri_domain_ids, names(xs))]
  missing_dom <- setdiff(.wri_domain_ids, names(xs))
  if (length(missing_dom)) {
    warning("WRI score computed from ", length(xs), " of 8 domains (missing: ",
            paste(missing_dom, collapse = ", "), "); it is not the published ",
            "WRI score.", call. = FALSE)
  }

  if (is.null(weights)) {
    out <- .wri_nanmean(unname(xs), na.rm = na.rm)
  } else {
    w <- .wri_composite_weights(weights, names(xs))
    out <- .wri_weighted_mean(unname(xs), w, na.rm = na.rm)
  }
  if (inherits(out, "SpatRaster")) {
    names(out) <- if (terra::nlyr(out) == 1L) "WRI_score" else
      paste0("WRI_score_", seq_len(terra::nlyr(out)))
  }
  out
}

#' Validate composite weights -> numeric vector aligned with `domains`
#' @keywords internal
#' @noRd
.wri_composite_weights <- function(weights, domains) {
  if (!is.numeric(weights) || anyNA(weights) || any(weights < 0) ||
      is.null(names(weights)) || any(!nzchar(names(weights)))) {
    stop("`weights` must be a named, non-negative numeric vector, e.g. ",
         "c(water = 2, species = 0.5).", call. = FALSE)
  }
  wn <- .wri_composite_names(names(weights))
  wn[wn %in% c("iconic_places", "iconic_species")] <- "sense_of_place"
  if (anyDuplicated(wn)) {
    stop("`weights` names a domain more than once.", call. = FALSE)
  }
  unused <- setdiff(wn, domains)
  if (length(unused)) {
    warning("`weights` for domain(s) not supplied are ignored: ",
            paste(unused, collapse = ", "), ".", call. = FALSE)
  }
  w <- rep(1, length(domains))
  hit <- match(domains, wn)
  w[!is.na(hit)] <- weights[hit[!is.na(hit)]]
  if (all(w == 0)) stop("All weights are zero.", call. = FALSE)
  w
}

#' Weighted mean with na.rm semantics (numeric or raster)
#' @keywords internal
#' @noRd
.wri_weighted_mean <- function(xs, w, na.rm = TRUE) {
  is_r <- vapply(xs, inherits, logical(1), what = "SpatRaster")
  if (!any(is_r)) {
    n <- .wri_common_length(xs, paste0("input ", seq_along(xs)))
    m <- vapply(xs, function(v) rep_len(as.numeric(v), n), numeric(n))
    if (!is.matrix(m)) m <- matrix(m, nrow = n)
    wm <- matrix(w, nrow = n, ncol = length(w), byrow = TRUE)
    ok <- !is.na(m)
    if (!isTRUE(na.rm)) {
      out <- rowSums(m * wm) / sum(w)
    } else {
      out <- rowSums(ifelse(ok, m, 0) * wm) / rowSums(ok * wm)
    }
    out[!is.finite(out)] <- NA_real_
    return(out)
  }
  .wri_raster_math({
    if (!isTRUE(na.rm)) {
      return(Reduce(`+`, Map(`*`, xs, w)) / sum(w))
    }
    num <- Reduce(`+`, Map(function(v, wi) {
      if (inherits(v, "SpatRaster")) terra::ifel(is.na(v), 0, v) * wi else
        ifelse(is.na(v), 0, v) * wi
    }, xs, w))
    den <- Reduce(`+`, Map(function(v, wi) {
      if (inherits(v, "SpatRaster")) (!is.na(v)) * wi else
        as.numeric(!is.na(v)) * wi
    }, xs, w))
    terra::ifel(den == 0, NA, num / den)
  })
}
