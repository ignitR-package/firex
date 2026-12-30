# Figure 5 of the "spatial-objects-aoi" vignette: a polygon AOI with and
# without masking (firex >= 0.2). Needs the network (reads from KNB).
#   Rscript inst/figures/fig5_bbox_vs_polygon.R [output.png]
library(firex)

save_figure <- function(output_path = file.path(tempdir(), "fig5_spatial_aoi_extent.png")) {
  dir.create(dirname(output_path), recursive = TRUE, showWarnings = FALSE)

  shp <- system.file("demos/data/Eaton_Perimeter_20250121.shp", package = "firex")
  eaton <- terra::vect(shp)

  # mask = FALSE: every cell of the polygon's bounding box (firex 0.1).
  # mask = TRUE (default since 0.2): cells outside the perimeter are NA.
  unmasked <- get_layer("WRI_score", aoi = eaton, mask = FALSE)
  masked <- get_layer("WRI_score", aoi = eaton)
  both <- c(unmasked, masked)
  names(both) <- c("WRI_score", "WRI_score_masked")

  p <- wri_map_grid(
    both, aoi = eaton, ncol = 2, boundaries = "none",
    labels = c("mask = FALSE (bounding box)", "mask = TRUE (default)"),
    title = "Eaton Fire perimeter as the area of interest",
    subtitle = "Outline = fire perimeter",
    legend_title = "WRI score (0-100)"
  )
  ggplot2::ggsave(output_path, p, width = 9, height = 4.6, dpi = 120, bg = "white")
  invisible(output_path)
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L) {
  stop("Supply at most one output path.", call. = FALSE)
}
output_path <- if (length(args) == 1L) args[[1]] else file.path(tempdir(), "fig5_spatial_aoi_extent.png")
message("Saved figure to: ", save_figure(output_path))
