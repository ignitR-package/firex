#' Resolve an area of interest
#'
#' Converts supported area-of-interest inputs to a `terra` polygon, bounding
#' box, extent, and CRS, and keeps the true geometry for masking.
#'
#' @param aoi Area of interest. Accepted inputs include `NULL`, a numeric vector
#'   `c(xmin, ymin, xmax, ymax)`, a character file path readable by
#'   `terra::vect()` or `terra::rast()`, place names (any other character
#'   vector, resolved with [wri_place()]), `sf`/`sfc` objects, an sf `bbox`,
#'   `raster` package objects (`RasterLayer`/`Stack`/`Brick`, `Extent`), `sp`
#'   `Spatial*` objects, or an object supported by `terra::ext()`.
#' @param aoi_crs Optional character or integer CRS specification for `aoi`,
#'   such as `"EPSG:4326"` or `4326`.
#'
#' @return A length-1 logical with result metadata stored in attributes,
#'   including `"aoi"` (extent polygon), `"bbox"`, `"extent"`, `"crs"`,
#'   `"type"`, `"geom"` (the true geometry as a `SpatVector` when the input
#'   had one, otherwise the extent polygon) and `"message"` when validation
#'   fails.
#' @keywords internal
resolve_aoi <- function(aoi, aoi_crs = NULL) {

  # Handle null aoi
  if (is.null(aoi)) {
    return(.make_result(TRUE, aoi = NULL, bbox = NULL, extent = NULL, crs = NULL))
  }

  place_input <- FALSE

  if (is.character(aoi)) {
    if (length(aoi) == 1L && !is.na(aoi) && file.exists(aoi)) {
      # Handle file paths, try converting to vect/rast
      path_obj <- tryCatch(
        terra::vect(aoi),
        error = function(e) NULL
      )

      if (is.null(path_obj)) {
        path_obj <- tryCatch(
          terra::rast(aoi),
          error = function(e) NULL
        )
      }

      if (is.null(path_obj)) {
        return(.make_result(
          FALSE,
          message = "`aoi` file path could not be read by terra::vect() or terra::rast()."
        ))
      }

      aoi <- path_obj
    } else if (length(aoi) == 1L && .wri_looks_like_path(aoi)) {
      return(.make_result(
        FALSE,
        message = paste0(
          "`aoi` looks like a file path but the file does not exist: '", aoi,
          "'. Check the path (relative paths start at getwd()), or give a ",
          "place name such as \"Butte County, CA\"."
        )
      ))
    } else {
      # Anything else is a place name (or several): module B resolves it.
      places <- tryCatch(
        .wri_as_spatvector(aoi),
        error = function(e) e
      )
      if (inherits(places, "error")) {
        return(.make_result(FALSE, message = conditionMessage(places)))
      }
      aoi <- places
      place_input <- TRUE
    }
  }

  # sf / sfc objects: convert to terra so the real geometry is kept.
  if (inherits(aoi, c("sf", "sfc", "sfg"))) {
    converted <- tryCatch(.wri_as_spatvector(aoi), error = function(e) e)
    if (inherits(converted, "error")) {
      return(.make_result(FALSE, message = conditionMessage(converted)))
    }
    aoi <- converted
  }

  # raster / sp / sf-bbox objects: convert to terra so their CRS is read
  # correctly. An sf bbox becomes its rectangle, which only crops.
  input_class <- class(aoi)[1]
  extent_only <- inherits(aoi, "bbox")
  converted <- tryCatch(.wri_aoi_from_other_pkg(aoi), error = function(e) e)
  if (inherits(converted, "error")) {
    return(.make_result(FALSE, message = conditionMessage(converted)))
  }
  aoi <- converted

  # Establish crs
  crs_result <- resolve_aoi_crs(aoi, aoi_crs)

  if (!isTRUE(crs_result)) {
    return(crs_result)
  }

  resolved_crs <- attr(crs_result, "crs")
  # Handle numeric vector input
  if (is.numeric(aoi) && is.null(dim(aoi))) {
    if (length(aoi) != 4L || anyNA(aoi) || any(!is.finite(aoi))) {
      return(.make_result(
        FALSE,
        message = "`aoi` must contain four numeric values: c(xmin, ymin, xmax, ymax)."
      ))
    }

    bbox_label <- paste0(
      "aoi = c(xmin = ", aoi[1],
      ", ymin = ", aoi[2],
      ", xmax = ", aoi[3],
      ", ymax = ", aoi[4],
      ")"
    )

    if (aoi[1] >= aoi[3]) {
      return(.make_result(
        FALSE,
        message = paste0("You supplied ", bbox_label, ". `xmin` must be less than `xmax`.")
      ))
    }

    if (aoi[2] >= aoi[4]) {
      return(.make_result(
        FALSE,
        message = paste0("You supplied ", bbox_label, ". `ymin` must be less than `ymax`.")
      ))
    }

    # User/package bbox order: c(xmin, ymin, xmax, ymax)
    # terra::ext() order: xmin, xmax, ymin, ymax
    extent <- terra::ext(
      aoi[1],
      aoi[3],
      aoi[2],
      aoi[4]
    )

    input_type <- "bbox"

  } else {
    extent <- tryCatch(
      terra::ext(aoi),
      error = function(e) NULL
    )

    input_type <- if (place_input) "place" else input_class
  }

  if (is.null(extent)) {
    return(.make_result(
      FALSE,
      message = "`aoi` is not in a supported format. Provide a numeric bbox, terra spatial object, or another object supported by terra::ext()."
    ))
  }

  ext_vals <- as.vector(extent)
  if (length(ext_vals) != 4L || !all(is.finite(ext_vals))) {
    return(.make_result(
      FALSE,
      message = paste0(
        "`aoi` has no usable extent (it is empty or has missing coordinates). ",
        "Supply at least one polygon, or a bbox c(xmin, ymin, xmax, ymax)."
      )
    ))
  }

  if (extent$xmin >= extent$xmax || extent$ymin >= extent$ymax) {
    return(.make_result(
      FALSE,
      message = "`aoi` has zero-area extent. Single points are not valid AOIs unless buffered."
    ))
  }

  aoi_poly <- tryCatch(
    terra::as.polygons(extent),
    error = function(e) NULL
  )

  if (is.null(aoi_poly)) {
    return(.make_result(
      FALSE,
      message = "Could not convert AOI extent to polygon."
    ))
  }

  crs_assigned <- tryCatch(
    {
      terra::crs(aoi_poly) <- resolved_crs
      TRUE
    },
    error = function(e) FALSE
  )

  if (!isTRUE(crs_assigned)) {
    return(.make_result(
      FALSE,
      message = "`aoi_crs` is not recognized. Provide an EPSG code, PROJ string, or WKT string."
    ))
  }

  bbox <- c(
    xmin = unname(extent$xmin),
    ymin = unname(extent$ymin),
    xmax = unname(extent$xmax),
    ymax = unname(extent$ymax)
  )

  out <- .make_result(
    TRUE,
    aoi = aoi_poly,
    bbox = bbox,
    extent = extent,
    crs = terra::crs(aoi_poly),
    type = input_type
  )
  geom <- if (extent_only) NULL else .wri_aoi_geom(aoi, resolved_crs)
  attr(out, "geom") <- if (is.null(geom)) aoi_poly else geom
  # TRUE when "geom" is only the extent polygon (bbox, extent, raster, ...):
  # such AOIs crop but are never used to mask (SPEC section C).
  attr(out, "geom_is_extent") <- is.null(geom)
  out
}

