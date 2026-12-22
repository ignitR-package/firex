# =============================================================================
# GDAL / cloud-optimized GeoTIFF mechanics (module C)
#
# * GDAL configuration for fast HTTP range reads, set and always restored.
# * /vsicurl/ paths for power users.
# * Overview selection: which internal COG overview (if any) can stand in for
#   an aggregate of the native 90 m grid without losing coverage.
#
# Why the overview logic exists: the KNB overviews were built with
# NaN-propagating averaging, so for about half the layers every NaN in a 2 x 2
# window poisons the coarser cell and coverage erodes level by level
# (SPEC section 8). inst/extdata/overview_health.csv records, per layer and
# measured level, the share of valid cells kept relative to native
# (`rel_to_native`). A level is *usable* when it keeps >= 90 %.
#
# Overviews are only read when averaging native cells would exceed
# getOption("firex.max_read_cells") (see .wri_plan_read()); below that budget
# firex always averages native cells with na.rm, which is exact.
#
# NOTE (WRI_score-baseline tautology): data-raw/layer_facts.py computes
#   rel_to_native = frac / wri_ov[f] / (native / wri_native)
# i.e. relative to WRI_score's *own overviews*, which are NaN-eroded too
# (its valid_frac falls 0.234 -> 0.199 from 16x to 128x). For WRI_score this
# is 1 at every level by construction, and every layer sharing its NaN mask
# (species*, water*, iconic_species*) also scores ~1 and is marked "usable"
# even though it loses cells along coasts and other NaN edges (e.g. 57 % of
# the 1,440 m cells around Puget Sound). So "usable" means "no worse than
# WRI_score", not "complete". When the table is next re-measured, compare each
# layer's overview against its own native cells aggregated with na.rm at the
# same factor (or rebuild the overviews nodata-aware:
# data-raw/rebuild_cog_overviews.sh).
# =============================================================================

#' GDAL configuration used for every remote read
#'
#' * GDAL_DISABLE_READDIR_ON_OPEN / CPL_VSIL_CURL_ALLOWED_EXTENSIONS: do not
#'   list the KNB directory or probe sidecar files on open (saves requests).
#' * GDAL_HTTP_MULTIRANGE / MERGE_CONSECUTIVE_RANGES: fetch many tiles per
#'   request.
#' * VSI_CACHE: keep recently read blocks in memory.
#' * GDAL_HTTP_MAX_RETRY / RETRY_DELAY: survive transient HTTP 5xx / 429.
#' @keywords internal
#' @noRd
.wri_gdal_options <- c(
  GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR",
  CPL_VSIL_CURL_ALLOWED_EXTENSIONS = ".tif",
  GDAL_HTTP_MULTIRANGE = "YES",
  GDAL_HTTP_MERGE_CONSECUTIVE_RANGES = "YES",
  VSI_CACHE = "TRUE",
  GDAL_HTTP_MAX_RETRY = "3",
  GDAL_HTTP_RETRY_DELAY = "1"
)

#' Evaluate code with firex's GDAL configuration, then restore the old one
#'
#' Options the user has already set (in R via terra::setGDALconfig() or as
#' environment variables, which GDAL also reads) are respected and left
#' untouched; only unset options receive the firex defaults, and exactly
#' those are unset again on exit, including when `code` errors. (Options
#' that came from the environment are never copied into GDAL's own config,
#' so a later Sys.setenv() still takes effect.)
#'
#' @param code Expression to evaluate (lazily).
#' @param options Named character vector of GDAL config options.
#' @return The value of `code`.
#' @keywords internal
#' @noRd
.wri_with_gdal_config <- function(code, options = .wri_gdal_options) {
  keys <- names(options)
  old <- terra::getGDALconfig(keys)
  old <- stats::setNames(as.character(old), keys)
  old[is.na(old)] <- ""
  to_set <- keys[!nzchar(old)]
  # terra::setGDALconfig(k, "") unsets the option (CPLSetConfigOption(k, NULL))
  on.exit(for (k in to_set) terra::setGDALconfig(k, ""), add = TRUE)
  for (k in to_set) terra::setGDALconfig(k, options[[k]])
  force(code)
}

