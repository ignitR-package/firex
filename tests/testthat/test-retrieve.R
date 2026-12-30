# Reading layers offline (module C): get_layer(), wri_get(), wri_get_domain(),
# wri_download(), wri_vsi_path() and the GDAL configuration wrapper.
#
# Remote COGs are replaced by synthetic rasters on a grid-aligned window of
# the real WRI grid: .wri_open() (the only place firex opens remote rasters)
# is mocked, and so is the overview health table.

skip_if_not_installed("terra")

# Fakes --------------------------------------------------------------------------

# Window of the real grid: 256 x 256 native cells starting at a column/row
# that is a multiple of 128, so every fake overview aligns exactly.
COL0 <- 33536L
ROW0 <- 40448L
N <- 256L
GX <- -5216639.669534829   # .wri_grid$xmin
GY <- 6199081.688491997    # .wri_grid$ymax
WIN <- c(xmin = GX + COL0 * 90, xmax = GX + (COL0 + N) * 90,
         ymin = GY - (ROW0 + N) * 90, ymax = GY - ROW0 * 90)

fake_native <- function(id, seed = 1) {
  r <- terra::rast(nrows = N, ncols = N, xmin = WIN[["xmin"]], xmax = WIN[["xmax"]],
                   ymin = WIN[["ymin"]], ymax = WIN[["ymax"]], crs = "EPSG:5070")
  hi <- if (id == "WRI_score" || grepl("domain_score$", id)) 100 else 1
  set.seed(seed)
  # west-east gradient plus noise, so coarse cells differ from each other
  col <- rep(seq_len(N), times = N)
  v <- ((col - 1) / (N - 1) * 0.95 + stats::runif(N * N) * 0.05) * hi
  v[sample.int(N * N, N * N %/% 10)] <- NaN
  terra::values(r) <- v
  names(r) <- "band_description_is_garbage"
  r
}

# Overview like the hosted files: NaN-propagating for eroded layers, and
# overshooting the valid range (stretched values) for every layer.
fake_overview <- function(native, level, id) {
  f <- 2L^(level + 1L)
  eroded <- id == "air_quality_domain_score"
  o <- terra::aggregate(native, fact = f, fun = "mean", na.rm = !eroded)
  hi <- if (id == "WRI_score" || grepl("domain_score$", id)) 100 else 1
  (o - 0.5 * hi) * 4 + 0.5 * hi
}

fake_health <- function() {
  rows <- list(
    WRI_score = c(1, 1, 1, 1),
    water_status = c(1, 1, 1, 1),
    water_resistance = c(1, 1, 1, 1),
    air_quality_domain_score = c(0.0214, 0.0026, 0, 0)
  )
  out <- do.call(rbind, lapply(names(rows), function(id) {
    data.frame(id = id, factor = c(16L, 32L, 64L, 128L),
               rel_to_native = rows[[id]], stringsAsFactors = FALSE)
  }))
  out$level <- as.integer(log2(out$factor)) - 1L
  out
}

# Install the fakes; returns an environment counting opens per level.
local_fake_cogs <- function(env = parent.frame()) {
  calls <- new.env()
  calls$log <- character()
  natives <- list()
  testthat::local_mocked_bindings(
    .wri_open = function(url, level = NA_integer_) {
      id <- sub("\\.tif$", "", basename(url))
      calls$log <- c(calls$log, paste0(id, "@", level))
      if (is.null(natives[[id]])) natives[[id]] <<- fake_native(id, seed = nchar(id))
      if (is.na(level)) natives[[id]] else fake_overview(natives[[id]], level, id)
    },
    .wri_overview_health = function(refresh = FALSE) fake_health(),
    .package = "firex", .env = env
  )
  calls
}

# A polygon AOI well inside the fake window (EPSG:5070).
aoi_poly <- function() {
  cx <- mean(WIN[c("xmin", "xmax")])
  cy <- mean(WIN[c("ymin", "ymax")])
  r <- 8000
  th <- seq(0, 2 * pi, length.out = 41)
  m <- cbind(cx + r * cos(th), cy + r * sin(th))
  terra::vect(m, type = "polygons", crs = "EPSG:5070")
}