#' Does a string look like a file path rather than a place name?
#'
#' Path separators or a known spatial-file extension. Used so a mistyped path
#' gives a "file not found" error instead of an online place lookup.
#' @keywords internal
#' @noRd
.wri_looks_like_path <- function(x) {
  grepl("[/\\\\]", x) ||
    grepl(
      "\\.(shp|gpkg|geojson|json|kml|kmz|gml|fgb|parquet|sqlite|gdb|zip|tif|tiff|nc|vrt|csv)$",
      x, ignore.case = TRUE
    )
}

#' Convert raster-package, sp and sf `bbox` AOIs to terra objects
#'
#' `Raster*` objects become a SpatRaster (terra::rast()), an `Extent` a
#' SpatExtent (no CRS), `Spatial*` objects a SpatVector (terra::vect()) and
#' an sf `bbox` the SpatVector of its rectangle with the bbox's CRS. The
#' raster, sp and sf packages are optional: each is only needed when such an
#' object is passed. Anything else is returned unchanged.
#' @return A terra object, or `aoi` unchanged. Errors with an actionable
#'   message when the needed package is not installed.
#' @keywords internal
#' @noRd
.wri_aoi_from_other_pkg <- function(aoi) {
  need <- function(pkg) {
    .wri_need(pkg, paste0("use a ", class(aoi)[1], " object as an area of interest"))
  }
  if (inherits(aoi, c("RasterLayer", "RasterStack", "RasterBrick"))) {
    need("raster")
    return(terra::rast(aoi))
  }
  if (inherits(aoi, "Extent")) {
    need("raster")
    return(terra::ext(aoi))
  }
  if (inherits(aoi, "Spatial")) {
    need("sp")
    return(terra::vect(aoi))
  }
  if (inherits(aoi, "bbox")) {
    need("sf")
    return(terra::vect(sf::st_as_sfc(aoi)))
  }
  aoi
}

