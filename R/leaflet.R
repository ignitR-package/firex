# =============================================================================
# Interactive maps (module F): wri_map_interactive()
#
# Turns WRI layers into a leaflet web map. The hard part is getting a raster
# on the 90 m EPSG:5070 grid into Web Mercator (EPSG:3857) efficiently:
#
#   1. reduce the source to about `max_mb` worth of cells (NA-aware mean, or
#      a regular sample for lazily-read remote rasters, so nothing big is
#      ever downloaded just to be thrown away);
#   2. trim empty margins and find the data footprint in lon/lat from the
#      cells that hold data. Projecting the *extent* of the full WRI grid
#      does not work: its north-west corner lies beyond the pole in lon/lat,
#      so terra/GDAL return a world-wide (or NaN) extent;
#   3. build a 3857 template over that footprint whose cell count respects
#      the budget, and resample into it (bilinear for scores, nearest for
#      classes);
#   4. hand leaflet the finished image with project = FALSE.
# =============================================================================

#' Friendly names for common basemaps (used as layer-control labels)
#' @keywords internal
#' @noRd
.wri_basemap_labels <- c(
  Esri.WorldGrayCanvas = "Light gray",
  CartoDB.Positron = "Light",
  CartoDB.PositronNoLabels = "Light (no labels)",
  CartoDB.DarkMatter = "Dark",
  CartoDB.Voyager = "Streets (Voyager)",
  OpenStreetMap = "OpenStreetMap",
  OpenStreetMap.Mapnik = "OpenStreetMap",
  OpenTopoMap = "Terrain",
  Esri.WorldImagery = "Satellite",
  Esri.WorldTopoMap = "Topographic",
  Esri.WorldShadedRelief = "Shaded relief"
)

#' Attribution shown with every WRI raster image
#' @keywords internal
#' @noRd
.wri_leaflet_attribution <- paste0(
  "Data: <a href=\"https://www.wildfireindex.org\" target=\"_blank\">",
  "Wildfire Resilience Index</a> (NCEAS, KNB)"
)

