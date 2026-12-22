# Regression tests for the static-viz review findings (#14-#20).

raster_layer_data <- function(p) {
  i <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomRaster"),
                    logical(1)))[1]
  ggplot2::layer_data(p, i)
}

fill_scale <- function(p) {
  ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")
}

test_that("#14 DESCRIPTION requires a ggplot2 that firex can draw with", {
  imports <- utils::packageDescription("firex", fields = "Imports")
  expect_match(gsub("\\s+", " ", imports), "ggplot2 \\(>= 3\\.5\\.0\\)")
})

test_that("#14 .wri_signed() keeps NA breaks NA instead of failing", {
  expect_identical(.wri_signed(c(NA, -5, 0, 5, NA), 100),
                   c(NA, "-5", "0", "+5", NA))
  expect_identical(.wri_signed(c(NA, -0.05, 0.05), 1),
                   c(NA, "-0.05", "+0.05"))
  expect_identical(.wri_signed(c(NA_real_, NA_real_), 100),
                   c(NA_character_, NA_character_))
  # small spans keep one decimal, NA-safe
  expect_identical(.wri_signed(c(-2.5, NA, 2.5), 100), c("-2.5", NA, "+2.5"))
})

test_that("#15 numeric classify breaks get open end classes, not NA", {
  r <- fake_wri_raster("WRI_score")
  cl <- .wri_classes(c(10, 40, 50, 80, 95, NA), c(40, 60, 80), c(0, 100))
  expect_identical(levels(cl), c("Below 40", "40\u201360", "60\u201380",
                                 "Above 80"))
  expect_identical(as.character(cl),
                   c("Below 40", "40\u201360", "40\u201360", "60\u201380",
                     "Above 80", NA))
  expect_identical(attr(cl, "scheme"), "breaks")
  # values inside the breaks only: no end classes added
  cl2 <- .wri_classes(c(45, 70), c(40, 60, 80), c(0, 100))
  expect_identical(levels(cl2), c("40\u201360", "60\u201380"))

  p <- wri_map(r, boundaries = "none", classify = c(40, 60, 80))
  ld <- raster_layer_data(p)
  # every data cell is classed (NA rows are only grid anchors)
  expect_equal(sum(!is.na(ld$fill) & ld$fill != "transparent"),
               sum(!is.na(terra::values(r, mat = FALSE))))
  expect_true(all(c("Below 40", "Above 80") %in% fill_scale(p)$get_breaks()))
})

test_that("#16 diverging absolute maps are centred on the West median", {
  r <- fake_wri_raster("WRI_score")
  terra::values(r) <- 60 + terra::values(r) / 4 # 60-85, like real scores
  west <- .wri_viz_west_median("WRI_score")
  skip_if(!is.finite(west) || west <= 60 || west >= 85)
  p <- wri_map(r, boundaries = "none", palette = "diverging")
  sc <- fill_scale(p)
  cols <- sc$map(c(60, west, 85))
  rgbm <- grDevices::col2rgb(cols)
  expect_gt(rgbm["red", 1], rgbm["blue", 1])  # low end red
  expect_lt(rgbm["red", 3], rgbm["blue", 3])  # high end blue
  expect_identical(toupper(cols[2]),
                   toupper(wri_palette("diverging")[5])) # neutral gray
  expect_match(p$labels$subtitle, "West-wide median")

  # unknown layer: gray at the middle of the colour range
  u <- r
  names(u) <- "my_layer"
  pu <- wri_map(u, boundaries = "none", palette = "diverging")
  lims <- fill_scale(pu)$get_limits()
  expect_identical(toupper(fill_scale(pu)$map(mean(lims))),
                   toupper(wri_palette("diverging")[5]))

  # wri_map_grid(): one layer -> its West median; several -> mid-range
  g1 <- wri_map_grid(r, boundaries = "none", palette = "diverging")
  expect_identical(toupper(fill_scale(g1)$map(west)),
                   toupper(wri_palette("diverging")[5]))
  r2 <- fake_wri_raster(c("water_domain_score", "WRI_score"))
  g2 <- wri_map_grid(r2, boundaries = "none", palette = "diverging")
  sc2 <- fill_scale(g2)
  lims2 <- sc2$get_limits()
  expect_identical(toupper(sc2$map(mean(lims2))),
                   toupper(wri_palette("diverging")[5]))
  ends <- grDevices::col2rgb(sc2$map(lims2))
  expect_gt(ends["red", 1], ends["blue", 1])
  expect_lt(ends["red", 2], ends["blue", 2])
})

