#' Get a WRI raster layer
#'
#' Streams one hosted WRI layer (a cloud-optimized GeoTIFF on KNB) and
#' returns it cropped - and by default masked - to an area of interest, at
#' native 90 m resolution or any coarser resolution. Only the parts of the
#' file covering the area are downloaded.
#'
#' @section Resolution:
#' * `res = NULL` (default): native 90 m cells.
#' * `res = <metres>` (>= 90): cells of that size, aligned to the WRI grid,
#'   each the mean of the valid 90 m cells it covers (very large areas are
#'   the exception; see below).
#' * `res = "auto"`: the finest power-of-two multiple of 90 m (90, 180, ...
#'   11,520 m) that keeps the result within `getOption("firex.max_cells",
#'   4e6)` cells.
#'
#' Coarse cells are computed in one of two ways:
#' * **Exact** (averaging the valid 90 m cells, ignoring missing ones) when
#'   the read needs at most `getOption("firex.exact_read_cells", 2e7)`
#'   native cells: counties, metro areas and other areas up to roughly
#'   400 x 400 km. This takes a few seconds per layer.
#' * **Fast** for larger reads, using the files' internal overviews where
#'   they are usable: state-sized and whole-West maps take seconds. The
#'   hosted overviews were built with NaN-propagating averaging, so they
#'   lose cells wherever data are missing nearby (coasts, lakes, the edges
#'   of the study area). For `WRI_score` and the layers that share its
#'   coverage (species, water, iconic species) the loss is mostly limited
#'   to those edges.
#'
#' For the other 58 of the 82 layers (including six of the nine domain
#' scores) the overviews are mostly empty, so firex averages native cells
#' up to `getOption("firex.max_read_cells", 2.5e8)` (about 30 s for a
#' state). Past that budget it reads the finest overview that fits, which
#' leaves large gaps, and **warns** how much coverage is lost.
#'
#' Set `options(firex.exact_read_cells = Inf)` to always average native
#' cells within `firex.max_read_cells` (exact, slower), or lower it for
#' speed. Raise `options(firex.max_read_cells = ...)` for complete coverage
#' of very large areas.
#'
#' Coarse values are clamped to the layer's valid range (0-1, or 0-100 for
#' scores).
#'
#' @section Caching:
#' With `cache = TRUE` (or `options(firex.cache = TRUE)`) results are saved
#' as GeoTIFFs in [wri_cache_dir()] and re-used by identical later requests.
#' Whole layers at native resolution are never cached (use [wri_download()]).
#'
#' @param id Character. Layer id to retrieve. See [wri_layers()] or
#'   [wri_search()] for available ids (case-insensitive).
#' @param aoi Optional area of interest used to crop the layer. Accepted inputs:
#'   \itemize{
#'   \item `NULL`, to return the full layer.
#'   \item Place names, e.g. `"Butte County, CA"` or `c("Oregon",
#'   "Washington")`, resolved with [wri_place()].
#'   \item Numeric vector `c(xmin, ymin, xmax, ymax)`.
#'   \item Character file path readable by `terra::vect()` or `terra::rast()`,
#'   such as a shapefile, GeoJSON, GeoPackage, or raster file.
#'   \item `terra` objects: `SpatVector`, `SpatRaster`, `SpatExtent`,
#'   `SpatVectorProxy`, `SpatVectorCollection`, `SpatRasterCollection`, or
#'   `SpatRasterDataset`.
#'   \item `sf` or `sfc` objects.
#'   \item `sp` spatial objects (needs the sp package).
#'   \item `raster` package objects: `RasterLayer`, `RasterStack`,
#'   `RasterBrick`, or `Extent` (needs the raster package). An `Extent` has
#'   no CRS.
#'   \item An `sf` `bbox` (from `sf::st_bbox()`; it keeps its CRS and only
#'   crops), or a matrix accepted by `terra::ext()`.
#'   }
#'   CRS-less AOIs, such as numeric bounding boxes and extents, require
#'   `aoi_crs`.
#' @param aoi_crs Optional character or integer CRS specification for `aoi`,
#'   such as `"EPSG:4326"` or `4326`.
#' @param mask Logical. If `TRUE` (default) cells outside a polygon AOI are
#'   set to `NA`; bounding boxes, rasters and points only crop.
#' @param res `NULL` (native 90 m), a cell size in metres (>= 90), or
#'   `"auto"`. See the Resolution section.
#' @param cache Logical. Save and re-use results on disk; see Caching.
#' @param quiet Logical. If `FALSE`, report what is read and from where.
#'
#' @return A single-layer [terra::SpatRaster] in EPSG:5070 named `id`, cropped
#'   to `aoi` (or the full layer when `aoi = NULL`). The full native layer is
#'   returned lazily: nothing is downloaded until values are used.
#'
#' @examples
#' \donttest{
#' if (interactive()) {
#'   # Native 90 m cells for a county, masked to its boundary
#'   butte <- get_layer("WRI_score", aoi = "Butte County, CA")
#'
#'   # A bounding box in lon/lat
#'   bay <- get_layer("water_domain_score", aoi = c(-122.6, 37.2, -121.7, 38.2),
#'                    aoi_crs = 4326)
#'
#'   # The whole West in a few seconds (WRI_score's overviews are nearly
#'   # complete; most other layers are slow and patchy at this scale)
#'   west <- get_layer("WRI_score", res = "auto")
#'   terra::plot(west)
#' }
#' }
#' @family retrieve
#' @export
get_layer <- function(id, aoi = NULL, aoi_crs = NULL, mask = TRUE, res = NULL,
                      cache = getOption("firex.cache", FALSE), quiet = TRUE) {

  if (missing(id) || !is.character(id) || length(id) != 1L || is.na(id) ||
      !nzchar(id)) {
    stop("`id` must be a single non-empty character string.", call. = FALSE)
  }
  .wri_check_lgl(mask, "mask")
  .wri_check_lgl(cache, "cache")
  .wri_check_lgl(quiet, "quiet")
  res <- .wri_check_res(res)

  aoi_prep <- .wri_prepare_aoi(aoi, aoi_crs)

  src <- .wri_layer_source(id)

  if (!is.null(aoi_prep)) {
    if (src$on_grid) {
      .wri_handle_overlap(aoi_prep$overlap, hint = .wri_coverage_hint)
    } else if (all(is.finite(aoi_prep$bbox_lonlat)) && all(is.finite(src$bbox))) {
      # Not a WRI grid layer: fall back to the STAC item bbox (lon/lat).
      .wri_handle_overlap(check_extent_overlap(aoi_prep$bbox_lonlat, src$bbox))
    }
  }

  if (!src$hosted) {
    stop("Layer '", src$id, "' is not hosted and cannot be streamed.", call. = FALSE)
  }

  if (!src$on_grid) {
    return(.wri_read_generic(src, aoi_prep, mask = mask, res = res))
  }

  .wri_fetch_layer(src$id, src$url, aoi_prep, mask = mask, res = res,
                   cache = cache, quiet = quiet)
}