#' Evaluate code with terra's progress bar on or off, then restore it
#' @param show Show terra's progress bar for long operations.
#' @keywords internal
#' @noRd
.wri_with_terra_progress <- function(code, show = FALSE) {
  if (isTRUE(show)) return(force(code))
  old <- terra::terraOptions(print = FALSE)$progress
  terra::terraOptions(progress = 0)
  on.exit(terra::terraOptions(progress = old), add = TRUE)
  force(code)
}

#' Open a hosted COG (lazily) at native resolution or one overview level
#'
#' The single place firex opens remote rasters, so tests can swap it for a
#' synthetic raster. Overviews are opened with the GDAL open option
#' OVERVIEW_LEVEL=k (0-based), which terra::rast() passes through `opts`
#' (verified with terra 1.9.60 / GDAL 3.10): the overview is presented as a
#' dataset covering the full grid extent, with cells slightly larger than
#' 90 m x factor because the grid size is not a multiple of the factor.
#'
#' @param url https URL of the COG.
#' @param level 0-based overview level, or NA for native.
#' @keywords internal
#' @noRd
.wri_open <- function(url, level = NA_integer_) {
  vsi <- paste0("/vsicurl/", url)
  if (is.na(level)) return(terra::rast(vsi))
  terra::rast(vsi, opts = paste0("OVERVIEW_LEVEL=", as.integer(level)))
}

#' GDAL virtual file system path for WRI layers
#'
#' Returns `"/vsicurl/<url>"` for each layer: the path GDAL-based software
#' (QGIS, `gdalinfo`, `gdal_translate`, Python `rasterio`, `terra::rast()`)
#' uses to stream a cloud-optimized GeoTIFF straight from KNB without
#' downloading it.
#'
#' Overviews: every layer carries internal overviews at factors 2-128
#' (180 m - 11.5 km). In GDAL tools open one with the open option
#' `OVERVIEW_LEVEL=k` (0-based); in R,
#' `terra::rast(wri_vsi_path(id), opts = "OVERVIEW_LEVEL=4")`. The overviews
#' were built with NaN-propagating averaging, so they lose cells near missing
#' data (badly for most layers); [get_layer()] averages native cells instead
#' unless the area is very large.
#'
#' @param id Character vector of layer ids, or a [wri_layers()] data frame.
#' @return Character vector of `/vsicurl/` paths, one per id.
#' @examples
#' wri_vsi_path("WRI_score")
#' wri_vsi_path(c("water_status", "species_domain_score"))
#' \donttest{
#' if (interactive()) {
#'   # Stream the layer lazily with terra (only metadata is read here)
#'   r <- terra::rast(wri_vsi_path("WRI_score"))
#'   r
#' }
#' }
#' @family retrieve
#' @export
wri_vsi_path <- function(id) {
  ids <- .wri_resolve_ids(id)
  catalog <- .wri_catalog()
  url <- catalog$url[match(ids, catalog$id)]
  if (anyNA(url)) {
    stop("No hosted file is listed for: ", paste(ids[is.na(url)], collapse = ", "),
         ".", call. = FALSE)
  }
  paste0("/vsicurl/", url)
}

# -----------------------------------------------------------------------------
# Overview health
# -----------------------------------------------------------------------------

#' Minimum share of native valid cells an overview must keep to be used
#' @keywords internal
#' @noRd
.wri_overview_min_rel <- 0.9