aoi_box <- function(margin = 3000) {
  c(WIN[["xmin"]] + margin, WIN[["ymin"]] + margin,
    WIN[["xmax"]] - margin, WIN[["ymax"]] - margin)
}

# get_layer: native reads -------------------------------------------------------

test_that("get_layer returns native cells cropped and masked to a polygon", {
  calls <- local_fake_cogs()
  poly <- aoi_poly()

  r <- get_layer("water_status", aoi = poly)
  expect_s4_class(r, "SpatRaster")
  expect_equal(names(r), "water_status")
  expect_equal(terra::res(r), c(90, 90))
  expect_true(terra::same.crs(r, "EPSG:5070"))
  expect_equal(calls$log, "water_status@NA")

  # cells whose centre is outside the polygon are NA; inside match the source
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  inside <- terra::is.related(terra::vect(xy, crs = "EPSG:5070"), poly, "intersects")
  v <- terra::values(r)[, 1]
  expect_true(all(is.na(v[!inside])))
  src <- terra::extract(fake_native("water_status", seed = nchar("water_status")),
                        xy[inside, , drop = FALSE])[, 1]
  expect_equal(v[inside], src)

  # mask = FALSE: same window, nothing masked beyond source NaNs
  r2 <- get_layer("water_status", aoi = poly, mask = FALSE)
  expect_true(terra::compareGeom(r, r2))
  expect_gt(sum(!is.na(terra::values(r2))), sum(!is.na(v)))
})

test_that("get_layer with a bbox only crops (no mask) and reads lazily without one", {
  calls <- local_fake_cogs()
  b <- aoi_box()
  r <- get_layer("WRI_score", aoi = b, aoi_crs = 5070)
  e <- terra::ext(r)
  expect_true(e$xmin <= b[1] && e$xmax >= b[3] && e$ymin <= b[2] && e$ymax >= b[4])
  expect_lt(e$xmax - e$xmin - (b[3] - b[1]), 2 * 90 + 1e-6)
  # nothing is masked: every cell equals the source, edge cells included
  src <- terra::crop(fake_native("WRI_score", seed = nchar("WRI_score")), e)
  expect_equal(terra::values(r)[, 1], terra::values(src)[, 1])

  # same for a lon/lat bbox, whose projected outline is not a rectangle
  ll <- terra::ext(terra::project(
    terra::as.polygons(terra::ext(b[c(1, 3, 2, 4)]), crs = "EPSG:5070"), "EPSG:4326"))
  ll <- c(ll$xmin, ll$ymin, ll$xmax, ll$ymax) + c(0.02, 0.02, -0.02, -0.02)
  r_ll <- get_layer("WRI_score", aoi = unname(ll), aoi_crs = 4326)
  src_ll <- terra::crop(fake_native("WRI_score", seed = nchar("WRI_score")),
                        terra::ext(r_ll))
  expect_equal(terra::values(r_ll)[, 1], terra::values(src_ll)[, 1])

  whole <- get_layer("WRI_score")
  expect_equal(names(whole), "WRI_score")
  expect_equal(calls$log, c("WRI_score@NA", "WRI_score@NA", "WRI_score@NA"))
})

test_that("get_layer accepts ids case-insensitively", {
  local_fake_cogs()
  expect_equal(names(get_layer("wri_SCORE", aoi = aoi_poly())), "WRI_score")
})

# get_layer: coarse reads -------------------------------------------------------

test_that("healthy layers are read from the matching overview, aligned and clamped", {
  calls <- local_fake_cogs()
  # overviews are only read past the native-read budget
  withr::local_options(firex.max_read_cells = 1000)
  r <- get_layer("water_status", aoi = aoi_box(), aoi_crs = 5070, res = 2880,
                 mask = FALSE)
  expect_equal(calls$log, "water_status@4")
  expect_equal(terra::res(r), c(2880, 2880))
  expect_equal(names(r), "water_status")
  # aligned on the WRI grid origin
  e <- terra::ext(r)
  off <- unname(c((e$xmin - GX) / 2880, (GY - e$ymax) / 2880))
  expect_equal(off, round(off), tolerance = 1e-9)
  # the fake overview overshoots [0, 1]; output is clamped
  v <- terra::values(r)[, 1]
  expect_true(all(v >= 0 & v <= 1, na.rm = TRUE))
  expect_true(any(v == 1, na.rm = TRUE) && any(v == 0, na.rm = TRUE))
})