# -----------------------------------------------------------------------------
# Argument checks
# -----------------------------------------------------------------------------

#' Sentence appended when an AOI misses the WRI grid
#' @keywords internal
#' @noRd
.wri_coverage_hint <- paste(
  "The WRI covers 12 western US states (including Alaska), British Columbia",
  "and Yukon; check the AOI coordinates and `aoi_crs`."
)

#' Validate a TRUE/FALSE argument
#' @keywords internal
#' @noRd
.wri_check_lgl <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop("`", arg, "` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(x)
}

#' Normalise `res`: NULL (native), "auto", or a number of metres >= 90
#' @return NULL, "auto" or a positive number.
#' @keywords internal
#' @noRd
.wri_check_res <- function(res) {
  if (is.null(res)) return(NULL)
  if (is.character(res) && length(res) == 1L && !is.na(res)) {
    r <- tolower(trimws(res))
    if (r == "auto") return("auto")
    if (r == "native") return(NULL)
  }
  if (is.numeric(res) && length(res) == 1L && is.finite(res)) {
    if (res < .wri_grid$res - 1e-6) {
      stop("`res` must be at least ", .wri_grid$res, " (metres): the WRI's ",
           "native cell size. Use res = NULL for native cells.", call. = FALSE)
    }
    return(as.numeric(res))
  }
  stop("`res` must be NULL (native 90 m cells), a cell size in metres such as ",
       "1000, or \"auto\".", call. = FALSE)
}