#' Overview health table (bundled, cached per session)
#'
#' Reads inst/extdata/overview_health.csv written by
#' data-raw/layer_facts.py: id, factor, (level), res_m, valid_frac,
#' rel_to_wri, rel_to_native. `level` (0-based OVERVIEW_LEVEL) is derived from
#' `factor` when the file does not carry it.
#'
#' @param refresh Re-read the file.
#' @return data.frame with at least id, level, factor, rel_to_native.
#' @keywords internal
#' @noRd
.wri_overview_health <- function(refresh = FALSE) {
  if (!isTRUE(refresh) && !is.null(.wri_env$overview_health)) {
    return(.wri_env$overview_health)
  }
  path <- tryCatch(.wri_extdata("overview_health.csv"), error = function(e) NA_character_)
  if (is.na(path) || !file.exists(path)) {
    stop(
      "firex's overview health table (extdata/overview_health.csv) is missing, ",
      "so firex cannot tell which coarse overviews are safe to use.\n",
      "Reinstall firex, or read at native resolution with `res = NULL`.",
      call. = FALSE
    )
  }
  h <- utils::read.csv(path, stringsAsFactors = FALSE)
  need <- c("id", "factor", "rel_to_native")
  if (!all(need %in% names(h))) {
    stop(
      "firex's overview health table is malformed (needs columns ",
      paste(need, collapse = ", "), "). Reinstall firex, or use `res = NULL`.",
      call. = FALSE
    )
  }
  h$factor <- as.integer(round(as.numeric(h$factor)))
  if (!"level" %in% names(h)) h$level <- NA_integer_
  h$level <- as.integer(h$level)
  miss <- is.na(h$level) & !is.na(h$factor) & h$factor >= 2L
  h$level[miss] <- as.integer(round(log2(h$factor[miss]))) - 1L
  h$rel_to_native <- as.numeric(h$rel_to_native)
  h <- h[!is.na(h$id) & !is.na(h$level), , drop = FALSE]
  rownames(h) <- NULL
  .wri_env$overview_health <- h
  h
}

#' Status of every overview level of one layer
#'
#' * "usable": measured rel_to_native >= 0.9, or not measured but some
#'   coarser level of the layer is usable (NaN erosion only grows with
#'   coarsening, so a finer level is at least as complete). NOTE: "usable"
#'   only means "about as complete as WRI_score's own (also eroded)
#'   overviews" - see the WRI_score-baseline note at the top of this file.
#' * "eroded": measured and below the threshold.
#' * "unknown": not measured and no coarser level is usable.
#'
#' @param id One layer id.
#' @param health Health table from .wri_overview_health().
#' @return data.frame: level (0-based), factor, res_m, status, rel_to_native
#'   (NA when not measured), ordered fine -> coarse.
#' @keywords internal
#' @noRd
.wri_overview_status <- function(id, health = .wri_overview_health()) {
  factors <- .wri_grid$overview_factors
  out <- data.frame(
    level = seq_along(factors) - 1L,
    factor = factors,
    res_m = factors * .wri_grid$res,
    status = "unknown",
    rel_to_native = NA_real_,
    stringsAsFactors = FALSE
  )
  h <- health[health$id == id, , drop = FALSE]
  pos <- match(out$level, h$level)
  out$rel_to_native <- h$rel_to_native[pos]
  measured <- !is.na(out$rel_to_native)
  out$status[measured] <- ifelse(
    out$rel_to_native[measured] >= .wri_overview_min_rel, "usable", "eroded"
  )
  # Unmeasured levels inherit "usable" from any usable coarser level.
  for (i in rev(seq_len(nrow(out)))) {
    if (!measured[i] && any(out$status[out$level > out$level[i]] == "usable")) {
      out$status[i] <- "usable"
    }
  }
  out
}