#' Interactive web map of WRI layers
#'
#' Draws one or more Wildfire Resilience Index layers on a zoomable
#' [leaflet](https://rstudio.github.io/leaflet/) map with a legend, a scale
#' bar, an outline of your area of interest and, for several layers, a layer
#' switcher. It is the quickest way to *look around* a place: pan, zoom and
#' flip between basemaps (street map, satellite) under the scores.
#'
#' Rasters are resampled to Web Mercator (EPSG:3857) for display and reduced
#' so that each image stays below about `max_mb` megabytes, which keeps the
#' map fast and small enough to save with [htmlwidgets::saveWidget()]. For
#' analysis, use the original raster, not the map.
#'
#' By default the colours stretch over the bulk of the values in view (2nd
#' to 98th percentile, rounded outward, never beyond the layer's valid range
#' of 0-100 for domain scores and the WRI score or 0-1 for everything else),
#' so local differences are visible; use `limits = "full"` for the whole
#' valid range when maps must be comparable. Legends read from high (top,
#' dark) to low. Rasters whose values fall well outside the valid range (for
#' example differences from [wri_relative()]) are coloured on their own
#' range, with a diverging palette centred on zero when they straddle it.
#' Categorical rasters (from [wri_classify()]) get one colour per class. The
#' few Aleutian islands west of the 180th meridian are not drawn.
#'
#' @param x What to map: a WRI layer id or a vector of ids (see
#'   [wri_layers()]), a `wri_layers` table, or a `terra` `SpatRaster` with
#'   one or more layers (e.g. from [wri_get()]). Ids are fetched with
#'   [get_layer()] over `aoi` at resolution `res`.
#' @param aoi Optional area of interest: a place name (see [wri_place()]),
#'   a `SpatVector` or `sf` polygon, a file path, or a numeric bounding box
#'   `c(xmin, ymin, xmax, ymax)`. Its outline is drawn and the map zooms to
#'   it. When `x` is a `SpatRaster`, it is cropped to the AOI extent.
#' @param palette Colour palette for continuous layers: `"wri"` (default,
#'   light = low resilience, dark = high), `"viridis"`, `"mako"`,
#'   `"inferno"` or `"diverging"`, or a vector of two or more colours.
#'   See [wri_palette()].
#' @param opacity Opacity of the raster images, between 0 and 1.
#' @param basemap Background tiles: one or more provider names from
#'   `leaflet::providers` (e.g. `"Esri.WorldGrayCanvas"`, the default quiet
#'   light-gray map; `"Esri.WorldImagery"` for satellite; `"OpenTopoMap"`
#'   or `"Esri.WorldTopoMap"` for terrain; `"OpenStreetMap"`). Several give
#'   a basemap switcher; a named vector sets the switcher labels. `NULL` or
#'   `"none"` draws no tiles. CARTO basemaps (`"CartoDB.*"`) now require an
#'   API key and show a watermark without one.
#' @param aoi_crs CRS of `aoi` when it carries none (e.g. `4326` for a
#'   lon/lat bounding box).
#' @param res Resolution used when fetching layer ids: `"auto"` (default; a
#'   coarse overview for large areas), a number of metres, or `NULL` for
#'   native 90 m cells. Ignored when `x` is a `SpatRaster`.
#' @param relative Logical. If `TRUE`, map each layer as the difference
#'   from its West-wide median ([wri_relative()]) with a diverging palette:
#'   blue above the West, red below.
#' @param limits Colour scale limits: `NULL` (default) stretches over the
#'   data, `"full"` uses the layer's whole valid range (`"fixed"` is
#'   accepted as a synonym), or a numeric
#'   `c(min, max)` used for every layer.
#' @param max_mb Approximate size limit in megabytes for each layer's image
#'   (default 3). Larger values give sharper but heavier maps.
#' @param quiet Logical; suppress progress messages while fetching.
#'
#' @return A `leaflet` htmlwidget. Print it to view it in the RStudio viewer
#'   or a browser, add to it with other `leaflet` functions, or save it with
#'   `htmlwidgets::saveWidget()`. With several layers, the first is shown
#'   and the rest can be switched on in the layer control.
#'
#' @examples
#' if (requireNamespace("leaflet", quietly = TRUE)) {
#'   # Any SpatRaster on the WRI grid (here a small synthetic one)
#'   r <- terra::rast(nrows = 60, ncols = 60, xmin = -2200000,
#'                    xmax = -2200000 + 60 * 90, ymin = 1950000,
#'                    ymax = 1950000 + 60 * 90, crs = "EPSG:5070")
#'   terra::values(r) <- seq(0, 100, length.out = terra::ncell(r))
#'   names(r) <- "WRI_score"
#'   m <- wri_map_interactive(r)
#'   if (interactive()) m
#' }
#'
#' \donttest{
#' if (interactive() && requireNamespace("leaflet", quietly = TRUE)) {
#'   # Fetch and map a layer for a county, with a satellite basemap option
#'   wri_map_interactive("WRI_score", aoi = "Butte County, CA",
#'                       basemap = c("Esri.WorldGrayCanvas",
#'                                   "Esri.WorldImagery"))
#'
#'   # Several layers: switch between them in the layer control
#'   wri_map_interactive(c("water_domain_score", "species_domain_score"),
#'                       aoi = "Oregon")
#'
#'   # Where is the West's resilience above or below typical?
#'   wri_map_interactive("WRI_score", relative = TRUE)
#' }
#' }
#' @family interactive
#' @export
wri_map_interactive <- function(x, aoi = NULL, palette = "wri", opacity = 0.8,
                                basemap = "Esri.WorldGrayCanvas",
                                aoi_crs = NULL, res = "auto", relative = FALSE,
                                limits = NULL, max_mb = 3, quiet = FALSE) {
  .wri_need("leaflet", "draw interactive maps")
  if (missing(x)) {
    stop("Give a layer id or a SpatRaster, e.g. ",
         "wri_map_interactive(\"WRI_score\").", call. = FALSE)
  }
  cols <- .wri_leaflet_palette(palette)
  if (!is.numeric(opacity) || length(opacity) != 1L || is.na(opacity) ||
      opacity < 0 || opacity > 1) {
    stop("`opacity` must be a single number between 0 and 1.", call. = FALSE)
  }
  if (!is.numeric(max_mb) || length(max_mb) != 1L || is.na(max_mb) ||
      max_mb < 0.05) {
    stop("`max_mb` must be a single number of megabytes (at least 0.05).",
         call. = FALSE)
  }
  .wri_check_tf(relative, "relative")
  .wri_check_tf(quiet, "quiet")
  if (identical(limits, "full")) limits <- "fixed"
  if (!(is.null(limits) || identical(limits, "fixed") ||
        (is.numeric(limits) && length(limits) == 2L &&
         all(is.finite(limits)) && limits[1] < limits[2]))) {
    stop("`limits` must be NULL (stretch to the data), \"full\" (the ",
         "full valid range) or c(min, max) with min < max.", call. = FALSE)
  }
  tiles <- .wri_leaflet_basemaps(basemap)

  # One AOI resolution for every layer (a place name is looked up once).
  v <- .wri_as_spatvector(aoi, aoi_crs = aoi_crs)
  layers <- .wri_leaflet_layers(x, v, res = res, quiet = quiet)
  if (relative) {
    layers <- lapply(layers, function(r) {
      if (terra::is.factor(r)[1]) {
        stop("`relative = TRUE` needs continuous scores, not classes.",
             call. = FALSE)
      }
      wri_relative(r)
    })
  }

  # Group names must be unique: they key the layer control and legends.
  ids <- vapply(layers, names, character(1))
  groups <- make.unique(.wri_layer_label(ids), sep = " ")

  budget <- floor(max_mb * 1e6 / 4)  # RGBA bytes per cell
  m <- leaflet::leaflet(options = leaflet::leafletOptions(minZoom = 2))
  for (i in seq_along(tiles)) {
    m <- leaflet::addProviderTiles(m, tiles[[i]], group = names(tiles)[i])
  }

  # Prepare every layer first. A layer with no data in the area (e.g. a
  # US-only layer over British Columbia) is skipped with a warning instead
  # of failing the whole map; with nothing left, the error is raised.
  preps <- vector("list", length(layers))
  empty <- NULL
  for (i in seq_along(layers)) {
    preps[i] <- list(tryCatch(
      .wri_leaflet_prepare(layers[[i]], id = ids[i], cols = cols,
                           budget = budget, relative = relative,
                           user_palette = !(is.character(palette) &&
                             length(palette) == 1L && !is.na(palette) &&
                             tolower(palette) == "wri"),
                           limits = limits),
      wri_no_data = function(e) {
        if (is.null(empty)) empty <<- e
        NULL
      }
    ))
  }
  keep <- !vapply(preps, is.null, logical(1))
  if (!any(keep)) {
    if (length(layers) == 1L) stop(empty)
    stop("None of the layers has data to map in this area.", call. = FALSE)
  }
  if (!all(keep)) {
    warning("Skipped layer(s) with no data in this area: ",
            paste(ids[!keep], collapse = ", "), ".", call. = FALSE)
    preps <- preps[keep]
    ids <- ids[keep]
    groups <- groups[keep]
  }

  bounds <- NULL
  for (i in seq_along(preps)) {
    prep <- preps[[i]]
    bounds <- .wri_union_bounds(bounds, prep$bounds)
    m <- leaflet::addRasterImage(
      m, prep$raster, colors = prep$pal, opacity = opacity, group = groups[i],
      project = FALSE, maxBytes = budget * 4 * 1.25 + 65536,
      attribution = .wri_leaflet_attribution
    )
    m <- .wri_leaflet_legend(m, prep, title = groups[i], group = groups[i])
  }

  overlay <- groups
  if (!is.null(v)) {
    aoi_group <- "Area of interest"
    m <- .wri_leaflet_aoi(m, v, group = aoi_group)
    overlay <- c(overlay, aoi_group)
    # Zoom to the AOI (the data were fetched or cropped to it)
    ab <- .wri_lonlat_bounds(terra::project(v, "EPSG:4326"))
    if (!is.null(ab)) bounds <- ab
  }

  if (length(overlay) > 1L || length(tiles) > 1L) {
    m <- leaflet::addLayersControl(
      m,
      baseGroups = if (length(tiles) > 1L) names(tiles) else character(),
      overlayGroups = overlay,
      options = leaflet::layersControlOptions(collapsed = length(groups) > 6L)
    )
  }
  if (length(groups) > 1L) m <- leaflet::hideGroup(m, groups[-1])

  m <- leaflet::addScaleBar(
    m, position = "bottomleft",
    options = leaflet::scaleBarOptions(imperial = TRUE, metric = TRUE)
  )
  if (!is.null(bounds)) {
    m <- leaflet::fitBounds(m, bounds[1], bounds[2], bounds[3], bounds[4])
    m <- leaflet::addEasyButton(m, leaflet::easyButton(
      icon = "fa-crosshairs", title = "Zoom to the data",
      onClick = leaflet::JS(sprintf(
        "function(btn, map) { map.fitBounds([[%.5f, %.5f], [%.5f, %.5f]]); }",
        bounds[2], bounds[1], bounds[4], bounds[3]
      ))
    ))
  }
  m
}

