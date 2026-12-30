# Regression tests for the 0.2.0 review of retrieval (overview policy, AOI
# CRS detection, raster/sp/sf-bbox AOIs, cache listing). Offline: remote COGs
# are replaced by fake_wri_raster() through a mocked .wri_open().

skip_if_not_installed("terra")

# A 64 x 64 native window on the real WRI grid, starting at a column/row that
# is a multiple of 128 so coarse cells align exactly.
rv_window <- function(id = "WRI_score") {
  fake_wri_raster(id, nrow = 64, ncol = 64,
                  xmin = .wri_grid$xmin + 33536 * 90,
                  ymin = .wri_grid$ymax - (40448 + 64) * 90)
}

# Every layer "usable" at every measured level, like WRI_score in the real
# table (where that is a tautology; see the NOTE in R/gdal.R).
rv_health <- function() {
  out <- data.frame(id = "WRI_score", factor = c(16L, 32L, 64L, 128L),
                    rel_to_native = 1, stringsAsFactors = FALSE)
  out$level <- as.integer(log2(out$factor)) - 1L
  out
}

# Mock the COG: native reads return the window; overview reads return a
# NaN-propagating aggregate (like the hosted files), so any overview read
# loses cells next to the window's NAs.
rv_local_cogs <- function(env = parent.frame()) {
  calls <- new.env()
  calls$levels <- integer()
  nat <- rv_window()
  testthat::local_mocked_bindings(
    .wri_open = function(url, level = NA_integer_) {
      calls$levels <- c(calls$levels, level)
      if (is.na(level)) return(nat)
      terra::aggregate(nat, fact = 2L^(level + 1L), fun = "mean", na.rm = FALSE)
    },
    .wri_overview_health = function(refresh = FALSE) rv_health(),
    .package = "firex", .env = env
  )
  calls
}

# Finding 1: overview policy -------------------------------------------------------

test_that("coarse reads within budget average native cells even for 'usable' layers", {
  calls <- rv_local_cogs()
  nat <- rv_window()
  b <- as.vector(terra::ext(nat))[c(1, 3, 2, 4)]

  plan <- .wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440)
  expect_equal(plan$kind, "coarse")
  expect_true(is.na(plan$source$level))
  expect_null(plan$warning)

  expect_silent(r <- get_layer("WRI_score", aoi = b, aoi_crs = 5070, res = 1440,
                               mask = FALSE))
  expect_true(all(is.na(calls$levels)))  # the eroded overview was never opened
  expect_equal(terra::res(r), c(1440, 1440))
  # each coarse cell is the mean of the valid native cells it covers, and no
  # cell is lost to the native NAs
  want <- terra::aggregate(nat, fact = 16, fun = "mean", na.rm = TRUE)
  want <- terra::resample(want, r, method = "near")
  expect_equal(terra::values(r)[, 1], terra::values(want)[, 1], tolerance = 1e-6)
  expect_equal(sum(!is.na(terra::values(r))), terra::ncell(r))
})

test_that("overviews are still the fast path past the native-read budget", {
  calls <- rv_local_cogs()
  nat <- rv_window()
  b <- as.vector(terra::ext(nat))[c(1, 3, 2, 4)]
  withr::local_options(firex.max_read_cells = 100)

  plan <- .wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440)
  expect_equal(plan$source$level, 3L)
  expect_null(plan$warning)  # 'usable' level: no warning
  r <- get_layer("WRI_score", aoi = b, aoi_crs = 5070, res = 1440, mask = FALSE)
  expect_equal(utils::tail(calls$levels, 1), 3L)
  expect_equal(terra::res(r), c(1440, 1440))

  # whole West: still read from an overview (no 3-billion-cell native read)
  withr::local_options(firex.max_read_cells = NULL)
  west <- .wri_plan_read("WRI_score", NULL, "auto")
  expect_equal(west$source$level, 4L)
  expect_lte(west$read_cells, .wri_max_read_cells())
})

test_that("usable layers past firex.exact_read_cells use the fast overview", {
  calls <- rv_local_cogs()
  nat <- rv_window()
  b <- as.vector(terra::ext(nat))[c(1, 3, 2, 4)]

  # below the exact budget (default 2e7): native averaging
  plan <- .wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440)
  expect_true(is.na(plan$source$level))

  # past the exact budget but within max_read_cells: usable overview
  withr::local_options(firex.exact_read_cells = 100)
  plan <- .wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440)
  expect_equal(plan$source$level, 3L)
  expect_null(plan$warning)

  # Inf = always exact within max_read_cells
  withr::local_options(firex.exact_read_cells = Inf)
  plan <- .wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440)
  expect_true(is.na(plan$source$level))

  withr::local_options(firex.exact_read_cells = -1)
  expect_error(.wri_plan_read("WRI_score", .wri_prepare_aoi(b, 5070), 1440),
               "exact_read_cells")
})