#' Choose the overview level to read for a target aggregation factor
#'
#' Returns the coarsest overview whose factor is <= `factor_needed` (so it is
#' only ever averaged further, never up-sampled) and which is usable. When no
#' overview qualifies, returns native (level NA, factor 1). Only consulted
#' for reads past getOption("firex.max_read_cells") (.wri_plan_read()).
#'
#' @param id One layer id.
#' @param factor_needed Target cell size divided by 90 m (may be fractional).
#' @param allow_unusable If TRUE, ignore health and return the coarsest level
#'   <= factor_needed whatever its status (`usable` then reports the status).
#' @param health Health table.
#' @return list(level = 0-based level or NA_integer_ for native,
#'   factor = integer, usable = logical, status = character,
#'   rel_to_native = numeric or NA).
#' @keywords internal
#' @noRd
.wri_pick_overview <- function(id, factor_needed, allow_unusable = FALSE,
                               health = .wri_overview_health()) {
  native <- list(level = NA_integer_, factor = 1L, usable = TRUE,
                 status = "native", rel_to_native = 1)
  if (length(factor_needed) != 1L || is.na(factor_needed) || factor_needed < 2) {
    return(native)
  }
  st <- .wri_overview_status(id, health)
  st <- st[st$factor <= factor_needed * (1 + 1e-9), , drop = FALSE]
  if (!isTRUE(allow_unusable)) st <- st[st$status == "usable", , drop = FALSE]
  if (!nrow(st)) return(native)
  best <- st[which.max(st$factor), ]
  list(
    level = best$level,
    factor = best$factor,
    usable = best$status == "usable",
    status = best$status,
    rel_to_native = best$rel_to_native
  )
}

#' Overview to fall back on when a native read is over budget
#'
#' Picks the finest overview (most complete) whose read stays within
#' `max_read_cells`; if none does, the coarsest level <= factor_needed.
#'
#' @param native_cells Number of native cells in the read window.
#' @return Same structure as .wri_pick_overview(), or NULL when no overview
#'   is coarse enough to help (factor_needed < 2).
#' @keywords internal
#' @noRd
.wri_fallback_overview <- function(id, factor_needed, native_cells, max_read_cells,
                                   health = .wri_overview_health()) {
  st <- .wri_overview_status(id, health)
  st <- st[st$factor <= factor_needed * (1 + 1e-9), , drop = FALSE]
  if (!nrow(st)) return(NULL)
  fits <- native_cells / st$factor^2 <= max_read_cells
  best <- if (any(fits)) st[which(fits)[1], ] else st[nrow(st), ]
  list(
    level = best$level,
    factor = best$factor,
    usable = best$status == "usable",
    status = best$status,
    rel_to_native = best$rel_to_native,
    # nearest measured level at or coarser than the pick (for the warning)
    nearest_measured = .wri_nearest_measured(id, best$level, health)
  )
}

#' Finest measured overview at or coarser than `level` (res_m, rel_to_native)
#' @keywords internal
#' @noRd
.wri_nearest_measured <- function(id, level, health = .wri_overview_health()) {
  st <- .wri_overview_status(id, health)
  m <- st[st$level >= level & !is.na(st$rel_to_native), , drop = FALSE]
  if (!nrow(m)) return(NULL)
  m[1, c("res_m", "rel_to_native")]
}

#' Warning text for an eroded-overview fallback
#' @keywords internal
#' @noRd
.wri_fallback_warning <- function(id, pick, native_cells, max_read_cells) {
  fmt <- function(x) format(round(x), big.mark = ",", scientific = FALSE, trim = TRUE)
  res_m <- pick$factor * .wri_grid$res
  coverage <- if (!is.na(pick$rel_to_native)) {
    paste0("this level keeps about ", round(100 * pick$rel_to_native),
           "% of the layer's valid cells")
  } else if (!is.null(pick$nearest_measured)) {
    paste0("coverage at this level was not measured (at ",
           fmt(pick$nearest_measured$res_m), " m it keeps only ",
           round(100 * pick$nearest_measured$rel_to_native), "% of valid cells)")
  } else {
    "coverage at this level was not measured"
  }
  paste0(
    "'", id, "': a native (90 m) read of this area needs ",
    fmt(native_cells / 1e6), " million cells, more than ",
    "getOption(\"firex.max_read_cells\") = ", fmt(max_read_cells / 1e6),
    " million, so the ", fmt(res_m), " m overview was read instead. ",
    "This layer's overviews lose cells to NaN erosion: ", coverage,
    ", so expect gaps. For complete coverage use a smaller area or raise ",
    "options(firex.max_read_cells = ...)."
  )
}