# -----------------------------------------------------------------------------
# Argument helpers
# -----------------------------------------------------------------------------

#' Colours for a continuous leaflet palette (name or colour vector)
#' @keywords internal
#' @noRd
.wri_leaflet_palette <- function(palette) {
  ok <- c("wri", "viridis", "mako", "inferno", "diverging")
  if (is.character(palette) && length(palette) == 1L && !is.na(palette) &&
      tolower(palette) %in% ok) {
    return(wri_palette(tolower(palette)))
  }
  if (is.character(palette) && length(palette) >= 2L && !anyNA(palette)) {
    valid <- vapply(palette, function(p) {
      !inherits(tryCatch(grDevices::col2rgb(p), error = function(e) e),
                "error")
    }, logical(1))
    if (all(valid)) return(unname(palette))
    stop("Not valid colours in `palette`: ",
         paste(palette[!valid], collapse = ", "), ".", call. = FALSE)
  }
  stop("`palette` must be one of ", paste0("\"", ok, "\"", collapse = ", "),
       ", or a vector of two or more colours.", call. = FALSE)
}

#' Validate a TRUE/FALSE argument
#' @keywords internal
#' @noRd
.wri_check_tf <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop("`", arg, "` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Validate basemap providers; returns a named list (label -> provider)
#' @keywords internal
#' @noRd
.wri_leaflet_basemaps <- function(basemap) {
  if (is.null(basemap) || identical(basemap, "none") ||
      identical(basemap, NA) || !length(basemap)) {
    return(list())
  }
  if (!is.character(basemap) || anyNA(basemap) || any(!nzchar(basemap))) {
    stop("`basemap` must be provider names such as \"Esri.WorldGrayCanvas\", ",
         "or NULL for no tiles.", call. = FALSE)
  }
  if (any(startsWith(basemap, "CartoDB"))) {
    message("CARTO basemaps now need an API key and may show a watermark; ",
            "\"Esri.WorldGrayCanvas\" is a key-free light basemap.")
  }
  known <- names(leaflet::providers)
  bad <- !basemap %in% known
  if (any(bad)) {
    sug <- unique(unlist(lapply(basemap[bad], function(b) {
      known[agrep(b, known, max.distance = 0.2, ignore.case = TRUE)]
    })))
    stop("Unknown basemap: ", paste(basemap[bad], collapse = ", "), ".",
         if (length(sug)) {
           paste0("\nDid you mean: ", paste(utils::head(sug, 5),
                                           collapse = ", "), "?")
         },
         "\nSee names(leaflet::providers) for the full list.", call. = FALSE)
  }
  labs <- names(basemap)
  if (is.null(labs)) labs <- rep("", length(basemap))
  auto <- unname(.wri_basemap_labels[basemap])
  auto[is.na(auto)] <- basemap[is.na(auto)]
  labs[is.na(labs) | !nzchar(labs)] <- auto[is.na(labs) | !nzchar(labs)]
  labs <- make.unique(labs, sep = " ")
  stats::setNames(as.list(unname(basemap)), labs)
}

# -----------------------------------------------------------------------------
# Getting the rasters
# -----------------------------------------------------------------------------

#' Turn `x` into a list of single-layer SpatRasters
#'
#' Layers are kept separate: ids fetched at `res = "auto"` may come back at
#' different resolutions (overview health differs per layer), so they cannot
#' always be stacked.
#' @keywords internal
#' @noRd
.wri_leaflet_layers <- function(x, v = NULL, res = "auto", quiet = FALSE) {
  if (inherits(x, "SpatRaster")) {
    n <- terra::nlyr(x)
    if (n < 1L) stop("`x` has no layers.", call. = FALSE)
    if (n > 20L) {
      stop("`x` has ", n, " layers; an interactive map takes at most 20. ",
           "Subset it, e.g. x[[1:5]].", call. = FALSE)
    }
    if (!terra::hasValues(x)) {
      stop("`x` has no values to map.", call. = FALSE)
    }
    if (!is.null(v)) x <- .wri_crop_to(x, v)
    nm <- names(x)
    nm[is.na(nm) | !nzchar(nm)] <- paste0("layer_", which(is.na(nm) |
                                                           !nzchar(nm)))
    return(lapply(seq_len(n), function(i) {
      r <- x[[i]]
      names(r) <- nm[i]
      r
    }))
  }
  if (is.data.frame(x) && "id" %in% names(x)) x <- as.character(x$id)
  if (is.factor(x)) x <- as.character(x)
  if (!is.character(x) || !length(x) || anyNA(x) || any(!nzchar(x))) {
    stop("`x` must be WRI layer ids (see wri_layers()) or a terra ",
         "SpatRaster, not ", class(x)[1], ".", call. = FALSE)
  }
  x <- unique(x)
  if (length(x) > 20L) {
    stop("An interactive map takes at most 20 layers (got ", length(x),
         ").", call. = FALSE)
  }
  lapply(seq_along(x), function(i) {
    .wri_msg("Fetching ", x[i], " (", i, "/", length(x), ") ...",
             quiet = quiet)
    r <- get_layer(x[i], aoi = v, res = res, quiet = TRUE)
    names(r) <- x[i]
    r
  })
}

#' Crop a raster to a vector's extent (error when they do not overlap)
#' @keywords internal
#' @noRd
.wri_crop_to <- function(x, v) {
  vp <- terra::project(v, terra::crs(x))
  ev <- terra::ext(vp)
  # Points (and straight north-south / east-west lines) have a zero-width
  # extent, which never "intersects" anything: widen it to about 5 km
  # around them, matching the zoom used for such AOIs.
  pad <- if (terra::is.lonlat(x)) 0.05 else 5000
  ev <- as.vector(ev)
  if (ev[["xmax"]] - ev[["xmin"]] < pad / 50) {
    ev[c("xmin", "xmax")] <- ev[c("xmin", "xmax")] + c(-pad, pad)
  }
  if (ev[["ymax"]] - ev[["ymin"]] < pad / 50) {
    ev[c("ymin", "ymax")] <- ev[c("ymin", "ymax")] + c(-pad, pad)
  }
  e <- terra::intersect(terra::ext(x), terra::ext(ev))
  if (is.null(e)) {
    stop("`aoi` does not overlap the raster `x`.", call. = FALSE)
  }
  terra::crop(x, e, snap = "out")
}

# -----------------------------------------------------------------------------
# Raster -> Web Mercator image
# -----------------------------------------------------------------------------

#' Prepare one layer for leaflet
#'
#' @return list(raster = 3857 SpatRaster (numeric codes), pal = leaflet
#'   colour function, bounds = c(lon_min, lat_min, lon_max, lat_max),
#'   legend = list(...)).
#' @keywords internal
#' @noRd
.wri_leaflet_prepare <- function(r, id, cols, budget = 750000,
                                 relative = FALSE, user_palette = FALSE,
                                 limits = NULL) {
  categorical <- isTRUE(terra::is.factor(r)[1])
  # levels() gives the codes and the *active* label column (cats() gives
  # every column, whose second need not be the active one)
  lv <- if (categorical) terra::levels(r)[[1]] else NULL

  r <- .wri_leaflet_reduce(r, budget, categorical)
  r <- tryCatch(terra::trim(r), error = function(e) r)
  fp <- .wri_footprint(r)
  if (is.null(fp)) {
    .wri_no_data_error("Layer '", id, "' has no data to map in this area.")
  }
  tmpl <- .wri_mercator_template(fp, r, budget)
  if (categorical) {
    levels(r) <- NULL  # S4 method from terra: drop the class labels
  }
  out <- terra::project(r, tmpl,
                        method = if (categorical) "near" else "bilinear")
  if (!.wri_any_finite(out)) {
    # A raster only a cell or two across can fall between the template's
    # cell centres; let terra pick a grid around it instead.
    out <- terra::project(r, "EPSG:3857", method = "near")
  }
  names(out) <- id

  if (categorical) {
    sty <- .wri_leaflet_classes(out, lv)
  } else {
    sty <- .wri_leaflet_scale(out, id, cols, relative = relative,
                              user_palette = user_palette, limits = limits)
    out <- sty$raster
  }
  list(raster = out, pal = sty$pal, legend = sty$legend,
       bounds = fp)
}

#' Signal "this layer has nothing to draw" (class wri_no_data)
#'
#' A classed error so wri_map_interactive() can skip empty layers of a
#' multi-layer map while other errors still propagate.
#' @keywords internal
#' @noRd
.wri_no_data_error <- function(...) {
  stop(structure(
    class = c("wri_no_data", "error", "condition"),
    list(message = paste0(...), call = NULL)
  ))
}

#' Does a raster hold at least one finite value?
#' @keywords internal
#' @noRd
.wri_any_finite <- function(r) {
  mm <- suppressWarnings(terra::minmax(r, compute = TRUE))
  any(is.finite(mm))
}

#' Reduce a raster to about `budget` cells
#'
#' In-memory scores are averaged (NA-aware). Classes, and file- or
#' remote-backed rasters, are read on a regular sample grid: classes keep
#' valid codes, and only the needed blocks of remote files are fetched.
#' @keywords internal
#' @noRd
.wri_leaflet_reduce <- function(r, budget, categorical = FALSE) {
  n <- terra::ncell(r)
  if (n <= budget) return(r)
  fact <- ceiling(sqrt(n / budget))
  nm <- names(r)
  if (categorical || !all(terra::inMemory(r))) {
    out <- terra::spatSample(r, size = budget, method = "regular",
                             as.raster = TRUE)
  } else {
    out <- terra::aggregate(r, fact = fact, fun = "mean", na.rm = TRUE)
  }
  names(out) <- nm
  out
}

#' Lon/lat bounding box of the cells that hold data
#'
#' Uses the centres of non-NA cells of a coarse copy, so it works for any
#' CRS and for extents whose corners do not project (the full WRI grid).
#' Longitudes are kept on the western side of the antimeridian.
#' @return c(lon_min, lat_min, lon_max, lat_max) or NULL when there is no
#'   data.
#' @keywords internal
#' @noRd
.wri_footprint <- function(r) {
  # 1 where there is data, NA elsewhere (works for scores and classes)
  valid <- terra::ifel(terra::not.na(r), 1, NA)
  k <- max(1L, floor(max(dim(r)[1:2]) / 150))
  coarse <- if (k > 1L) {
    terra::aggregate(valid, fact = k, fun = "max", na.rm = TRUE)
  } else {
    valid
  }
  pts <- terra::as.points(coarse, values = TRUE, na.rm = TRUE)
  if (!nrow(pts)) return(NULL)
  # Cells beyond the pole (corners of the full grid) do not project; GDAL
  # warns and returns non-finite coordinates, which are dropped below.
  xy <- terra::crds(suppressWarnings(terra::project(pts, "EPSG:4326")))
  xy <- xy[is.finite(xy[, 1]) & is.finite(xy[, 2]), , drop = FALSE]
  # Drop the far side of the antimeridian (Aleutians west of 180 degrees)
  if (any(xy[, 1] > 90) && any(xy[, 1] < -90)) {
    xy <- xy[xy[, 1] < 0, , drop = FALSE]
  }
  if (!nrow(xy)) return(NULL)
  # Pad by the coarse cell size (in degrees) so edge cells are covered
  half <- terra::res(coarse)
  pad_m <- if (terra::is.lonlat(coarse)) max(half) * 111320 else max(half)
  pad_lat <- pad_m / 111320
  pad_lon <- pad_lat / max(cos(max(abs(xy[, 2])) * pi / 180), 0.1)
  c(max(min(xy[, 1]) - pad_lon, -180), max(min(xy[, 2]) - pad_lat, -85),
    min(max(xy[, 1]) + pad_lon, 180), min(max(xy[, 2]) + pad_lat, 85))
}

#' A Web Mercator template covering `fp` with at most `budget` cells
#'
#' Cells are never smaller than the source cells (stretched by the Mercator
#' scale at the footprint's mid latitude), so small areas are not upsampled.
#' @keywords internal
#' @noRd
.wri_mercator_template <- function(fp, src, budget) {
  merc <- function(lon, lat) {
    cbind(lon * 20037508.342789244 / 180,
          log(tan((90 + lat) * pi / 360)) * 6378137)
  }
  ll <- merc(fp[1], fp[2])
  ur <- merc(fp[3], fp[4])
  w <- ur[1] - ll[1]
  h <- ur[2] - ll[2]
  lat_mid <- mean(fp[c(2, 4)])
  src_m <- max(terra::res(src))
  if (terra::is.lonlat(src)) src_m <- src_m * 111320 * cos(lat_mid * pi / 180)
  natural <- src_m / max(cos(lat_mid * pi / 180), 0.05)
  res <- max(sqrt(w * h / budget), natural, 1e-6)
  terra::rast(
    xmin = ll[1], xmax = ll[1] + max(1L, ceiling(w / res)) * res,
    ymin = ll[2], ymax = ll[2] + max(1L, ceiling(h / res)) * res,
    resolution = res, crs = "EPSG:3857"
  )
}

#' Colour scale for a continuous layer
#'
#' Known WRI ids are on a fixed range (0-100 or 0-1; coarse overviews
#' overshoot it slightly and are clamped). `limits = NULL` stretches the
#' colours over the bulk of the data (2nd-98th percentile, rounded outward,
#' never beyond the valid range) so local contrast is visible; "fixed" uses
#' the whole valid range so maps are comparable. Values well outside the
#' valid range (or unknown layers) use the data range; data straddling zero
#' get symmetric limits and a diverging palette. Values beyond the limits
#' take the end colours.
#' @keywords internal
#' @noRd
.wri_leaflet_scale <- function(r, id, cols, relative = FALSE,
                               user_palette = FALSE, limits = NULL) {
  v <- terra::values(r, mat = FALSE)
  v <- v[is.finite(v)]
  if (!length(v)) {
    .wri_no_data_error("Layer '", id, "' has no finite values to map.")
  }
  mm <- range(v)
  known <- !identical(.wri_layer_label(id), id)
  vr <- unname(.wri_value_range(id))
  span <- vr[2] - vr[1]
  fits <- known && !relative && mm[1] >= vr[1] - 0.15 * span &&
    mm[2] <= vr[2] + 0.15 * span
  diverging <- !fits && (relative || (mm[1] < 0 && mm[2] > 0))

  if (is.numeric(limits)) {
    lims <- limits
  } else if (diverging) {
    a <- .wri_nice_up(if (identical(limits, "fixed")) max(abs(mm)) else
      stats::quantile(abs(v), 0.98, names = FALSE))
    lims <- c(-a, a)
  } else if (identical(limits, "fixed")) {
    lims <- if (fits) vr else mm
  } else {
    q <- stats::quantile(v, c(0.02, 0.98), names = FALSE)
    lims <- .wri_nice_range(q)
    if (fits) lims <- c(max(lims[1], vr[1]), min(lims[2], vr[2]))
  }
  if (lims[1] >= lims[2]) lims <- lims[1] + c(-0.5, 0.5) * max(abs(lims[1]) *
                                                              0.1, 1e-3)
  r <- .wri_clamp(r, lims)

  if (diverging) {
    if (!user_palette) cols <- wri_palette("diverging")
    sub <- if (relative || known) "Difference from the West-wide median"
  } else if (fits) {
    sub <- paste0(if (vr[2] == 100) "Score 0\u2013100" else
      "Indicator 0\u20131", " \u00b7 higher = more resilient")
    if (is.null(limits) && (lims[1] > vr[1] || lims[2] < vr[2])) {
      sub <- c(sub, "Colours stretched to the values shown")
    }
  } else {
    sub <- NULL
  }
  digits <- .wri_digits(diff(lims))
  pal <- leaflet::colorNumeric(cols, domain = lims, na.color = "#00000000")
  # The legend runs high (top) to low: reversed colours here; the labels are
  # mirrored to match in .wri_leaflet_legend()
  pal_legend <- leaflet::colorNumeric(rev(cols), domain = lims,
                                      na.color = "#00000000")
  list(raster = r, pal = pal,
       legend = list(type = "numeric", pal = pal_legend, values = lims,
                     subtitle = sub, digits = digits))
}

#' Round a range outward to a "nice" step (from pretty())
#' @keywords internal
#' @noRd
.wri_nice_range <- function(q) {
  if (q[1] == q[2]) return(q)
  step <- diff(pretty(q, n = 5))[1]
  c(floor(q[1] / step + 1e-9) * step, ceiling(q[2] / step - 1e-9) * step)
}

#' Round a positive number up to a "nice" value
#' @keywords internal
#' @noRd
.wri_nice_up <- function(a) {
  if (!is.finite(a) || a <= 0) return(1)
  p <- pretty(c(0, a), n = 5)
  p[which(p >= a - 1e-12)[1]]
}

#' Decimal places for legend labels given the size of a range
#' @keywords internal
#' @noRd
.wri_digits <- function(span) {
  if (!is.finite(span) || span <= 0) return(2L)
  as.integer(max(0, min(4, 2 - floor(log10(span)))))
}

#' Colour scale for a categorical layer (e.g. from wri_classify())
#' @keywords internal
#' @noRd
.wri_leaflet_classes <- function(r, lv) {
  if (is.data.frame(lv) && ncol(lv) >= 2L && nrow(lv)) {
    codes <- lv[[1]]
    labs <- as.character(lv[[2]])
  } else {
    v <- terra::values(r, mat = FALSE)
    codes <- sort(unique(v[is.finite(v)]))
    labs <- as.character(codes)
  }
  if (!length(codes)) stop("The categorical layer has no classes.",
                           call. = FALSE)
  # colorFactor() sorts its domain, so pair colours and labels in code order
  o <- order(codes)
  codes <- codes[o]
  labs <- labs[o]
  cols <- wri_palette("classes", n = length(codes))
  pal <- leaflet::colorFactor(cols, domain = codes, na.color = "#00000000")
  list(pal = pal,
       legend = list(type = "classes", colors = rev(cols), labels = rev(labs)))
}

# -----------------------------------------------------------------------------
# Map decorations
# -----------------------------------------------------------------------------

#' Escape text for HTML
#' @keywords internal
#' @noRd
.wri_html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

#' Add the legend for one prepared layer
#' @keywords internal
#' @noRd
.wri_leaflet_legend <- function(m, prep, title, group) {
  lg <- prep$legend
  html <- paste0("<strong>", .wri_html_escape(title), "</strong>")
  if (length(lg$subtitle)) {
    html <- paste0(html, "<br><span style=\"font-weight:normal;",
                   "font-size:11px;color:#666666\">",
                   paste(.wri_html_escape(lg$subtitle), collapse = "<br>"),
                   "</span>")
  }
  if (identical(lg$type, "classes")) {
    return(leaflet::addLegend(m, position = "bottomright",
                              colors = lg$colors, labels = lg$labels,
                              title = html, opacity = 1, group = group))
  }
  # The legend palette is reversed (high at top), so the colour drawn at the
  # position of cut c belongs to the value lo + hi - c. Place the ticks at
  # the mirrored nice values and label each with the value it shows.
  lims <- lg$values
  s <- sum(lims)
  ticks <- pretty(lims, 7)
  # absorb pretty()'s floating-point fuzz only; never shift a bin by more
  # than addLegend's equal-spacing tolerance
  eps <- min(1e-9 * diff(lims), 1e-9)
  ticks <- ticks[ticks >= lims[1] - eps & ticks <= lims[2] + eps]
  bins <- sort(pmin(pmax(s - ticks, lims[1]), lims[2]))
  if (length(bins) < 2L) bins <- lims  # a single bin would mean "n breaks"
  leaflet::addLegend(
    m, position = "bottomright", pal = lg$pal, values = lims,
    bins = bins, title = html, opacity = 1, group = group,
    labFormat = leaflet::labelFormat(
      digits = lg$digits,
      transform = function(z) s - z
    )
  )
}

#' Draw the AOI: outlines for polygons/lines, markers for points
#' @keywords internal
#' @noRd
.wri_leaflet_aoi <- function(m, v, group) {
  v <- terra::project(v, "EPSG:4326")
  label <- if ("name" %in% names(v)) as.character(v$name) else NULL
  gt <- terra::geomtype(v)
  if (gt == "points") {
    return(leaflet::addCircleMarkers(
      m, data = .wri_vect_lonlat(v), lng = ~lon, lat = ~lat, radius = 6,
      color = "#191919", weight = 2, fillColor = "#ffffff", fillOpacity = 1,
      label = label, group = group
    ))
  }
  if (gt == "lines") {
    v <- terra::as.lines(v)
  }
  # Draw outlines from coordinates (no sf needed): one polyline per feature,
  # its rings / parts separated by NA so leaflet starts a new line there.
  g <- terra::geom(if (gt == "polygons") terra::as.lines(v) else v)
  for (f in unique(g[, "geom"])) {
    gf <- g[g[, "geom"] == f, , drop = FALSE]
    brk <- c(FALSE, diff(gf[, "part"]) != 0)
    idx <- rep(seq_len(nrow(gf)), times = 1L + brk)
    lng <- gf[idx, "x"]
    lat <- gf[idx, "y"]
    gap <- which(brk) + seq_len(sum(brk)) - 1L
    lng[gap] <- NA
    lat[gap] <- NA
    m <- leaflet::addPolylines(
      m, lng = lng, lat = lat, color = "#191919", weight = 2, opacity = 0.9,
      label = if (!is.null(label)) label[f] else NULL, group = group
    )
  }
  m
}

#' Point coordinates as a lon/lat data.frame
#' @keywords internal
#' @noRd
.wri_vect_lonlat <- function(v) {
  xy <- terra::crds(v)
  data.frame(lon = xy[, 1], lat = xy[, 2])
}

#' Lon/lat bounds of a vector (NULL when empty or not finite)
#' @keywords internal
#' @noRd
.wri_lonlat_bounds <- function(v) {
  e <- as.vector(terra::ext(v))
  b <- c(e[["xmin"]], e[["ymin"]], e[["xmax"]], e[["ymax"]])
  if (!all(is.finite(b))) return(NULL)
  # pad points / tiny areas so the map does not zoom to street level
  if (b[3] - b[1] < 0.02) b[c(1, 3)] <- b[c(1, 3)] + c(-0.05, 0.05)
  if (b[4] - b[2] < 0.02) b[c(2, 4)] <- b[c(2, 4)] + c(-0.05, 0.05)
  b
}

#' Union of two lon/lat bounding boxes (either may be NULL)
#' @keywords internal
#' @noRd
.wri_union_bounds <- function(a, b) {
  if (is.null(a)) return(b)
  if (is.null(b)) return(a)
  c(min(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3]), max(a[4], b[4]))
}
