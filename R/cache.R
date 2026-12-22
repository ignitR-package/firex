# =============================================================================
# Opt-in on-disk cache of retrieved rasters (module C)
#
# Nothing is written unless the user opts in with `cache = TRUE` or
# options(firex.cache = TRUE). Files live in tools::R_user_dir("firex",
# "cache") (or getOption("firex.cache_dir")), one GeoTIFF per request plus a
# small DCF sidecar describing it. The key is the md5 of everything that
# determines the pixels: layer id + URL, AOI geometry (WKT in EPSG:5070),
# output resolution, masking and the overview level read.
# =============================================================================

#' Version of the cache layout; bump to invalidate old entries
#' @keywords internal
#' @noRd
.wri_cache_version <- "1"

#' Where firex caches retrieved rasters
#'
#' The cache is **opt-in**: firex only writes here when you call
#' [get_layer()] / [wri_get()] with `cache = TRUE`, or set
#' `options(firex.cache = TRUE)`. Cached requests are re-used instantly in
#' later sessions. The location is `tools::R_user_dir("firex", "cache")`
#' unless you set `options(firex.cache_dir = "<folder>")`.
#'
#' @return The cache directory path (character). It may not exist yet.
#' @examples
#' wri_cache_dir()
#' @family cache
#' @export
wri_cache_dir <- function() {
  d <- getOption("firex.cache_dir", NULL)
  if (is.null(d) || !is.character(d) || length(d) != 1L || is.na(d) || !nzchar(d)) {
    d <- tools::R_user_dir("firex", which = "cache")
  }
  normalizePath(d, winslash = "/", mustWork = FALSE)
}

