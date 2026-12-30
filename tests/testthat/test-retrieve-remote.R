# Remote retrieval against the real KNB COGs (module C). Opt-in:
# FIREX_RUN_REMOTE_TESTS=true. Generous time limits catch gross performance
# regressions (each read takes seconds on a normal connection).

test_that("native read of a small polygon AOI is masked and in range", {
  skip_if_not_remote()
  aoi <- wri_point(-121.6, 39.7, buffer_km = 10)  # near Paradise, CA
  t <- system.time(r <- get_layer("WRI_score", aoi = aoi))[["elapsed"]]
  expect_s4_class(r, "SpatRaster")
  expect_equal(names(r), "WRI_score")
  expect_equal(terra::res(r), c(90, 90))
  expect_true(terra::same.crs(r, "EPSG:5070"))
  v <- terra::values(r)[, 1]
  expect_gt(sum(!is.na(v)), 20000)          # ~ 31,000 cells in a 10 km circle
  expect_true(all(v >= 0 & v <= 100, na.rm = TRUE))
  # corners of the bbox are outside the circle -> masked
  expect_true(is.na(v[1]) && is.na(v[length(v)]))
  expect_lt(t, 60)
})

test_that("res = 'auto' reads the whole West quickly from a healthy overview", {
  skip_if_not_remote()
  t <- system.time(w <- get_layer("WRI_score", res = "auto"))[["elapsed"]]
  expect_equal(terra::res(w), c(2880, 2880))
  expect_lte(terra::ncell(w), getOption("firex.max_cells", 4e6))
  v <- terra::values(w)[, 1]
  expect_gt(sum(!is.na(v)), 5e5)
  expect_true(all(v >= 0 & v <= 100, na.rm = TRUE))
  expect_lt(t, 60)
})

test_that("wri_get stacks a healthy and an eroded layer on one grid", {
  skip_if_not_remote()
  aoi <- c(-122.2, 39.4, -121.2, 40.2)
  r <- wri_get(c("water_domain_score", "air_quality_domain_score"),
               aoi = aoi, aoi_crs = 4326, res = 1000, quiet = TRUE)
  expect_equal(names(r), c("water_domain_score", "air_quality_domain_score"))
  expect_equal(terra::res(r), c(1000, 1000))
  v <- terra::values(r)
  expect_true(all(colSums(!is.na(v)) > 1000))
  expect_true(all(v >= 0 & v <= 100, na.rm = TRUE))
})

test_that("eroded layers over budget fall back to an overview with a warning", {
  skip_if_not_remote()
  withr::local_options(firex.max_read_cells = 5e7)
  expect_warning(
    r <- get_layer("air_quality_domain_score", res = "auto"),
    "NaN erosion"
  )
  expect_equal(terra::res(r), c(2880, 2880))
  expect_gt(sum(!is.na(terra::values(r))), 0)
})

test_that("place-name AOIs work end to end", {
  skip_if_not_remote()
  r <- get_layer("species_domain_score", aoi = "Butte County, CA", res = "auto")
  expect_equal(names(r), "species_domain_score")
  expect_gt(sum(!is.na(terra::values(r))), 1000)
})