# -----------------------------------------------------------------------------
# Layer lookup
# -----------------------------------------------------------------------------

#' Where to read a layer from
#'
#' Catalog layers (all hosted WRI layers) live on the documented EPSG:5070
#' grid and use the cached catalog. Ids the catalog does not know are looked
#' up with the 0.1 path (layer_info(), STAC bbox), which also produces the 0.1
#' "Layer not found" error with suggestions.
#' @return list(id, url, on_grid, hosted, bbox)
#' @keywords internal
#' @noRd
.wri_layer_source <- function(id) {
  catalog <- tryCatch(.wri_catalog(), error = function(e) NULL)
  pos <- if (is.null(catalog)) NA_integer_ else match(tolower(id), tolower(catalog$id))
  if (!is.na(pos)) {
    url <- catalog$url[pos]
    if (is.na(url) || !nzchar(url)) {
      stop("No raster asset found for layer '", catalog$id[pos], "'.", call. = FALSE)
    }
    return(list(id = catalog$id[pos], url = url, on_grid = TRUE, hosted = TRUE,
                bbox = NULL))
  }

  layer <- layer_info(id)
  layer <- .wri_pick_raster_asset(layer)
  if (is.null(layer) || nrow(layer) == 0) {
    stop("No raster asset found for layer '", id, "'.", call. = FALSE)
  }
  list(
    id = id,
    url = layer$asset_href[1],
    on_grid = FALSE,
    hosted = tolower(as.character(layer$is_hosted[1])) == "true",
    bbox = tryCatch(
      suppressWarnings(as.numeric(unlist(layer[1, c("xmin", "ymin", "xmax", "ymax")]))),
      error = function(e) rep(NA_real_, 4)
    )
  )
}

#' 0.1-style read for a raster that is not on the WRI grid
#' @keywords internal
#' @noRd
.wri_read_generic <- function(src, aoi_prep, mask = TRUE, res = NULL) {
  if (!is.null(res)) {
    stop("`res` is only supported for WRI grid layers; use res = NULL for '",
         src$id, "'.", call. = FALSE)
  }
  .wri_with_gdal_config(tryCatch({
    r <- .wri_open(src$url)
    if (!is.null(aoi_prep)) {
      v <- terra::project(aoi_prep$geom, terra::crs(r))
      r <- terra::crop(r, v, snap = "out")
      if (isTRUE(mask) && aoi_prep$polygonal) r <- terra::mask(r, v)
    }
    names(r) <- src$id
    r
  }, error = function(e) .wri_retrieval_error(src$id, src$url, e)))
}

#' The 0.1 retrieval error
#' @keywords internal
#' @noRd
.wri_retrieval_error <- function(id, url, e) {
  stop(
    "Failed to retrieve layer '", id, "'.\n",
    "URL: ", url, "\n",
    "Error: ", conditionMessage(e),
    call. = FALSE
  )
}

# -----------------------------------------------------------------------------
# Read planning (no I/O): target grid + source level
# -----------------------------------------------------------------------------

#' Number of native cells in an extent
#' @keywords internal
#' @noRd
.wri_native_cells <- function(e) {
  w <- (e$xmax[[1]] - e$xmin[[1]]) / .wri_grid$res
  h <- (e$ymax[[1]] - e$ymin[[1]]) / .wri_grid$res
  ceiling(w - 1e-9) * ceiling(h - 1e-9)
}

#' Aggregation factor for res = "auto"
#'
#' Smallest power of two (1 ... 128) that keeps the output within max_cells.
#' @keywords internal
#' @noRd
.wri_auto_factor <- function(native_cells, max_cells = getOption("firex.max_cells", 4e6)) {
  max_cells <- suppressWarnings(as.numeric(max_cells))
  if (length(max_cells) != 1L || is.na(max_cells) || max_cells < 1) {
    stop("options(firex.max_cells) must be a positive number.", call. = FALSE)
  }
  if (native_cells <= max_cells) return(1L)
  k <- ceiling(log2(sqrt(native_cells / max_cells)) - 1e-9)
  as.integer(min(2^k, max(.wri_grid$overview_factors)))
}