test_that("coarser-than-overview targets aggregate the overview further", {
  calls <- local_fake_cogs()
  withr::local_options(firex.max_read_cells = 1000)
  # 64x target on a healthy layer: read the 64x overview directly ...
  r64 <- get_layer("WRI_score", aoi = aoi_box(0), aoi_crs = 5070, res = 5760,
                   mask = FALSE)
  expect_equal(utils::tail(calls$log, 1), "WRI_score@5")
  expect_equal(terra::res(r64), c(5760, 5760))
  # ... a 12x target (1080 m) reads the 8x overview and resamples
  r12 <- get_layer("WRI_score", aoi = aoi_box(), aoi_crs = 5070, res = 1080,
                   mask = FALSE)
  expect_equal(utils::tail(calls$log, 1), "WRI_score@2")
  expect_equal(terra::res(r12), c(1080, 1080))
  v <- terra::values(r12)[, 1]
  expect_true(all(v >= 0 & v <= 100, na.rm = TRUE))
})

test_that("eroded layers average native cells (na.rm) instead of using overviews", {
  calls <- local_fake_cogs()
  id <- "air_quality_domain_score"
  r <- get_layer(id, aoi = aoi_box(), aoi_crs = 5070, res = 900, mask = FALSE)
  expect_equal(calls$log, paste0(id, "@NA"))
  expect_equal(terra::res(r), c(900, 900))

  # every output cell is the mean of the valid 90 m cells it covers
  nat <- fake_native(id, seed = nchar(id))
  vals <- terra::values(r)[, 1]
  for (cell in c(5L, 37L, 120L)) {
    ce <- terra::ext(r, cells = cell)
    block <- terra::values(terra::crop(nat, ce))[, 1]
    expect_equal(vals[cell], mean(block, na.rm = TRUE), tolerance = 1e-6,
                 info = cell)
  }
})

test_that("non-integer factors from native use area-weighted averaging", {
  local_fake_cogs()
  r <- get_layer("air_quality_domain_score", aoi = aoi_box(), aoi_crs = 5070,
                 res = 1000, mask = FALSE)
  expect_equal(terra::res(r), c(1000, 1000))
  v <- terra::values(r)[, 1]
  expect_true(all(v >= 0 & v <= 100, na.rm = TRUE))
  expect_gt(mean(!is.na(v)), 0.9)
})

test_that("coarse reads are masked to the polygon (cells it touches)", {
  local_fake_cogs()
  poly <- aoi_poly()
  for (id in c("water_status", "air_quality_domain_score")) {
    r <- get_layer(id, aoi = poly, res = 1440)
    v <- terra::values(r)[, 1]
    expect_true(any(!is.na(v)), info = id)
    # every kept cell overlaps the polygon
    cells <- terra::as.polygons(r, aggregate = FALSE, values = FALSE, na.rm = TRUE)
    expect_true(all(terra::is.related(cells, poly, "intersects")), info = id)
    expect_lt(sum(!is.na(v)), terra::ncell(r), label = id)
  }
})

test_that("an over-budget native read falls back to an overview with a warning", {
  calls <- local_fake_cogs()
  withr::local_options(firex.max_read_cells = 1000)
  id <- "air_quality_domain_score"
  expect_warning(
    r <- get_layer(id, aoi = aoi_box(), aoi_crs = 5070, res = 1440, mask = FALSE),
    "lose cells to NaN erosion"
  )
  expect_match(utils::tail(calls$log, 1), paste0(id, "@[0-9]"))
  expect_equal(terra::res(r), c(1440, 1440))

  # a cached copy has the same gaps, so the warning is repeated on a hit
  withr::local_options(firex.cache_dir = file.path(withr::local_tempdir(), "c"))
  n_open <- length(calls$log)
  expect_warning(get_layer(id, aoi = aoi_box(), aoi_crs = 5070, res = 1440,
                           mask = FALSE, cache = TRUE), "NaN erosion")
  expect_warning(get_layer(id, aoi = aoi_box(), aoi_crs = 5070, res = 1440,
                           mask = FALSE, cache = TRUE), "NaN erosion")
  expect_length(calls$log, n_open + 1L)  # second call served from the cache
})

