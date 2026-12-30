# Input validation -------------------------------------------------------------

# fresh = FALSE reuses the catalog cached for the session (0.2.0 behaviour;
# in 0.1.0 it was reserved and raised an error).
test_that("wri_overview(fresh = FALSE) reuses the session cache", {
  first <- wri_overview(fresh = TRUE)
  cached <- wri_overview(fresh = FALSE)
  expect_s3_class(cached, "wri_overview")
  expect_named(cached, c("path", "built_at", "data", "wri_df"))
  expect_identical(cached$built_at, first$built_at)
  expect_identical(cached$wri_df, first$wri_df)
  expect_error(wri_overview(fresh = NA), "`fresh` must be TRUE or FALSE.", fixed = TRUE)
})

# Result shape -----------------------------------------------------------------

# wri_overview() should return its custom summary object.
test_that("wri_overview returns a wri_overview object", {
  result <- wri_overview()
  expect_s3_class(result, "wri_overview")
})

# The overview object should expose the catalog path, timestamp, and data.
test_that("wri_overview returns expected fields", {
  result <- wri_overview()
  expect_named(result, c("path", "built_at", "data", "wri_df"))
})

# built_at should be a usable timestamp, not a character string.
test_that("wri_overview built_at is a valid POSIXct timestamp", {
  result <- wri_overview()
  expect_s3_class(result$built_at, "POSIXct")
})

# The flattened catalog should be available on the overview object.
test_that("wri_overview wri_df is a data frame", {
  result <- wri_overview()
  expect_s3_class(result$wri_df, "data.frame")
})

# The data-frame helper should preserve columns used by downstream functions.
test_that("wri_overview_df returns required layer columns", {
  result <- wri_overview_df()

  expect_s3_class(result, "data.frame")
  expect_true(all(c("id", "asset_href", "xmin", "ymin", "xmax", "ymax") %in% names(result)))
})

# The bundled STAC catalog should discover at least one layer.
test_that("wri_overview wri_df has rows", {
  result <- wri_overview()
  expect_gt(nrow(result$wri_df), 0)
})

# Catalog path -----------------------------------------------------------------

# The resolved root catalog path should point to an existing file.
test_that("wri_overview path points to an existing file", {
  result <- wri_overview()
  expect_true(file.exists(result$path))
})