test_that("#17 wri_map_grid subtitle matches the palette direction", {
  r <- fake_wri_raster(c("water_domain_score", "WRI_score"))
  for (pal in c("viridis", "mako", "inferno")) {
    p <- wri_map_grid(r, boundaries = "none", palette = pal)
    expect_match(p$labels$subtitle, "lighter = more resilient")
    expect_false(grepl("darker", p$labels$subtitle))
  }
  p <- wri_map_grid(r, boundaries = "none")
  expect_match(p$labels$subtitle, "darker = more resilient")
  p <- wri_map_grid(r, boundaries = "none", palette = "viridis",
                    shared_scale = FALSE)
  expect_match(p$labels$subtitle, "lighter = more resilient")
  p <- wri_map_grid(r, boundaries = "none", palette = "diverging")
  expect_match(p$labels$subtitle, "red = lower, blue = higher")
})

test_that("#18 a layer without data keeps its (empty) panel, with a message", {
  r <- fake_wri_raster(c("water_domain_score", "species_domain_score",
                         "WRI_score"))
  e <- r[[2]]
  terra::values(e) <- NA
  r <- c(r[[1]], e, r[[3]])
  names(r) <- c("water_domain_score", "species_domain_score", "WRI_score")
  expect_message(
    p <- wri_map_grid(r, boundaries = "none"),
    "species_domain_score"
  )
  b <- ggplot2::ggplot_build(p)
  expect_equal(nrow(b$layout$layout), 3L)
  expect_true(any(grepl("Species\nno data in this area",
                        as.character(b$layout$layout$panel), fixed = TRUE)))
  expect_identical(p$labels$title, "3 WRI layers side by side")
})

test_that("#19 constant layers get distinct legend labels", {
  expect_equal(.wri_nice_limits(c(0, 0), bound = c(0, 1)), c(0, 0.03))
  expect_equal(.wri_nice_limits(c(70, 70), bound = c(0, 100)), c(67, 73))
  expect_equal(.wri_nice_limits(c(0, 0)), c(-0.03, 0.03))

  r0 <- fake_wri_raster("water_status")
  terra::values(r0) <- 0
  sc <- fill_scale(wri_map(r0, boundaries = "none"))
  labs <- sc$get_labels()
  labs <- labs[!is.na(labs)]
  expect_gt(length(labs), 1L)
  expect_false(anyDuplicated(labs) > 0)

  # relative map where every cell equals the West-wide median
  west <- .wri_viz_west_median("WRI_score")
  skip_if(!is.finite(west))
  rr <- fake_wri_raster("WRI_score")
  terra::values(rr) <- west
  sc <- fill_scale(wri_map(rr, boundaries = "none", relative = TRUE))
  expect_gte(diff(sc$get_limits()), 2)
  labs <- sc$get_labels()
  labs <- labs[!is.na(labs)]
  expect_false(anyDuplicated(labs) > 0)
})

test_that("#20 max_cells below the 10,000-cell floor is rejected", {
  r <- fake_wri_raster("WRI_score")
  expect_error(wri_map(r, max_cells = 500), "10000")
  expect_error(wri_map_grid(r, max_cells = 9999), "10000")
  expect_error(wri_map_bivariate(r, r, max_cells = 100), "10000")
  big <- fake_wri_raster("WRI_score", nrow = 200, ncol = 200)
  p <- wri_map(big, boundaries = "none", max_cells = 1e4)
  ld <- raster_layer_data(p)
  expect_lte(nrow(ld), 1e4 + 400) # plus a few NA grid anchors at most
})

test_that("#20 the map floor does not leak into wri_plot_distribution()", {
  r <- fake_wri_raster("WRI_score")
  # maps-only wording is gone from the shared checker
  expect_error(wri_map(r, max_cells = 500),
               "^`max_cells` must be a single number >= 10000\\.$")
  # the distribution plot keeps its old floor of 100
  expect_s3_class(wri_plot_distribution(r, show_west = FALSE,
                                        max_cells = 5000), "ggplot")
  expect_error(wri_plot_distribution(r, show_west = FALSE, max_cells = 50),
               ">= 100\\.")
})