#' The true geometry of a resolved AOI
#'
#' SpatVectors (including place names and vector files) keep their own
#' geometry; `sp` objects are converted; everything else (bbox, extent,
#' raster, proxies) has no geometry of its own (NULL: the caller falls back
#' to the extent polygon).
#' @param aoi The AOI after file/place/sf conversion.
#' @param crs Resolved CRS (assigned when the geometry has none).
#' @return A SpatVector, or NULL.
#' @keywords internal
#' @noRd
.wri_aoi_geom <- function(aoi, crs) {
  geom <- NULL
  if (inherits(aoi, "SpatVector")) {
    geom <- aoi
  } else if (inherits(aoi, "Spatial")) {
    geom <- tryCatch(terra::vect(aoi), error = function(e) NULL)
  }
  if (is.null(geom) || !nrow(geom)) return(NULL)
  if (!nzchar(terra::crs(geom))) terra::crs(geom) <- crs
  geom
}

#' Densify the straight edges of a small polygon in its own CRS
#'
#' A bbox drawn in lon/lat has straight edges in lon/lat; projecting only its
#' four corners to an equal-area CRS badly misplaces the edges. Inserting
#' vertices along each edge before projecting keeps the shape. Only applied
#' to simple polygons (<= 16 vertices), i.e. extent rectangles.
#' @keywords internal
#' @noRd
.wri_densify_rect <- function(v, n = 64L) {
  if (terra::geomtype(v) != "polygons") return(v)
  g <- terra::geom(v)
  if (nrow(g) > 16L || any(g[, "hole"] != 0)) return(v)
  key <- paste(g[, "geom"], g[, "part"])
  parts <- split(as.data.frame(g), factor(key, levels = unique(key)))
  t <- seq(0, 1, length.out = n + 1L)[-(n + 1L)]
  dense <- lapply(parts, function(p) {
    k <- nrow(p)
    if (k < 2L) return(p)
    seg <- lapply(seq_len(k - 1L), function(i) {
      data.frame(
        geom = p$geom[1], part = p$part[1],
        x = p$x[i] + t * (p$x[i + 1L] - p$x[i]),
        y = p$y[i] + t * (p$y[i + 1L] - p$y[i]),
        hole = 0
      )
    })
    rbind(do.call(rbind, seg), p[k, c("geom", "part", "x", "y", "hole")])
  })
  m <- as.matrix(do.call(rbind, dense)[, c("geom", "part", "x", "y", "hole")])
  out <- tryCatch(
    terra::vect(m, type = "polygons", crs = terra::crs(v)),
    error = function(e) NULL
  )
  if (is.null(out) || nrow(out) != nrow(v)) return(v)
  if (ncol(v)) terra::values(out) <- terra::values(v)
  out
}

#' Project an AOI geometry to the WRI grid CRS (EPSG:5070)
#'
#' Rectangles are densified first; coordinates that cannot be projected
#' (e.g. beyond the projection's domain) are dropped. Returns NULL when
#' nothing projects to finite coordinates.
#' @keywords internal
#' @noRd
.wri_project_to_grid <- function(geom) {
  if (terra::same.crs(geom, .wri_grid$crs)) return(geom)
  out <- tryCatch(
    suppressWarnings(terra::project(.wri_densify_rect(geom), .wri_grid$crs)),
    error = function(e) NULL
  )
  if (is.null(out) || !nrow(out)) return(NULL)
  e <- as.vector(terra::ext(out))
  if (!all(is.finite(e))) return(NULL)
  out
}

