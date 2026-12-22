#' Resolve an area-of-interest CRS
#'
#' Validates a supplied CRS and checks whether an area-of-interest object already
#' carries one.
#'
#' @param aoi Area of interest to inspect for an existing CRS.
#' @param aoi_crs Optional character or integer CRS specification, such as
#'   `"EPSG:4326"` or `4326`.
#'
#' @return A length-1 logical with the resolved CRS stored in the `"crs"`
#'   attribute on success, or a validation message stored in `"message"` on
#'   failure.
#' @keywords internal
resolve_aoi_crs <- function(aoi, aoi_crs = NULL) {

  if (!is.null(aoi_crs)) {

    if (is.numeric(aoi_crs)) {
      aoi_crs <- paste0("EPSG:", as.integer(aoi_crs))
    }

    if (is.character(aoi_crs) && length(aoi_crs) == 1L && grepl("^[0-9]+$", aoi_crs)) {
      aoi_crs <- paste0("EPSG:", aoi_crs)
    }

    crs_valid <- tryCatch(
      terra::crs(aoi_crs, describe = TRUE),
      error = function(e) NULL
    )

    if (is.null(crs_valid) || all(is.na(crs_valid))) {
      return(.make_result(
        FALSE,
        message = "`aoi_crs` is not recognized. Provide an EPSG code, PROJ string, or WKT string."
      ))
    }
  }

  # Numeric bboxes, matrices and extents never carry a CRS. Do not ask
  # terra::crs() about them: with the raster package loaded it returns NA
  # (raster registers a crs() method for ANY), which must not count as a CRS.
  object_crs <- if (is.numeric(aoi) || is.matrix(aoi) ||
                    inherits(aoi, "SpatExtent")) {
    ""
  } else {
    tryCatch(terra::crs(aoi), error = function(e) "")
  }

  # Successfully found CRS? Only a non-empty character string counts (an sp
  # `CRS` object or NA from another package's method does not).
  has_object_crs <- is.character(object_crs) && length(object_crs) == 1L &&
    !is.na(object_crs) && nzchar(object_crs)

  if (has_object_crs && !is.null(aoi_crs)) {
    return(.make_result(
      FALSE,
      message = "`aoi` already has a CRS. Do not also supply `aoi_crs`."
    ))
  }

  if (has_object_crs) {
    return(.make_result(TRUE, crs = object_crs))
  }

  if (!is.null(aoi_crs)) {
    return(.make_result(TRUE, crs = aoi_crs))
  }

  .make_result(
    FALSE,
    message = "`aoi` has no CRS. Supply `aoi_crs` or attach a CRS to `aoi`."
  )
}