test_that("eroded layers past the budget keep the fallback warning", {
  testthat::local_mocked_bindings(
    .wri_overview_health = function(refresh = FALSE) {
      h <- rv_health()
      h$id <- "air_quality_domain_score"
      h$rel_to_native <- c(0.02, 0.003, 0, 0)
      h
    },
    .package = "firex"
  )
  plan <- .wri_plan_read("air_quality_domain_score", NULL, "auto")
  expect_false(is.na(plan$source$level))
  expect_match(plan$warning, "NaN erosion", fixed = TRUE)
})

# Finding 2: CRS-less bboxes with the raster package loaded -----------------------

test_that("numeric bboxes and matrices never count as carrying a CRS", {
  expect_match(attr(resolve_aoi_crs(c(-2200000, 2000000, -2150000, 2050000)),
                    "message"), "has no CRS")
  ok <- resolve_aoi_crs(c(-122.6, 37.2, -121.7, 38.2), 4326)
  expect_true(isTRUE(ok))
  expect_equal(attr(ok, "crs"), "EPSG:4326")
  expect_true(isTRUE(resolve_aoi_crs(matrix(c(-122, 37, -121, 38), 2), 4326)))
})

test_that("bbox + aoi_crs works when the raster package is loaded", {
  skip_if_not_installed("raster")
  if (!isNamespaceLoaded("raster")) {
    loadNamespace("raster")
    withr::defer(try(unloadNamespace("raster"), silent = TRUE))
  }
  # raster's crs() method returns NA for a numeric vector
  expect_false(isTRUE(nzchar(terra::crs(c(1, 2, 3, 4))) &&
                        is.character(terra::crs(c(1, 2, 3, 4)))))

  res <- resolve_aoi(c(-122.6, 37.2, -121.7, 38.2), 4326)
  expect_true(isTRUE(res), info = attr(res, "message"))
  expect_true(terra::same.crs(attr(res, "crs"), "EPSG:4326"))

  # a projected bbox without aoi_crs: "no CRS", not a false "does not overlap"
  expect_error(.wri_prepare_aoi(c(-2200000, 2000000, -2150000, 2050000)),
               "has no CRS")
  prep <- .wri_prepare_aoi(c(-2200000, 2000000, -2150000, 2050000), 5070)
  expect_false(is.null(prep$window))
})

# Finding 3: raster / sp / sf bbox AOIs --------------------------------------------

test_that("an sf bbox keeps its CRS and only crops", {
  skip_if_not_installed("sf")
  b <- sf::st_bbox(c(xmin = -122, ymin = 38, xmax = -121.5, ymax = 38.5),
                   crs = sf::st_crs(4326))
  res <- resolve_aoi(b)
  expect_true(isTRUE(res), info = attr(res, "message"))
  expect_true(terra::same.crs(attr(res, "crs"), "EPSG:4326"))
  expect_equal(attr(res, "type"), "bbox")
  expect_true(attr(res, "geom_is_extent"))
  expect_equal(unname(attr(res, "bbox")), c(-122, 38, -121.5, 38.5))
  expect_match(attr(resolve_aoi(b, 4326), "message"), "already has a CRS")
  expect_false(.wri_prepare_aoi(b)$polygonal)

  # no CRS on the bbox: aoi_crs is required, and then works
  b0 <- sf::st_bbox(c(xmin = -122, ymin = 38, xmax = -121.5, ymax = 38.5))
  expect_match(attr(resolve_aoi(b0), "message"), "has no CRS")
  expect_true(isTRUE(resolve_aoi(b0, 4326)))
})

test_that("sp objects are accepted with their CRS", {
  skip_if_not_installed("sp")
  sq <- sp::Polygons(list(sp::Polygon(cbind(c(-122, -121.5, -121.5, -122, -122),
                                            c(38, 38, 38.5, 38.5, 38)))), "a")
  spdf <- sp::SpatialPolygons(list(sq), proj4string = sp::CRS("EPSG:4326"))
  res <- resolve_aoi(spdf)
  expect_true(isTRUE(res), info = attr(res, "message"))
  expect_true(terra::same.crs(attr(res, "crs"), "EPSG:4326"))
  expect_equal(attr(res, "type"), "SpatialPolygons")
  prep <- .wri_prepare_aoi(spdf)
  expect_true(prep$polygonal)
  expect_match(attr(resolve_aoi(spdf, 4326), "message"), "already has a CRS")
})

