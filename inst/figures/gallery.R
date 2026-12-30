# Rebuild the README / pkgdown gallery from live WRI data.
#
# Usage (from the package root, needs network access to KNB):
#   Rscript inst/figures/gallery.R [output_dir]
# Writes PNGs to `output_dir` (default: a folder inside tempdir()). Copy the
# results to man/figures/ to refresh the README gallery. At 120 dpi every
# PNG stays under ~250 KB.

args <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(args) >= 1) args[[1]] else file.path(tempdir(), "firex-gallery")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

if (requireNamespace("pkgload", quietly = TRUE) && file.exists("DESCRIPTION")) {
  pkgload::load_all(quiet = TRUE)
} else {
  library(firex)
}

save_png <- function(plot, file, width, height, dpi = 120) {
  path <- file.path(out_dir, file)
  ggplot2::ggsave(path, plot, width = width, height = height, dpi = dpi,
                  device = grDevices::png, bg = "white")
  message("wrote ", path)
  invisible(path)
}

timed <- function(label, expr) {
  t0 <- Sys.time()
  val <- force(expr)
  message(sprintf("%-28s %5.1f s", label, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  val
}

# 1. The whole index, whole West ------------------------------------------------
p <- timed("west map", wri_map("WRI_score"))
save_png(p, "gallery-west.png", 7.5, 6.75)

# 2. One county, native 90 m -----------------------------------------------------
p <- timed("county map", wri_map("WRI_score", aoi = "Butte County, CA"))
save_png(p, "gallery-county.png", 6, 5.5, dpi = 115)

# 3. All eight domains for one place ---------------------------------------------
p <- timed("domain grid", wri_map_domains("Sonoma County, CA"))
save_png(p, "gallery-domains.png", 6.5, 7.6, dpi = 115)

# 4. Place report card -----------------------------------------------------------
prof <- timed("profile", wri_profile("Butte County, CA", quiet = TRUE))
print(prof)
save_png(plot(prof), "gallery-profile.png", 8, 6)
save_png(wri_plot_scorecard(prof), "gallery-scorecard.png", 8, 5.5)

# 5. Compare places ----------------------------------------------------------------
cmp <- timed("compare", wri_compare(c("Butte County, CA", "Boulder County, CO",
                                      "Missoula County, MT"), quiet = TRUE))
save_png(plot(cmp), "gallery-compare.png", 8, 6)

# 6. Compared with the West ---------------------------------------------------------
p <- timed("relative map", wri_map("water_domain_score", aoi = "Colorado", relative = TRUE))
save_png(p, "gallery-relative.png", 8, 6.5)

# 7. Bivariate ------------------------------------------------------------------------
x <- timed("bivariate fetch", wri_get(c("natural_habitats_status", "natural_habitats_resilience"),
                                      aoi = "Shasta County, CA", res = 270, quiet = TRUE))
p <- wri_map_bivariate(x[[1]], x[[2]], aoi = "Shasta County, CA")
save_png(p, "gallery-bivariate.png", 9, 5.2) # height fits the map's aspect

# 8. Distribution and correlation -------------------------------------------------------
d <- timed("domain stack", wri_get(c("air_quality_domain_score", "communities_domain_score",
                                     "infrastructure_domain_score", "livelihoods_domain_score",
                                     "natural_habitats_domain_score", "water_domain_score"),
                                   aoi = "Sonoma County, CA", res = 270, quiet = TRUE))
save_png(wri_plot_distribution(d), "gallery-distribution.png", 9, 6)
save_png(plot(wri_correlation(d)), "gallery-correlation.png", 7, 6)

# 9. Classified: fifths of the West-wide distribution -----------------------------------------
p <- timed("classified map", wri_map("WRI_score", aoi = "Montana", classify = TRUE))
save_png(p, "gallery-classified.png", 8, 6)

# 10. Structure of the index -------------------------------------------------------------------
save_png(wri_plot_structure(), "gallery-structure.png", 8, 8)

message("done: ", out_dir)
