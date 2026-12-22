# Opt-in cache (module C). Every test points the cache at a temporary folder.

skip_if_not_installed("terra")

local_cache_dir <- function(env = parent.frame()) {
  dir <- file.path(withr::local_tempdir(.local_envir = env), "cache")
  withr::local_options(firex.cache_dir = dir, .local_envir = env)
  dir
}

small_raster <- function(id = "WRI_score") {
  r <- terra::rast(nrows = 4, ncols = 5, xmin = -2200000, xmax = -2199550,
                   ymin = 1950000, ymax = 1950360, crs = "EPSG:5070")
  terra::values(r) <- c(seq_len(19) * 3.5, NA)
  names(r) <- id
  r
}

test_that("wri_cache_dir defaults to R_user_dir and honours firex.cache_dir", {
  withr::local_options(firex.cache_dir = NULL)
  expect_equal(
    wri_cache_dir(),
    normalizePath(tools::R_user_dir("firex", "cache"), winslash = "/", mustWork = FALSE)
  )
  dir <- local_cache_dir()
  expect_equal(wri_cache_dir(), normalizePath(dir, winslash = "/", mustWork = FALSE))
  expect_false(dir.exists(dir))  # nothing is created until something is cached
})

test_that("cache keys are stable md5 digests of every field", {
  f <- list(id = "WRI_score", url = "https://x/WRI_score.tif", aoi = "POLYGON ((0 0))",
            res_m = 2880, mask = TRUE, source_level = 4L)
  k <- .wri_cache_key(f)
  expect_match(k, "^[0-9a-f]{32}$")
  expect_identical(.wri_cache_key(f), k)

  # same text, hashed independently -> same key (stable across sessions)
  tmp <- tempfile()
  writeLines(c(paste0("cache_version=", .wri_cache_version),
               "id=WRI_score", "url=https://x/WRI_score.tif", "aoi=POLYGON ((0 0))",
               "res_m=2880", "mask=TRUE", "source_level=4"), tmp)
  expect_identical(k, unname(tools::md5sum(tmp)))

  expect_identical(.wri_cache_key(utils::modifyList(f, list(res_m = 2880L))), k)
  for (change in list(list(res_m = 1440), list(mask = FALSE), list(aoi = "none"),
                      list(id = "water_status"), list(source_level = NA))) {
    expect_false(identical(.wri_cache_key(utils::modifyList(f, change)), k),
                 info = names(change))
  }
})

test_that("cached rasters round-trip with their metadata", {
  dir <- local_cache_dir()
  r <- small_raster()
  key <- .wri_cache_key(list(id = "WRI_score", res_m = 90))
  expect_null(.wri_cache_get("WRI_score", key))

  out <- .wri_cache_put(r, "WRI_score", key, meta = list(res_m = 90, masked = TRUE,
                                                         aoi = "custom"))
  expect_equal(names(out), "WRI_score")
  expect_equal(terra::values(out), terra::values(r), tolerance = 1e-6)
  expect_true(file.exists(file.path(dir, paste0("WRI_score__", key, ".tif"))))
  expect_true(file.exists(file.path(dir, paste0("WRI_score__", key, ".dcf"))))

  back <- .wri_cache_get("WRI_score", key)
  expect_s4_class(back, "SpatRaster")
  expect_equal(terra::values(back), terra::values(r), tolerance = 1e-6)
  expect_message(.wri_cache_get("WRI_score", key, quiet = FALSE), "cached copy")

  listing <- wri_cache_list()
  expect_equal(nrow(listing), 1L)
  expect_named(listing, c("id", "res_m", "masked", "aoi", "size_mb", "created", "file"))
  expect_equal(listing$id, "WRI_score")
  expect_equal(listing$res_m, 90)
  expect_true(listing$masked)
  expect_equal(listing$aoi, "custom area")
})