test_that("raster package objects are accepted", {
  skip_if_not_installed("raster")
  rr <- raster::raster(xmn = -122, xmx = -121.5, ymn = 38, ymx = 38.5,
                       nrows = 5, ncols = 5, vals = 1:25,
                       crs = "+proj=longlat +datum=WGS84")
  for (x in list(rr, raster::stack(rr, rr), raster::brick(rr))) {
    res <- resolve_aoi(x)
    expect_true(isTRUE(res), info = attr(res, "message"))
    expect_true(terra::is.lonlat(attr(res, "aoi")))
    expect_equal(attr(res, "type"), class(x)[1])
    expect_false(.wri_prepare_aoi(x)$polygonal)  # rasters only crop
  }
  expect_match(attr(resolve_aoi(rr, 4326), "message"), "already has a CRS")

  # an Extent has no CRS: aoi_crs is required
  ex <- raster::extent(rr)
  expect_match(attr(resolve_aoi(ex), "message"), "has no CRS")
  res <- resolve_aoi(ex, 4326)
  expect_true(isTRUE(res), info = attr(res, "message"))
  expect_equal(unname(attr(res, "bbox")), c(-122, 38, -121.5, 38.5))

  # and get_layer() reads with one
  calls <- rv_local_cogs()
  nat <- rv_window()
  g <- terra::project(terra::as.polygons(terra::ext(nat) - 900, crs = "EPSG:5070"),
                      "EPSG:4326")
  rr2 <- raster::raster(terra::rast(terra::ext(g), nrows = 3, ncols = 3,
                                    crs = "EPSG:4326"))
  out <- get_layer("WRI_score", aoi = rr2)
  expect_s4_class(out, "SpatRaster")
  expect_equal(terra::res(out), c(90, 90))
})

# Finding 4: wri_cache_clear() only touches firex's own files ---------------------

test_that("wri_cache_list/clear ignore files firex did not write", {
  dir <- file.path(withr::local_tempdir(), "data")
  dir.create(dir)
  withr::local_options(firex.cache_dir = dir)

  r <- rv_window()
  mine <- file.path(dir, c("my_important_dem.tif", "WRI_score.tif",
                           "WRI_score__0123456789abcdef0123456789abcdef.tif"))
  for (f in mine) terra::writeRaster(r, f)
  # a look-alike sidecar with the wrong key does not make a file an entry
  writeLines("key: ffffffffffffffffffffffffffffffff",
             sub("\\.tif$", ".dcf", mine[3]))

  expect_equal(nrow(wri_cache_list()), 0L)
  expect_message(wri_cache_clear(ask = FALSE), "Nothing to delete")
  expect_true(all(file.exists(mine)))

  key <- .wri_cache_key(list(id = "WRI_score", a = 1))
  .wri_cache_put(r, "WRI_score", key)
  listing <- wri_cache_list()
  expect_equal(nrow(listing), 1L)
  expect_match(listing$file, key, fixed = TRUE)
  expect_message(gone <- wri_cache_clear(ask = FALSE), "Deleted 1 cached raster")
  expect_length(gone, 1L)
  expect_true(all(file.exists(mine)))
  expect_false(file.exists(.wri_cache_path("WRI_score", key)))
})

test_that("large native-averaging reads say they are slow", {
  plan <- list(kind = "coarse", tres = 360, factor = 4,
               source = list(level = NA_integer_, factor = 1L),
               read_cells = 5e7, warning = NULL)
  testthat::local_mocked_bindings(
    .wri_plan_read = function(id, aoi_prep, res) plan,
    .wri_execute_plan = function(plan, id, url, aoi_prep, mask) {
      fake_wri_raster(id, nrow = 4, ncol = 4)
    },
    .package = "firex"
  )
  expect_message(
    .wri_fetch_layer("WRI_score", "u", NULL, res = 360, quiet = FALSE),
    "Averaging 50 million native cells.*no usable overviews"
  )

  # small reads and overview reads stay silent about cost
  plan$read_cells <- 1e6
  expect_no_message(
    .wri_fetch_layer("WRI_score", "u", NULL, res = 360, quiet = FALSE),
    message = "Averaging"
  )
  plan$read_cells <- 5e7
  plan$source$level <- 2L
  expect_no_message(
    .wri_fetch_layer("WRI_score", "u", NULL, res = 360, quiet = FALSE),
    message = "Averaging"
  )
})
