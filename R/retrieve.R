# =============================================================================
# Multi-layer retrieval and downloads (module C)
# =============================================================================

#' Fetch several WRI layers as one aligned raster stack
#'
#' The workhorse for analysis: give it layer ids (or the result of
#' [wri_layers()] / [wri_search()]) and an area of interest and get back one
#' multi-layer `SpatRaster` whose layers share exactly the same grid, named
#' by layer id. The AOI is resolved once and only the parts of each file that
#' cover it are downloaded.
#'
#' @param ids Character vector of layer ids (case-insensitive), or a data
#'   frame with an `id` column such as `wri_layers(domain = "water")`.
#'   Duplicates are dropped.
#' @inheritParams get_layer
#' @param quiet Logical. If `FALSE` (default) print one progress line per
#'   layer.
#'
#' @return A [terra::SpatRaster] with one layer per id (names = ids), in
#'   EPSG:5070. See [get_layer()] for resolution, masking and caching rules.
#'
#' @examples
#' \donttest{
#' if (interactive()) {
#'   # The three water dimensions for a county, at native resolution
#'   w <- wri_get(c("water_status", "water_resistance", "water_recovery"),
#'                aoi = "Butte County, CA")
#'
#'   # Every domain score for a county at 1 km. (Whole-West reads of most
#'   # domain scores take tens of seconds each and come back with large
#'   # gaps; see the Resolution section of ?get_layer.)
#'   scores <- wri_get(wri_layers(level = "domain"), aoi = "Butte County, CA",
#'                     res = 1000)
#'   terra::plot(scores)
#' }
#' }
#' @family retrieve
#' @export
wri_get <- function(ids, aoi = NULL, aoi_crs = NULL, mask = TRUE, res = NULL,
                    cache = getOption("firex.cache", FALSE), quiet = FALSE) {
  if (missing(ids)) {
    stop("Give the layer ids to fetch, e.g. wri_get(\"WRI_score\", aoi = \"Oregon\"). ",
         "See wri_layers().", call. = FALSE)
  }
  ids <- unique(.wri_resolve_ids(ids, arg = "ids"))
  .wri_check_lgl(mask, "mask")
  .wri_check_lgl(cache, "cache")
  .wri_check_lgl(quiet, "quiet")
  res <- .wri_check_res(res)

  aoi_prep <- .wri_prepare_aoi(aoi, aoi_crs)
  if (!is.null(aoi_prep)) {
    .wri_handle_overlap(aoi_prep$overlap, hint = .wri_coverage_hint)
    if (cache) aoi_prep$wkt <- .wri_aoi_wkt(aoi_prep)  # once, not per layer
  }

  catalog <- .wri_catalog()
  urls <- catalog$url[match(ids, catalog$id)]
  if (anyNA(urls)) {
    stop("No hosted file is listed for: ", paste(ids[is.na(urls)], collapse = ", "),
         ".", call. = FALSE)
  }

  n <- length(ids)
  plan1 <- .wri_plan_read(ids[1], aoi_prep, res)
  .wri_msg(
    "Fetching ", n, " WRI layer", if (n > 1L) "s", " at ",
    if (plan1$kind %in% c("lazy", "native")) "native 90 m" else
      paste0(format(round(plan1$tres), big.mark = ",", trim = TRUE), " m"),
    if (is.null(aoi_prep)) " (whole layer)" else "", ".",
    quiet = quiet
  )

  width <- nchar(as.character(n))
  out <- vector("list", n)
  for (i in seq_len(n)) {
    t0 <- proc.time()[["elapsed"]]
    out[[i]] <- .wri_fetch_layer(ids[i], urls[i], aoi_prep, mask = mask, res = res,
                                 cache = cache, quiet = TRUE)
    .wri_msg(
      sprintf("  [%*d/%d] %s (%.1f s)", width, i, n, ids[i],
              proc.time()[["elapsed"]] - t0),
      quiet = quiet
    )
  }

  # Every layer is planned on the same grid; guard anyway so c() never fails.
  for (i in seq_len(n)[-1L]) out[[i]] <- .wri_fit_to(out[[i]], out[[1]])
  r <- if (n == 1L) out[[1]] else do.call(c, unname(out))
  names(r) <- ids
  r
}

#' Fetch all layers of a domain
#'
#' A shortcut for [wri_get()] over one domain (or sense-of-place sub-domain).
#'
#' @param domain Domain name or id, e.g. `"water"`, `"Air quality"`,
#'   `"iconic_species"`; several are allowed. See [wri_domains()].
#' @param aoi Area of interest; see [get_layer()].
#' @param ... Passed to [wri_get()]: `aoi_crs`, `mask`, `res`, `cache`,
#'   `quiet`.
#' @param level Which layers: `"dimension"` (default: the domain score plus
#'   the status / resistance / recovery / resilience aggregates),
#'   `"indicator"` (the underlying indicators) or `"all"`.
#'
#' @return A multi-layer [terra::SpatRaster] named by layer id.
#' @examples
#' \donttest{
#' if (interactive()) {
#'   water <- wri_get_domain("water", aoi = "Lake County, OR", res = "auto")
#'   names(water)
#' }
#' }
#' @family retrieve
#' @export
wri_get_domain <- function(domain, aoi = NULL, ...,
                           level = c("dimension", "indicator", "all")) {
  level <- match.arg(level)
  doms <- .wri_match_domain(domain)
  catalog <- .wri_catalog()
  catalog <- catalog[!catalog$experimental, , drop = FALSE]
  rows <- catalog[catalog$domain %in% doms | catalog$subdomain %in% doms, , drop = FALSE]
  rows <- switch(
    level,
    dimension = rows[rows$level %in% c("domain", "dimension"), , drop = FALSE],
    indicator = rows[rows$level %in% "indicator", , drop = FALSE],
    all = rows
  )
  if (!nrow(rows)) {
    stop("No ", level, " layers found for ", paste(doms, collapse = ", "),
         ". Try level = \"all\", or see wri_layers(domain = \"", doms[1], "\").",
         call. = FALSE)
  }
  wri_get(rows$id, aoi = aoi, ...)
}

