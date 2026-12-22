#' Check whether a bounding box falls within a layer extent
#'
#' Checks whether a requested bounding box is fully contained within the
#' extent of a layer bounding box. Both boxes must be in the same CRS. firex
#' checks WRI layers against the true grid extent in EPSG:5070 (the STAC item
#' bbox in lon/lat is unreliable because the grid crosses the antimeridian).
#'
#' @param bbox Numeric vector in the form \code{c(xmin, ymin, xmax, ymax)}.
#' @param layer_bbox Numeric vector in the form
#'   \code{c(xmin, ymin, xmax, ymax)} describing the layer extent in the same
#'   CRS as \code{bbox}.
#'
#' @return A length-1 logical. Returns \code{TRUE} when \code{bbox} is fully
#'   contained within the requested layer extent and \code{FALSE} otherwise.
#'   The return value carries \code{"status"}, \code{"message"}, and
#'   \code{"bbox"} attributes that can be inspected later.
#'
#' @details Overlap outcomes:
#' \itemize{
#' \item Full overlap - returns \code{TRUE}
#' \item Partial overlap - returns \code{FALSE} with a message describing
#'   which side of the layer extent the bbox exceeds
#' \item No overlap - returns \code{FALSE} with a message that the bbox does
#'   not overlap the layer extent
#' }
#'
#' @keywords internal
check_extent_overlap <- function(bbox, layer_bbox) {
  for (arg in c("bbox", "layer_bbox")) {
    v <- get(arg)
    if (!is.numeric(v) || length(v) != 4L || anyNA(v)) {
      stop("`", arg, "` must be four non-missing numbers: ",
           "c(xmin, ymin, xmax, ymax).", call. = FALSE)
    }
  }

  is_within_extent <- bbox[1] >= layer_bbox[1] &&
    bbox[2] >= layer_bbox[2] &&
    bbox[3] <= layer_bbox[3] &&
    bbox[4] <= layer_bbox[4]

  if (is_within_extent) {
    return(.make_result(TRUE, status = "inside", bbox = bbox))
  }

  has_overlap <- bbox[1] < layer_bbox[3] &&
    bbox[3] > layer_bbox[1] &&
    bbox[2] < layer_bbox[4] &&
    bbox[4] > layer_bbox[2]

  if (has_overlap) {
    outside_sides <- c(
      west  = unname(bbox[1] < layer_bbox[1]),
      south = unname(bbox[2] < layer_bbox[2]),
      east  = unname(bbox[3] > layer_bbox[3]),
      north = unname(bbox[4] > layer_bbox[4])
    )

    side_labels <- c(
      west = "west (left)",
      south = "south (bottom)",
      east = "east (right)",
      north = "north (top)"
    )

    side_text <- paste(side_labels[names(outside_sides)[outside_sides]], collapse = ", ")

    return(.make_result(
      FALSE,
      message = paste0("Requested bbox extends outside the layer extent to the ", side_text, "."),
      status = "partial",
      bbox = bbox
    ))
  }

  .make_result(
    FALSE,
    message = "Requested bbox does not overlap the layer extent.",
    status = "none",
    bbox = bbox
  )
}

#' The WRI grid extent (EPSG:5070) as a SpatExtent
#' @keywords internal
#' @noRd
.wri_grid_extent <- function() {
  terra::ext(.wri_grid$xmin, .wri_grid$xmax, .wri_grid$ymin, .wri_grid$ymax)
}

#' The WRI grid extent as c(xmin, ymin, xmax, ymax) in EPSG:5070
#' @keywords internal
#' @noRd
.wri_grid_bbox <- function() {
  c(xmin = .wri_grid$xmin, ymin = .wri_grid$ymin,
    xmax = .wri_grid$xmax, ymax = .wri_grid$ymax)
}

#' Check an EPSG:5070 bbox against the true WRI grid extent
#'
#' Same statuses and messages as check_extent_overlap().
#' @param bbox_grid c(xmin, ymin, xmax, ymax) in EPSG:5070.
#' @keywords internal
#' @noRd
.wri_check_grid_overlap <- function(bbox_grid) {
  check_extent_overlap(bbox_grid, .wri_grid_bbox())
}

#' Act on an overlap result: nothing, a warning (partial) or an error (none)
#' @param hint Optional sentence appended to the error (no-overlap) message.
#' @keywords internal
#' @noRd
.wri_handle_overlap <- function(overlap, hint = NULL) {
  if (isTRUE(overlap)) return(invisible(TRUE))
  msg <- attr(overlap, "message")
  if (identical(attr(overlap, "status"), "partial")) {
    warning(msg, call. = FALSE)
    return(invisible(FALSE))
  }
  stop(msg, if (!is.null(hint)) paste0(" ", hint), call. = FALSE)
}
