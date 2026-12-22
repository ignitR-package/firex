#' Query STAC items flexibly by any property
#'
#' Keeps the STAC items whose `properties` match every filter. A filter value
#' may be a vector, in which case an item matches if its property equals any
#' of the values. For a friendlier, labelled interface see [wri_layers()].
#'
#' @param items List of STAC items, e.g. `wri_overview()$data$items` or the
#'   `features` of a STAC API search result.
#' @param ... Named property-value pairs to filter by, e.g.
#'   `wri_domain = "water"` or `wri_dimension = c("status", "resistance")`.
#' @return The filtered list of items (same structure as `items`).
#' @examples
#' items <- list(
#'   list(properties = list(wri_domain = "water", data_type = "status")),
#'   list(properties = list(wri_domain = "land", data_type = "status"))
#' )
#' query_stac_flexible(items, wri_domain = "water", data_type = "status")
#' query_stac_flexible(items, wri_domain = c("water", "land"))
#' @family legacy
#' @export
query_stac_flexible <- function(items, ...) {
  filters <- list(...)
  if (length(filters) && (is.null(names(filters)) || any(!nzchar(names(filters))))) {
    stop("Every filter in `...` must be named, e.g. wri_domain = \"water\".",
         call. = FALSE)
  }
  Filter(function(x) {
    # Items from wri_overview()$data$items wrap the STAC item in `$item`.
    props <- x$properties %||% x$item$properties
    all(vapply(names(filters), function(prop) {
      val <- props[[prop]]
      !is.null(val) && length(val) > 0 &&
        any(as.character(unlist(val)) %in% as.character(filters[[prop]]))
    }, logical(1)))
  }, items)
}