#' Native-cell budget up to which coarse reads are always exact
#' @keywords internal
#' @noRd
.wri_exact_read_cells <- function() {
  v <- suppressWarnings(as.numeric(getOption("firex.exact_read_cells", 2e7)))
  if (length(v) != 1L || is.na(v) || v < 0) {
    stop("options(firex.exact_read_cells) must be a non-negative number.",
         call. = FALSE)
  }
  v
}

#' Native-cell budget above which coarse reads fall back to overviews
#' @keywords internal
#' @noRd
.wri_max_read_cells <- function() {
  v <- suppressWarnings(as.numeric(getOption("firex.max_read_cells", 2.5e8)))
  if (length(v) != 1L || is.na(v) || v <= 0) {
    stop("options(firex.max_read_cells) must be a positive number.", call. = FALSE)
  }
  v
}

#' Extent of the output grid: `window` snapped outward to `tres` cells
#' aligned on the WRI grid origin (top-left corner)
#' @keywords internal
#' @noRd
.wri_snap_extent <- function(window, tres) {
  ox <- .wri_grid$xmin
  oy <- .wri_grid$ymax
  eps <- 1e-6
  x0 <- ox + floor((window$xmin[[1]] - ox) / tres + eps) * tres
  x1 <- ox + ceiling((window$xmax[[1]] - ox) / tres - eps) * tres
  y1 <- oy - floor((oy - window$ymax[[1]]) / tres + eps) * tres
  y0 <- oy - ceiling((oy - window$ymin[[1]]) / tres - eps) * tres
  if (x1 <= x0) x1 <- x0 + tres
  if (y1 <= y0) y0 <- y1 - tres
  terra::ext(x0, x1, y0, y1)
}

#' Empty template raster on the WRI grid
#' @keywords internal
#' @noRd
.wri_template <- function(e, tres) {
  terra::rast(
    nrows = max(1L, as.integer(round((e$ymax[[1]] - e$ymin[[1]]) / tres))),
    ncols = max(1L, as.integer(round((e$xmax[[1]] - e$xmin[[1]]) / tres))),
    xmin = e$xmin[[1]], xmax = e$xmax[[1]],
    ymin = e$ymin[[1]], ymax = e$ymax[[1]],
    crs = .wri_grid$crs
  )
}

#' Plan a read: target resolution, output grid and source level
#'
#' @param id Layer id (for overview health).
#' @param aoi_prep Prepared AOI or NULL.
#' @param res Normalised res (NULL, "auto", number).
#' @return list(kind = "lazy" | "native" | "coarse", tres, window, template
#'   (extent; coarse only), factor, source (.wri_pick_overview() list),
#'   native_cells, read_cells, warning (character or NULL)).
#' @keywords internal
#' @noRd
.wri_plan_read <- function(id, aoi_prep, res) {
  window <- if (is.null(aoi_prep)) .wri_grid_extent() else aoi_prep$window
  native_cells <- .wri_native_cells(window)

  tres <- if (is.null(res)) {
    .wri_grid$res
  } else if (identical(res, "auto")) {
    .wri_grid$res * .wri_auto_factor(native_cells)
  } else {
    res
  }
  plan <- list(kind = "native", tres = .wri_grid$res, window = window,
               template = NULL, factor = 1, source = NULL,
               native_cells = native_cells, read_cells = native_cells,
               warning = NULL)

  if (abs(tres - .wri_grid$res) < 1e-6) {
    if (is.null(aoi_prep)) plan$kind <- "lazy"
    return(plan)
  }

  fct <- tres / .wri_grid$res
  template <- .wri_snap_extent(window, tres)
  read_ext <- terra::intersect(template, .wri_grid_extent())
  read_native <- .wri_native_cells(read_ext)
  max_read <- .wri_max_read_cells()
  warn <- NULL

  # Policy (see the Resolution section of ?get_layer):
  # 1. read_native <= firex.exact_read_cells: average native cells (exact).
  # 2. else a usable overview (WRI_score-like layers): read it (fast; loses
  #    cells at NaN edges because the hosted overviews propagate NaN).
  # 3. else (eroded layers) native within firex.max_read_cells, otherwise
  #    the finest overview that fits, with a coverage warning.
  native_src <- list(level = NA_integer_, factor = 1L, usable = TRUE,
                     status = "native", rel_to_native = 1)
  src <- native_src
  if (read_native > min(.wri_exact_read_cells(), max_read)) {
    ov <- .wri_pick_overview(id, fct)
    if (!is.na(ov$level)) {
      src <- ov
    } else if (read_native > max_read) {
      fb <- .wri_fallback_overview(id, fct, read_native, max_read)
      if (!is.null(fb)) {
        warn <- .wri_fallback_warning(id, fb, read_native, max_read)
        src <- fb
      } else {
        src <- ov
      }
    }
  }

  plan$kind <- "coarse"
  plan$tres <- tres
  plan$template <- template
  plan$factor <- fct
  plan$source <- src
  plan$read_cells <- read_native / src$factor^2
  plan$warning <- warn
  plan
}