#' Resolve and prepare an AOI for WRI grid reads (once per request)
#'
#' @param aoi,aoi_crs As in get_layer().
#' @return NULL for a NULL aoi, otherwise a list:
#'   * `resolved`: the resolve_aoi() result (attributes as documented there)
#'   * `geom`: true geometry in its own CRS
#'   * `geom_grid`: geometry projected to EPSG:5070 (NULL if unprojectable)
#'   * `polygonal`: TRUE when the AOI has a real polygon geometry (masking
#'     applies); FALSE for points, lines and extent-only AOIs (bbox, extent,
#'     raster), which only crop
#'   * `bbox_lonlat`: c(xmin, ymin, xmax, ymax) in EPSG:4326 (0.1 checks)
#'   * `bbox_grid`: same in EPSG:5070, or NULL
#'   * `window`: SpatExtent of the AOI clipped to the grid, or NULL when the
#'     AOI misses the grid
#'   * `overlap`: check_extent_overlap() of bbox_grid against the grid
#'   * `wkt`: NULL; see .wri_aoi_wkt()
#'   Errors with the resolve_aoi() message when the AOI is invalid.
#' @keywords internal
#' @noRd
.wri_prepare_aoi <- function(aoi, aoi_crs = NULL) {
  if (is.null(aoi)) return(NULL)
  resolved <- resolve_aoi(aoi = aoi, aoi_crs = aoi_crs)
  if (!isTRUE(resolved)) stop(attr(resolved, "message"), call. = FALSE)

  geom <- attr(resolved, "geom")
  poly <- attr(resolved, "aoi")
  if (is.null(geom)) geom <- poly

  bbox_lonlat <- attr(resolved, "bbox")
  if (!terra::same.crs(attr(resolved, "crs"), "EPSG:4326")) {
    e <- tryCatch(
      as.vector(terra::ext(terra::project(.wri_densify_rect(poly), "EPSG:4326"))),
      error = function(err) rep(NA_real_, 4)
    )
    bbox_lonlat <- c(xmin = e[[1]], ymin = e[[3]], xmax = e[[2]], ymax = e[[4]])
  }

  geom_grid <- .wri_project_to_grid(geom)
  bbox_grid <- NULL
  window <- NULL
  overlap <- .make_result(
    FALSE,
    message = "Requested bbox does not overlap the layer extent.",
    status = "none"
  )
  if (!is.null(geom_grid)) {
    e <- terra::ext(geom_grid)
    bbox_grid <- c(xmin = e$xmin[[1]], ymin = e$ymin[[1]],
                   xmax = e$xmax[[1]], ymax = e$ymax[[1]])
    overlap <- .wri_check_grid_overlap(bbox_grid)
    if (!identical(attr(overlap, "status"), "none")) {
      window <- terra::intersect(e, .wri_grid_extent())
    }
  }

  list(
    resolved = resolved,
    geom = geom,
    geom_grid = geom_grid,
    # Only real polygon geometries mask; bbox / extent / raster AOIs crop.
    polygonal = !isTRUE(attr(resolved, "geom_is_extent")) &&
      identical(terra::geomtype(geom), "polygons"),
    bbox_lonlat = bbox_lonlat,
    bbox_grid = bbox_grid,
    window = window,
    overlap = overlap,
    wkt = NULL  # filled on demand by .wri_aoi_wkt() (only the cache needs it)
  )
}

#' WKT of a prepared AOI in EPSG:5070 (cache keys); "none" for no AOI
#' @keywords internal
#' @noRd
.wri_aoi_wkt <- function(aoi_prep) {
  if (is.null(aoi_prep)) return("none")
  if (!is.null(aoi_prep$wkt)) return(aoi_prep$wkt)
  if (is.null(aoi_prep$geom_grid)) return(NA_character_)
  paste(terra::geom(aoi_prep$geom_grid, wkt = TRUE), collapse = ";")
}