test_that("a corrupt cache file is dropped, not returned", {
  dir <- local_cache_dir()
  dir.create(dir, recursive = TRUE)
  bad <- file.path(dir, "WRI_score__0123456789abcdef0123456789abcdef.tif")
  writeLines("not a tiff", bad)
  expect_null(.wri_cache_get("WRI_score", "0123456789abcdef0123456789abcdef"))
  expect_false(file.exists(bad))
})

test_that("wri_cache_list and wri_cache_clear work on an empty cache", {
  local_cache_dir()
  expect_equal(nrow(wri_cache_list()), 0L)
  expect_message(res <- wri_cache_clear(ask = FALSE), "Nothing to delete")
  expect_length(res, 0)
})

test_that("wri_cache_clear removes all files or only the requested layers", {
  dir <- local_cache_dir()
  .wri_cache_put(small_raster("WRI_score"), "WRI_score", .wri_cache_key(list(a = 1)))
  .wri_cache_put(small_raster("water_status"), "water_status", .wri_cache_key(list(a = 2)))
  expect_equal(nrow(wri_cache_list()), 2L)

  expect_message(gone <- wri_cache_clear(ask = FALSE, ids = "water_status"), "Deleted 1")
  expect_length(gone, 1)
  expect_equal(wri_cache_list()$id, "WRI_score")

  expect_message(wri_cache_clear(ask = FALSE), "Deleted 1")
  expect_equal(nrow(wri_cache_list()), 0L)
  expect_length(list.files(dir), 0)
})

test_that("cache write failures only warn and return the raster", {
  # A folder inside a regular file can never be created, on any OS (an
  # absolute "/nonexistent" path is creatable on Windows, as C:\\...).
  blocker <- withr::local_tempfile()
  writeLines("not a directory", blocker)
  testthat::local_mocked_bindings(
    wri_cache_dir = function() file.path(blocker, "firex-cache"),
    .package = "firex"
  )
  r <- small_raster()
  expect_warning(out <- .wri_cache_put(r, "WRI_score", "abc"), "Could not write")
  expect_identical(out, r)
})

# Integration with get_layer() -------------------------------------------------

test_that("get_layer(cache = TRUE) reuses results; cache = FALSE writes nothing", {
  dir <- local_cache_dir()
  opened <- 0L
  window <- terra::rast(nrows = 64, ncols = 64,
                        xmin = .wri_grid$xmin + 33536 * 90,
                        xmax = .wri_grid$xmin + (33536 + 64) * 90,
                        ymin = .wri_grid$ymax - (40448 + 64) * 90,
                        ymax = .wri_grid$ymax - 40448 * 90, crs = "EPSG:5070")
  terra::values(window) <- seq_len(64 * 64) / (64 * 64)
  testthat::local_mocked_bindings(
    .wri_open = function(url, level = NA_integer_) {
      opened <<- opened + 1L
      window
    },
    .package = "firex"
  )
  aoi <- terra::as.polygons(terra::ext(window) - 900, crs = "EPSG:5070")

  a <- get_layer("water_status", aoi = aoi, cache = FALSE)
  expect_false(dir.exists(dir))

  b <- get_layer("water_status", aoi = aoi, cache = TRUE)
  expect_equal(opened, 2L)
  c2 <- get_layer("water_status", aoi = aoi, cache = TRUE)
  expect_equal(opened, 2L)  # served from disk
  expect_equal(terra::values(c2), terra::values(a), tolerance = 1e-6)
  expect_equal(names(c2), "water_status")
  expect_equal(nrow(wri_cache_list()), 1L)

  # the option turns caching on too; a different mask is a different entry
  withr::local_options(firex.cache = TRUE)
  get_layer("water_status", aoi = aoi, mask = FALSE)
  expect_equal(nrow(wri_cache_list()), 2L)

  # whole layers at native resolution are never cached
  get_layer("water_status", cache = TRUE)
  expect_equal(nrow(wri_cache_list()), 2L)
})