#' Human description of a plan (progress messages)
#' @keywords internal
#' @noRd
.wri_plan_text <- function(plan) {
  m <- function(x) paste0(format(round(x), big.mark = ",", trim = TRUE), " m")
  if (plan$kind %in% c("lazy", "native")) return(paste0("native ", m(plan$tres)))
  if (is.na(plan$source$level)) {
    return(paste0(m(plan$tres), " (averaged from native ", m(.wri_grid$res), " cells)"))
  }
  paste0(m(plan$tres), " (from the ", m(plan$source$factor * .wri_grid$res),
         " overview)")
}

# -----------------------------------------------------------------------------
# Reading
# -----------------------------------------------------------------------------

#' Is x (numerically) a whole number?
#' @keywords internal
#' @noRd
.wri_is_whole <- function(x) abs(x - round(x)) < 1e-6

#' Force a raster onto a template grid (no-op when it already matches)
#' @keywords internal
#' @noRd
.wri_fit_to <- function(x, template) {
  same <- terra::compareGeom(x, template, crs = FALSE, ext = TRUE, rowcol = TRUE,
                             res = TRUE, stopOnError = FALSE, messages = FALSE)
  if (isTRUE(same)) return(x)
  terra::resample(x, template, method = "near")
}

#' Mask a raster to polygons
#'
#' Native cells are kept when their centre is inside (touches = FALSE), the
#' usual zonal rule; coarse cells when the polygon touches them, so edge
#' cells that are partly inside keep their (inside-only) average. A polygon
#' smaller than one cell would mask everything with the centre rule, so tiny
#' results that come back empty are re-masked with touches = TRUE.
#' @keywords internal
#' @noRd
.wri_mask <- function(r, geom, touches = FALSE) {
  out <- terra::mask(r, geom, touches = touches)
  if (!touches && terra::ncell(out) <= 1e4) {
    has <- function(x) any(!is.na(terra::values(x, mat = FALSE)))
    if (!has(out) && has(r)) out <- terra::mask(r, geom, touches = TRUE)
  }
  out
}

