# 0.2: overlap checks against the true EPSG:5070 grid extent (module C).

test_that("check_extent_overlap validates its inputs", {
  expect_error(check_extent_overlap(c(1, 2, 3), c(0, 0, 1, 1)), "`bbox` must be four")
  expect_error(check_extent_overlap(c(1, 2, 3, NA), c(0, 0, 1, 1)), "`bbox` must be four")
  expect_error(check_extent_overlap(c(0, 0, 1, 1), "x"), "`layer_bbox` must be four")
})

test_that("grid overlap uses the measured EPSG:5070 extent", {
  g <- .wri_grid_bbox()
  expect_equal(unname(g), c(.wri_grid$xmin, .wri_grid$ymin, .wri_grid$xmax, .wri_grid$ymax))
  expect_equal(.wri_grid$xmax - .wri_grid$xmin, .wri_grid$ncol * .wri_grid$res,
               tolerance = 1e-6)

  inside <- .wri_check_grid_overlap(c(-2.2e6, 2e6, -2.1e6, 2.1e6))
  expect_true(isTRUE(inside))

  north <- .wri_check_grid_overlap(c(-2.2e6, 6.1e6, -2.1e6, 6.3e6))
  expect_equal(attr(north, "status"), "partial")
  expect_match(attr(north, "message"), "north")

  none <- .wri_check_grid_overlap(c(0, 0, 1e5, 1e5))
  expect_equal(attr(none, "status"), "none")
  expect_match(attr(none, "message"), "does not overlap")
})

test_that(".wri_handle_overlap warns for partial and stops for none", {
  expect_true(.wri_handle_overlap(.wri_check_grid_overlap(c(-2.2e6, 2e6, -2.1e6, 2.1e6))))
  expect_warning(
    .wri_handle_overlap(.wri_check_grid_overlap(c(-2.2e6, 6.1e6, -2.1e6, 6.3e6))),
    "outside the layer extent"
  )
  expect_error(
    .wri_handle_overlap(.wri_check_grid_overlap(c(0, 0, 1e5, 1e5)), hint = "Try again."),
    "does not overlap the layer extent. Try again.", fixed = TRUE
  )
})