#' Download complete WRI layers
#'
#' Saves whole cloud-optimized GeoTIFFs to a folder - for offline work, other
#' software, or repeated full-resolution analysis. Most analyses do not need
#' this: [get_layer()] and [wri_get()] stream only the cells you need. The
#' full index is about 32 GB; individual layers range from a few MB to
#' several GB.
#'
#' @param ids Layer ids, or a [wri_layers()] data frame.
#' @param dest_dir Folder to save the files in (created if needed). Required:
#'   firex never picks a download location for you.
#' @param overwrite Re-download files that already exist in `dest_dir`.
#' @param quiet Suppress progress messages and download progress bars.
#' @param timeout Seconds allowed per file (large layers take a while); the
#'   session's `options(timeout)` is restored afterwards.
#'
#' @return The local file paths, invisibly, named by layer id (`NA` for
#'   files that failed to download, with a warning).
#' @examples
#' \donttest{
#' if (interactive()) {
#'   paths <- wri_download("WRI_score", dest_dir = tempdir())
#'   terra::rast(paths)
#' }
#' }
#' @family retrieve
#' @export
wri_download <- function(ids, dest_dir, overwrite = FALSE, quiet = FALSE,
                         timeout = 3600) {
  if (missing(ids)) {
    stop("Give the layer ids to download, e.g. wri_download(\"WRI_score\", ",
         "dest_dir = \"wri_data\").", call. = FALSE)
  }
  if (missing(dest_dir) || !is.character(dest_dir) || length(dest_dir) != 1L ||
      is.na(dest_dir) || !nzchar(dest_dir)) {
    stop("`dest_dir` is required: the folder to save the files in, e.g. ",
         "wri_download(\"WRI_score\", dest_dir = \"wri_data\").", call. = FALSE)
  }
  .wri_check_lgl(overwrite, "overwrite")
  .wri_check_lgl(quiet, "quiet")
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) || timeout <= 0) {
    stop("`timeout` must be a positive number of seconds.", call. = FALSE)
  }

  ids <- unique(.wri_resolve_ids(ids, arg = "ids"))
  catalog <- .wri_catalog()
  rows <- catalog[match(ids, catalog$id), , drop = FALSE]
  if (anyNA(rows$url)) {
    stop("No hosted file is listed for: ", paste(ids[is.na(rows$url)], collapse = ", "),
         ".", call. = FALSE)
  }

  if (!dir.exists(dest_dir) && !dir.create(dest_dir, recursive = TRUE, showWarnings = FALSE)) {
    stop("Could not create `dest_dir` '", dest_dir, "'. Check the path and ",
         "your write permissions.", call. = FALSE)
  }
  dest_dir <- normalizePath(dest_dir, winslash = "/", mustWork = TRUE)

  files <- file.path(dest_dir, basename(sub("[?#].*$", "", rows$url)))
  have <- file.exists(files) & !overwrite
  todo <- which(!have)

  .wri_msg(
    "Downloading ", length(todo), " of ", length(ids), " layer",
    if (length(ids) > 1L) "s", " (", .wri_fmt_mb(sum(rows$size_mb[todo], na.rm = TRUE)),
    ") to ", dest_dir,
    if (any(have)) paste0("; ", sum(have), " already there (overwrite = TRUE to refresh)"),
    ".",
    quiet = quiet
  )

  old <- options(timeout = max(timeout, getOption("timeout", 60)))
  on.exit(options(old), add = TRUE)

  failed <- character()
  for (k in seq_along(todo)) {
    i <- todo[k]
    .wri_msg(sprintf("  [%d/%d] %s (%s)", k, length(todo), ids[i],
                     .wri_fmt_mb(rows$size_mb[i])), quiet = quiet)
    part <- paste0(files[i], ".part")
    ok <- tryCatch({
      status <- .wri_download_file(rows$url[i], part, quiet = quiet)
      identical(as.integer(status), 0L) && file.exists(part) && file.size(part) > 0
    }, error = function(e) {
      .wri_msg("    failed: ", conditionMessage(e), quiet = quiet)
      FALSE
    }, warning = function(w) {
      .wri_msg("    failed: ", conditionMessage(w), quiet = quiet)
      FALSE
    })
    if (ok) {
      if (file.exists(files[i])) unlink(files[i])
      ok <- file.rename(part, files[i])
    }
    if (!ok) {
      unlink(part)
      failed <- c(failed, ids[i])
    }
  }

  paths <- stats::setNames(files, ids)
  if (length(failed)) {
    paths[failed] <- NA_character_
    warning(
      "Could not download ", length(failed), " layer", if (length(failed) > 1L) "s",
      ": ", paste(failed, collapse = ", "), ". Check your connection and try again ",
      "(wri_check_availability() tests the server).",
      call. = FALSE
    )
  }
  invisible(paths)
}

#' Download one file in binary mode (thin wrapper so tests can mock it)
#' @return The utils::download.file() status (0 = success).
#' @keywords internal
#' @noRd
.wri_download_file <- function(url, dest, quiet = FALSE) {
  utils::download.file(url, dest, mode = "wb", quiet = quiet)
}