test_that("res = 'auto' keeps native cells for small areas", {
  calls <- local_fake_cogs()
  r <- get_layer("WRI_score", aoi = aoi_poly(), res = "auto")
  expect_equal(terra::res(r), c(90, 90))
  withr::local_options(firex.max_cells = 500)
  r2 <- get_layer("WRI_score", aoi = aoi_poly(), res = "auto")
  expect_lte(terra::ncell(r2), 4 * 500)
  expect_gt(terra::res(r2)[1], 90)
})

test_that("get_layer validates its new arguments", {
  expect_error(get_layer("WRI_score", res = 10), "at least 90")
  expect_error(get_layer("WRI_score", res = "fast"), "`res` must be")
  expect_error(get_layer("WRI_score", mask = NA), "`mask` must be TRUE or FALSE")
  expect_error(get_layer("WRI_score", cache = "yes"), "`cache` must be TRUE or FALSE")
  expect_error(get_layer("WRI_score", quiet = 1), "`quiet` must be TRUE or FALSE")
  expect_error(get_layer(NA_character_), "single non-empty character string")
  expect_error(get_layer(c("WRI_score", "water_status")), "single non-empty")
})

test_that("AOIs are checked against the true EPSG:5070 grid", {
  local_fake_cogs()
  # Mexico City: south of the grid
  expect_error(
    get_layer("WRI_score", aoi = c(-99.3, 19.2, -98.9, 19.6), aoi_crs = 4326),
    "does not overlap"
  )
  expect_error(
    get_layer("WRI_score", aoi = c(-99.3, 19.2, -98.9, 19.6), aoi_crs = 4326),
    "western US states", fixed = TRUE
  )
  # straddling the grid's west edge: warn, then read what overlaps
  e <- c(GX - 5000, WIN[["ymin"]], GX + 5000, WIN[["ymax"]])
  expect_warning(
    expect_error(get_layer("WRI_score", aoi = e, aoi_crs = 5070), "Failed to retrieve|crop|extents do not overlap"),
    "outside the layer extent to the west"
  )
})

test_that("read errors keep the 0.1 wording", {
  testthat::local_mocked_bindings(
    .wri_open = function(url, level = NA_integer_) stop("HTTP 503"),
    .package = "firex"
  )
  expect_error(
    get_layer("WRI_score", aoi = aoi_poly()),
    "Failed to retrieve layer 'WRI_score'.\nURL: https://", fixed = TRUE
  )
  expect_error(get_layer("WRI_score", aoi = aoi_poly()), "Error: HTTP 503", fixed = TRUE)
})

# wri_get --------------------------------------------------------------------------

test_that("wri_get stacks layers on one grid, named by id", {
  local_fake_cogs()
  ids <- c("water_status", "air_quality_domain_score", "WRI_score")
  for (res in list(NULL, 1440, 1000)) {
    r <- wri_get(ids, aoi = aoi_poly(), res = res, quiet = TRUE)
    expect_equal(terra::nlyr(r), 3L)
    expect_equal(names(r), ids)
  }
  # overview-read and native-averaged layers share the grid
  r <- wri_get(c("water_status", "air_quality_domain_score"), aoi = aoi_box(),
               aoi_crs = 5070, res = 2880, quiet = TRUE)
  expect_equal(terra::res(r), c(2880, 2880))
})

test_that("wri_get resolves the AOI once and accepts wri_layers-style input", {
  local_fake_cogs()
  n_resolve <- 0L
  real <- firex:::resolve_aoi
  testthat::local_mocked_bindings(
    resolve_aoi = function(aoi, aoi_crs = NULL) {
      n_resolve <<- n_resolve + 1L
      real(aoi, aoi_crs)
    },
    .package = "firex"
  )
  df <- data.frame(id = c("water_status", "WATER_STATUS", "water_resistance"))
  r <- wri_get(df, aoi = aoi_poly(), quiet = TRUE)
  expect_equal(n_resolve, 1L)
  expect_equal(names(r), c("water_status", "water_resistance"))
})

