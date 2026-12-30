# =============================================================================
# Public: Catalog access (0.1 API, kept for backward compatibility)
# =============================================================================

#' Read the WRI STAC catalog
#'
#' Reads the STAC catalog bundled with firex and returns a `wri_overview`
#' object holding the raw STAC tree and a flattened table of its items. Most
#' users will find [wri_layers()] friendlier; `wri_overview()` is the
#' low-level view of the STAC metadata.
#'
#' The parsed catalog is cached for the session, so repeated calls with
#' `fresh = FALSE` are instant.
#'
#' @param fresh Logical. If `TRUE` (default), re-reads the catalog from disk
#'   (and refreshes the session cache). If `FALSE`, reuses the catalog
#'   already read in this session, reading it only the first time.
#'
#' @return An object of class `wri_overview`: a list with elements `path`
#'   (catalog file), `built_at` (when the catalog was read), `data` (the STAC
#'   tree: `catalog_path`, `catalog`, `collections`, `items`) and `wri_df`
#'   (one row per item asset; see [wri_overview_df()]).
#'
#' @examples
#' ov <- wri_overview(fresh = FALSE)
#' ov
#' nrow(ov$wri_df)
#'
#' @family legacy
#' @export
wri_overview <- function(fresh = TRUE) {
  if (!is.logical(fresh) || length(fresh) != 1L || is.na(fresh)) {
    stop("`fresh` must be TRUE or FALSE.", call. = FALSE)
  }
  data <- .wri_stac_tree(refresh = fresh)
  wri_df <- .wri_stac_items(refresh = FALSE)

  structure(
    list(
      path = data$catalog_path,
      built_at = .wri_env$stac_built_at %||% Sys.time(),
      data = data,
      wri_df = wri_df
    ),
    class = "wri_overview"
  )
}