#' List cached rasters
#'
#' Only files firex wrote to [wri_cache_dir()] are listed (and removed by
#' [wri_cache_clear()]): other files in that folder are left alone.
#'
#' @return A data frame with one row per cached raster: `id`, `res_m`
#'   (cell size in metres), `masked`, `aoi` (`"whole layer"` or
#'   `"custom area"`), `size_mb`, `created` and `file`. Zero rows when the
#'   cache is empty.
#' @examples
#' wri_cache_list()
#' @family cache
#' @export
wri_cache_list <- function() {
  empty <- data.frame(
    id = character(), res_m = numeric(), masked = logical(),
    aoi = character(), size_mb = numeric(),
    created = as.POSIXct(character()), file = character(),
    stringsAsFactors = FALSE
  )
  dir <- wri_cache_dir()
  if (!dir.exists(dir)) return(empty)
  # Only files firex wrote: <id>__<md5>.tif with a DCF sidecar recording that
  # key. Other rasters in the folder (e.g. when firex.cache_dir points at a
  # data folder) are never listed, so wri_cache_clear() never deletes them.
  files <- list.files(dir, pattern = "__[0-9a-f]{32}\\.tif$", full.names = TRUE)
  files <- files[vapply(files, .wri_is_cache_file, logical(1))]
  if (!length(files)) return(empty)

  rows <- lapply(files, function(f) {
    meta <- .wri_cache_meta(f)
    data.frame(
      id = meta$id %||% sub("__[0-9a-f]+\\.tif$", "", basename(f)),
      res_m = suppressWarnings(as.numeric(meta$res_m %||% NA)),
      masked = as.logical(meta$masked %||% NA),
      aoi = if (identical(meta$aoi, "none")) "whole layer" else "custom area",
      size_mb = round(file.size(f) / 1e6, 2),
      created = file.mtime(f),
      file = normalizePath(f, winslash = "/"),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, rows)
  out <- out[order(out$created, decreasing = TRUE), , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Delete cached rasters
#'
#' @param ask Ask for confirmation first (default: only in interactive
#'   sessions).
#' @param ids Optional layer ids; only their cached files are removed.
#'   `NULL` (default) clears everything.
#' @return The deleted file paths, invisibly.
#' @examples
#' # Clears nothing unless something was cached with cache = TRUE
#' wri_cache_clear(ask = FALSE, ids = "no_such_layer")
#' @family cache
#' @export
wri_cache_clear <- function(ask = interactive(), ids = NULL) {
  listing <- wri_cache_list()
  if (!is.null(ids)) {
    if (is.data.frame(ids)) ids <- ids$id
    listing <- listing[tolower(listing$id) %in% tolower(as.character(ids)), , drop = FALSE]
  }
  if (!nrow(listing)) {
    message("Nothing to delete: the firex cache (", wri_cache_dir(), ") has no ",
            if (is.null(ids)) "files." else "files for those layers.")
    return(invisible(character()))
  }
  if (isTRUE(ask)) {
    ok <- utils::askYesNo(sprintf(
      "Delete %d cached raster%s (%s) from %s?",
      nrow(listing), if (nrow(listing) == 1L) "" else "s",
      .wri_fmt_mb(sum(listing$size_mb)), wri_cache_dir()
    ))
    if (!isTRUE(ok)) {
      message("Cache left unchanged.")
      return(invisible(character()))
    }
  }
  files <- listing$file
  unlink(c(files, sub("\\.tif$", ".dcf", files)))
  message("Deleted ", length(files), " cached raster",
          if (length(files) == 1L) "" else "s", ".")
  invisible(files)
}

# -----------------------------------------------------------------------------
# Internals
# -----------------------------------------------------------------------------

#' md5 cache key of named fields (order-sensitive, stable across sessions)
#' @param fields Named list of scalars.
#' @keywords internal
#' @noRd
.wri_cache_key <- function(fields) {
  vals <- vapply(fields, function(v) {
    if (is.null(v) || (length(v) == 1L && is.na(v))) return("NA")
    if (is.numeric(v)) return(format(v, digits = 15, scientific = FALSE))
    paste(as.character(v), collapse = ",")
  }, character(1))
  txt <- paste0(names(fields), "=", vals)
  tmp <- tempfile("firex-key-")
  on.exit(unlink(tmp), add = TRUE)
  writeLines(c(paste0("cache_version=", .wri_cache_version), txt), tmp, useBytes = TRUE)
  unname(tools::md5sum(tmp))
}

#' Cache file path for a layer id and key
#' @keywords internal
#' @noRd
.wri_cache_path <- function(id, key) {
  file.path(wri_cache_dir(), paste0(id, "__", key, ".tif"))
}

#' Read the DCF sidecar of a cached file (empty list if missing)
#' @keywords internal
#' @noRd
.wri_cache_meta <- function(tif) {
  dcf <- sub("\\.tif$", ".dcf", tif)
  if (!file.exists(dcf)) return(list())
  m <- tryCatch(read.dcf(dcf), error = function(e) NULL)
  if (is.null(m) || !nrow(m)) return(list())
  as.list(m[1, ])
}

#' Is `tif` a firex cache entry (name <id>__<md5>.tif + sidecar with that key)?
#' @keywords internal
#' @noRd
.wri_is_cache_file <- function(tif) {
  key <- sub("^.*__([0-9a-f]{32})\\.tif$", "\\1", basename(tif))
  identical(.wri_cache_meta(tif)$key, key)
}

#' Return the cached raster for (id, key) or NULL
#' @keywords internal
#' @noRd
.wri_cache_get <- function(id, key, quiet = TRUE) {
  path <- .wri_cache_path(id, key)
  if (!file.exists(path)) return(NULL)
  r <- tryCatch(terra::rast(path), error = function(e) NULL)
  if (is.null(r)) {
    unlink(c(path, sub("\\.tif$", ".dcf", path)))  # corrupt: drop it
    return(NULL)
  }
  names(r) <- id
  .wri_msg("Using cached copy of '", id, "' (", path, ").", quiet = quiet)
  r
}

#' Write a raster to the cache; returns the file-backed raster
#'
#' Written to a temporary name first and renamed, so an interrupted write
#' never leaves a truncated file under the real key. Failures only warn: the
#' in-memory result is returned unchanged.
#' @param meta Named list written to the DCF sidecar.
#' @keywords internal
#' @noRd
.wri_cache_put <- function(r, id, key, meta = list(), quiet = TRUE) {
  path <- .wri_cache_path(id, key)
  ok <- tryCatch({
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    tmp <- tempfile(paste0(id, "-"), tmpdir = dirname(path), fileext = ".tif")
    terra::writeRaster(
      r, tmp, overwrite = TRUE, datatype = "FLT4S",
      gdal = c("COMPRESS=DEFLATE", "PREDICTOR=3", "TILED=YES")
    )
    if (!file.rename(tmp, path)) {
      unlink(tmp)
      stop("could not move the file into place", call. = FALSE)
    }
    meta <- c(list(id = id, key = key, created = format(Sys.time(), "%Y-%m-%d %H:%M:%S")), meta)
    meta <- lapply(meta, function(v) if (is.null(v) || length(v) != 1L) "" else as.character(v))
    write.dcf(as.data.frame(meta, stringsAsFactors = FALSE),
              sub("\\.tif$", ".dcf", path))
    TRUE
  }, error = function(e) {
    warning("Could not write '", id, "' to the firex cache (", wri_cache_dir(),
            "): ", conditionMessage(e), call. = FALSE)
    FALSE
  })
  if (!ok) return(r)
  .wri_msg("Cached '", id, "' in ", path, ".", quiet = quiet)
  out <- terra::rast(path)
  names(out) <- id
  out
}