test_that("wri_get reports progress unless quiet", {
  local_fake_cogs()
  msgs <- testthat::capture_messages(
    wri_get(c("water_status", "WRI_score"), aoi = aoi_poly(), res = 1440)
  )
  expect_match(msgs[1], "Fetching 2 WRI layers at 1,440 m", fixed = TRUE)
  expect_true(any(grepl("[1/2] water_status", msgs, fixed = TRUE)))
  expect_true(any(grepl("[2/2] WRI_score", msgs, fixed = TRUE)))
  expect_silent(wri_get("WRI_score", aoi = aoi_poly(), quiet = TRUE))
})

test_that("wri_get rejects unknown ids with suggestions before any read", {
  calls <- local_fake_cogs()
  expect_error(wri_get(c("WRI_score", "water_statu")), "Did you mean")
  expect_error(wri_get(), "Give the layer ids")
  expect_length(calls$log, 0)
})

# wri_get_domain --------------------------------------------------------------------

test_that("wri_get_domain selects the domain's layers by level", {
  got <- NULL
  testthat::local_mocked_bindings(
    wri_get = function(ids, aoi = NULL, ...) {
      got <<- list(ids = ids, aoi = aoi, dots = list(...))
      invisible(ids)
    },
    .package = "firex"
  )
  cat <- .wri_catalog()

  wri_get_domain("Water", aoi = "x", res = "auto")
  expect_true("water_domain_score" %in% got$ids)
  expect_true(all(cat$level[match(got$ids, cat$id)] %in% c("domain", "dimension")))
  expect_true(all(cat$domain[match(got$ids, cat$id)] == "water"))
  expect_equal(got$aoi, "x")
  expect_equal(got$dots$res, "auto")

  wri_get_domain("water", level = "indicator")
  expect_true(all(cat$level[match(got$ids, cat$id)] == "indicator"))

  wri_get_domain("iconic_species", level = "all")
  expect_true(all(cat$subdomain[match(got$ids, cat$id)] == "iconic_species"))

  wri_get_domain(c("water", "species"))
  expect_setequal(unique(cat$domain[match(got$ids, cat$id)]), c("water", "species"))

  expect_error(wri_get_domain("volcanoes"), "Unknown WRI domain")
  expect_error(wri_get_domain("water", level = "pixels"), "should be one of")
})

# wri_download ---------------------------------------------------------------------

test_that("wri_download requires dest_dir and validates input", {
  expect_error(wri_download("WRI_score"), "`dest_dir` is required")
  expect_error(wri_download("WRI_score", dest_dir = NA), "`dest_dir` is required")
  expect_error(wri_download(dest_dir = tempdir()), "Give the layer ids")
  expect_error(wri_download("nope_layer", dest_dir = tempdir()), "Unknown WRI layer id")
  expect_error(wri_download("WRI_score", tempdir(), timeout = 0), "`timeout`")
})

test_that("wri_download saves files, skips existing ones and restores options", {
  dest <- withr::local_tempdir()
  fetched <- character()
  testthat::local_mocked_bindings(
    .wri_download_file = function(url, dest, quiet = FALSE) {
      fetched <<- c(fetched, url)
      writeBin(as.raw(1:10), dest)
      0L
    },
    .package = "firex"
  )
  old_timeout <- getOption("timeout")

  msgs <- testthat::capture_messages(
    paths <- wri_download(c("water_status", "WRI_score"), dest_dir = dest)
  )
  expect_match(msgs[1], "Downloading 2 of 2 layers", fixed = TRUE)
  expect_match(msgs[1], "GB|MB")
  expect_named(paths, c("water_status", "WRI_score"))
  expect_true(all(file.exists(paths)))
  expect_equal(basename(paths), c("water_status.tif", "WRI_score.tif"))
  expect_false(any(file.exists(paste0(paths, ".part"))))
  expect_equal(getOption("timeout"), old_timeout)
  expect_length(fetched, 2)

  # second call skips existing files; overwrite = TRUE refreshes
  wri_download("WRI_score", dest_dir = dest, quiet = TRUE)
  expect_length(fetched, 2)
  wri_download("WRI_score", dest_dir = dest, overwrite = TRUE, quiet = TRUE)
  expect_length(fetched, 3)

  # a new nested folder is created
  nested <- file.path(dest, "a", "b")
  wri_download("water_status", dest_dir = nested, quiet = TRUE)
  expect_true(file.exists(file.path(nested, "water_status.tif")))
})

