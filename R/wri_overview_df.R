# =============================================================================
# Public: Data frame access (0.1 API, kept for backward compatibility)
# =============================================================================

#' Get the WRI STAC catalog as a data frame
#'
#' Returns a flattened data frame of all STAC items and their metadata, one
#' row per asset (Cloud-Optimized GeoTIFF). The columns mirror the raw STAC
#' properties (`wri_domain`, `wri_dimension`, `data_type`, ...), including
#' their known quirks; [wri_layers()] gives a cleaned, labelled table.
#'
#' Note that the `xmin`/`ymin`/`xmax`/`ymax` columns are the STAC item
#' bounding box in longitude/latitude, which is unreliable for this catalog
#' (it crosses the antimeridian); the true grid is the EPSG:5070 extent of
#' the rasters.
#'
#' @inheritParams wri_overview
#'
#' @return A data frame with one row per asset (COG/layer), with columns
#'   `id`, `collection`, `asset_name`, `asset_href`, `asset_type`, `datetime`,
#'   `proj_code`, `data_type`, `wri_domain`, `wri_dimension`, `is_hosted`,
#'   `xmin`, `ymin`, `xmax`, `ymax`.
#'
#' @examples
#' df <- wri_overview_df(fresh = FALSE)
#' head(df[, c("id", "wri_domain", "wri_dimension")])
#'
#' @family legacy
#' @export
wri_overview_df <- function(fresh = TRUE) {
  x <- wri_overview(fresh = fresh)
  x$wri_df
}