#' Execute a read plan for one WRI grid layer (does I/O)
#'
#' Native: crop (+ mask) the 90 m cells. Coarse from native: crop + mask at
#' 90 m, then average (aggregate for whole factors, area-weighted resample
#' otherwise). Coarse from an overview: crop the overview, put it on the
#' exact WRI-aligned grid (overview cells are a hair larger than 90 m x
#' factor because the grid is not a multiple of the factor), average further
#' if needed, clamp, then mask counting cells the AOI touches.
#' @keywords internal
#' @noRd
.wri_execute_plan <- function(plan, id, url, aoi_prep, mask) {
  do_mask <- isTRUE(mask) && !is.null(aoi_prep) && aoi_prep$polygonal

  if (plan$kind == "lazy") {
    r <- .wri_open(url)
    names(r) <- id
    return(r)
  }

  if (plan$kind == "native") {
    src_r <- .wri_open(url)
    r <- terra::crop(src_r, plan$window, snap = "out")
    if (do_mask) r <- .wri_mask(r, aoi_prep$geom_grid, touches = FALSE)
    names(r) <- id
    return(r)
  }

  tmpl <- .wri_template(plan$template, plan$tres)
  src <- plan$source

  if (is.na(src$level)) {
    read_ext <- terra::intersect(terra::ext(tmpl), .wri_grid_extent())
    src_r <- .wri_open(url)
    r <- terra::crop(src_r, read_ext, snap = "out")
    if (do_mask) r <- .wri_mask(r, aoi_prep$geom_grid, touches = FALSE)
    out <- if (.wri_is_whole(plan$factor)) {
      terra::aggregate(r, fact = round(plan$factor), fun = "mean", na.rm = TRUE)
    } else {
      terra::resample(r, tmpl, method = "average")
    }
    out <- .wri_fit_to(out, tmpl)
    do_mask <- FALSE  # already masked at 90 m, which is exact
  } else {
    ov <- .wri_open(url, level = src$level)
    ovc <- terra::crop(ov, terra::intersect(terra::ext(tmpl), terra::ext(ov)),
                       snap = "out")
    m <- plan$factor / src$factor
    if (.wri_is_whole(m)) {
      m <- round(m)
      fine <- .wri_template(plan$template, plan$tres / m)
      aligned <- terra::resample(ovc, fine, method = "near")
      out <- if (m > 1L) {
        terra::aggregate(aligned, fact = m, fun = "mean", na.rm = TRUE)
      } else {
        aligned
      }
      out <- .wri_fit_to(out, tmpl)
    } else {
      out <- terra::resample(ovc, tmpl, method = "average")
    }
  }

  out <- .wri_clamp(out, .wri_value_range(id))
  if (do_mask) out <- .wri_mask(out, aoi_prep$geom_grid, touches = TRUE)
  names(out) <- id
  out
}

#' Fetch one WRI grid layer: plan, cache, read, cache
#'
#' Shared by get_layer() and wri_get(); the AOI is already prepared and its
#' overlap with the grid already checked.
#' @keywords internal
#' @noRd
.wri_fetch_layer <- function(id, url, aoi_prep, mask = TRUE, res = NULL,
                             cache = FALSE, quiet = TRUE) {
  plan <- .wri_plan_read(id, aoi_prep, res)
  # Warn about eroded-overview gaps even when the result comes from the cache:
  # the cached raster has the same gaps.
  if (!is.null(plan$warning)) warning(plan$warning, call. = FALSE)

  use_cache <- isTRUE(cache) && plan$kind != "lazy"
  key <- NULL
  if (use_cache) {
    key <- .wri_cache_key(list(
      id = id, url = url,
      aoi = .wri_aoi_wkt(aoi_prep),
      res_m = plan$tres,
      mask = isTRUE(mask) && !is.null(aoi_prep) && aoi_prep$polygonal,
      source_level = if (is.null(plan$source)) "native" else plan$source$level
    ))
    hit <- .wri_cache_get(id, key, quiet = quiet)
    if (!is.null(hit)) return(hit)
  }

  if (plan$kind != "lazy" && is.null(plan$warning)) {
    mcells <- format(round(plan$read_cells / 1e6), big.mark = ",")
    if (plan$read_cells > .wri_max_read_cells()) {
      .wri_msg(
        "Reading ", mcells, " million cells of '", id, "'; this can take ",
        "several minutes. Use res = \"auto\" or a coarser res for a quick look.",
        quiet = quiet
      )
    } else if (plan$kind == "coarse" && is.na(plan$source$level) &&
               plan$read_cells > 2e7) {
      # Averaging native cells is exact but slow for state-sized areas
      # (~30 s per layer); a coarser res does not shrink this read.
      .wri_msg(
        "Averaging ", mcells, " million native cells of '", id, "'; this ",
        "can take a minute (this layer has no usable overviews).",
        quiet = quiet
      )
    }
  }
  .wri_msg("Reading '", id, "' at ", .wri_plan_text(plan), ".", quiet = quiet)

  out <- .wri_with_gdal_config(.wri_with_terra_progress(tryCatch(
    .wri_execute_plan(plan, id, url, aoi_prep, mask),
    error = function(e) .wri_retrieval_error(id, url, e)
  ), show = !quiet))

  if (use_cache) {
    out <- .wri_cache_put(out, id, key, quiet = quiet, meta = list(
      res_m = plan$tres,
      masked = isTRUE(mask) && !is.null(aoi_prep) && aoi_prep$polygonal,
      aoi = if (is.null(aoi_prep)) "none" else "custom",
      source = .wri_plan_text(plan),
      url = url
    ))
  }
  out
}