test_that("wri_download reports failures as NA with a warning", {
  dest <- withr::local_tempdir()
  testthat::local_mocked_bindings(
    .wri_download_file = function(url, dest, quiet = FALSE) {
      if (grepl("WRI_score", url)) stop("cannot open URL")
      writeBin(as.raw(1:10), dest)
      0L
    },
    .package = "firex"
  )
  expect_warning(
    paths <- wri_download(c("water_status", "WRI_score"), dest_dir = dest, quiet = TRUE),
    "Could not download 1 layer: WRI_score"
  )
  expect_true(is.na(paths[["WRI_score"]]))
  expect_true(file.exists(paths[["water_status"]]))
  expect_false(file.exists(file.path(dest, "WRI_score.tif.part")))
})

# wri_vsi_path ------------------------------------------------------------------------

test_that("wri_vsi_path returns /vsicurl/ paths for ids and wri_layers rows", {
  p <- wri_vsi_path("WRI_score")
  expect_equal(p, paste0("/vsicurl/", .wri_catalog()$url[.wri_catalog()$id == "WRI_score"]))
  expect_match(p, "^/vsicurl/https://knb\\.ecoinformatics\\.org/.+WRI_score\\.tif$")
  expect_length(wri_vsi_path(c("water_status", "wri_score")), 2)
  expect_length(wri_vsi_path(data.frame(id = c("water_status", "WRI_score"))), 2)
  expect_error(wri_vsi_path("water_statu"), "Did you mean")
})

# GDAL configuration -------------------------------------------------------------------

test_that(".wri_with_gdal_config sets unset options and restores them, even on error", {
  key <- "GDAL_HTTP_MAX_RETRY"
  skip_if(nzchar(Sys.getenv(key)), "GDAL_HTTP_MAX_RETRY is set in the environment")
  before <- unname(terra::getGDALconfig(key))
  withr::defer(terra::setGDALconfig(key, before))
  terra::setGDALconfig(key, "")

  inside <- .wri_with_gdal_config(terra::getGDALconfig(names(.wri_gdal_options)))
  expect_equal(unname(inside), unname(.wri_gdal_options))
  expect_equal(unname(terra::getGDALconfig(key)), "")

  expect_error(.wri_with_gdal_config(stop("boom")), "boom")
  expect_equal(unname(terra::getGDALconfig(key)), "")

  # a value the user set is respected and left in place
  terra::setGDALconfig(key, "7")
  expect_equal(unname(.wri_with_gdal_config(terra::getGDALconfig(key))), "7")
  expect_equal(unname(terra::getGDALconfig(key)), "7")
  terra::setGDALconfig(key, "")

  # a value from the environment is respected, and is not copied into
  # GDAL's own config (so a later change of the variable still applies)
  withr::local_envvar(GDAL_HTTP_MAX_RETRY = "9")
  expect_equal(unname(.wri_with_gdal_config(terra::getGDALconfig(key))), "9")
  withr::local_envvar(GDAL_HTTP_MAX_RETRY = NA)
  expect_equal(unname(terra::getGDALconfig(key)), "")
})

test_that(".wri_with_terra_progress restores terra's progress option", {
  before <- terra::terraOptions(print = FALSE)$progress
  seen <- .wri_with_terra_progress(terra::terraOptions(print = FALSE)$progress)
  expect_equal(seen, 0)
  expect_equal(terra::terraOptions(print = FALSE)$progress, before)
  expect_error(.wri_with_terra_progress(stop("x")), "x")
  expect_equal(terra::terraOptions(print = FALSE)$progress, before)
})
