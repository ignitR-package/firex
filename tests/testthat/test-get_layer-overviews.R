# Overview health, overview choice and read planning (module C).
# Everything here is offline: a small fake health table stands in for
# inst/extdata/overview_health.csv, and plans are computed without I/O.

skip_if_not_installed("terra")

# Fake health table in the shape .wri_overview_health() returns. Only the
# coarse levels (16x-128x) are "measured", like the real file.
fake_health <- function() {
  rows <- list(
    # healthy everywhere
    WRI_score = c(1, 1, 1, 1),
    water_status = c(0.99, 0.99, 0.98, 0.97),
    # NaN-eroded at every measured level
    air_quality_domain_score = c(0.0214, 0.0026, 0, 0),
    # usable at 16x only
    natural_habitats_status = c(0.95, 0.6, 0.3, 0.1)
  )
  out <- do.call(rbind, lapply(names(rows), function(id) {
    data.frame(id = id, factor = c(16L, 32L, 64L, 128L),
               rel_to_native = rows[[id]], stringsAsFactors = FALSE)
  }))
  out$level <- as.integer(log2(out$factor)) - 1L
  out
}

local_fake_health <- function(env = parent.frame()) {
  testthat::local_mocked_bindings(
    .wri_overview_health = function(refresh = FALSE) fake_health(),
    .package = "firex", .env = env
  )
}

# Health table -----------------------------------------------------------------

test_that("the bundled overview health table loads with derived levels", {
  skip_if(
    !file.exists(tryCatch(.wri_extdata("overview_health.csv"), error = function(e) "")),
    "overview_health.csv not generated yet"
  )
  h <- .wri_overview_health(refresh = TRUE)
  expect_true(all(c("id", "factor", "level", "rel_to_native") %in% names(h)))
  expect_true(all(h$level == log2(h$factor) - 1))
  expect_true(all(h$level >= 0 & h$level <= 6))
  # WRI_score is healthy at every measured level (SPEC section 8)
  expect_true(all(h$rel_to_native[h$id == "WRI_score"] >= 0.9))
})

test_that("a missing overview health table gives an actionable error", {
  old <- .wri_env$overview_health
  .wri_env$overview_health <- NULL
  withr::defer(.wri_env$overview_health <- old)
  testthat::local_mocked_bindings(
    .wri_extdata = function(file) stop("not found"),
    .package = "firex"
  )
  expect_error(.wri_overview_health(refresh = TRUE), "overview_health.csv")
  expect_error(.wri_overview_health(refresh = TRUE), "res = NULL", fixed = TRUE)
})

# Level status -------------------------------------------------------------------

test_that("unmeasured levels inherit usability only from a usable coarser level", {
  h <- fake_health()

  healthy <- .wri_overview_status("water_status", h)
  expect_equal(healthy$level, 0:6)
  expect_equal(healthy$factor, c(2L, 4L, 8L, 16L, 32L, 64L, 128L))
  expect_true(all(healthy$status == "usable"))

  eroded <- .wri_overview_status("air_quality_domain_score", h)
  expect_equal(eroded$status[1:3], rep("unknown", 3))
  expect_equal(eroded$status[4:7], rep("eroded", 4))

  mixed <- .wri_overview_status("natural_habitats_status", h)
  expect_equal(mixed$status, c(rep("usable", 4), rep("eroded", 3)))

  # a layer missing from the table is unknown everywhere
  expect_true(all(.wri_overview_status("species_status", h)$status == "unknown"))
})

# Overview choice ---------------------------------------------------------------

test_that(".wri_pick_overview picks the coarsest usable level not coarser than needed", {
  h <- fake_health()

  p <- .wri_pick_overview("WRI_score", 32, health = h)
  expect_equal(p$level, 4L)
  expect_equal(p$factor, 32L)
  expect_true(p$usable)

  # 40x needed: 32x is the coarsest level that is not coarser than that
  expect_equal(.wri_pick_overview("WRI_score", 40, health = h)$factor, 32L)
  # 8x: not measured but inferred usable from the coarser levels
  expect_equal(.wri_pick_overview("WRI_score", 8, health = h)$level, 2L)
  # 11.1x (res = 1000 m): 8x
  expect_equal(.wri_pick_overview("WRI_score", 1000 / 90, health = h)$factor, 8L)
  # far coarser than any overview: the coarsest
  expect_equal(.wri_pick_overview("WRI_score", 1000, health = h)$level, 6L)
  # mixed layer: only up to 16x is usable
  expect_equal(.wri_pick_overview("natural_habitats_status", 128, health = h)$factor, 16L)
})

test_that(".wri_pick_overview falls back to native when no level is usable", {
  h <- fake_health()
  native <- .wri_pick_overview("air_quality_domain_score", 64, health = h)
  expect_true(is.na(native$level))
  expect_equal(native$factor, 1L)
  expect_true(native$usable)

  for (f in list(1, 1.9, NA_real_, numeric())) {
    expect_true(is.na(.wri_pick_overview("WRI_score", f, health = h)$level))
  }

  forced <- .wri_pick_overview("air_quality_domain_score", 64,
                               allow_unusable = TRUE, health = h)
  expect_equal(forced$level, 5L)
  expect_false(forced$usable)
  expect_equal(forced$status, "eroded")
})

test_that("the over-budget fallback reads the finest overview that fits", {
  h <- fake_health()
  n <- 3.03e9  # the whole grid at 90 m

  fb <- .wri_fallback_overview("air_quality_domain_score", 32, n, 2.5e8, health = h)
  expect_equal(fb$factor, 4L)          # 3.03e9 / 16 = 1.9e8 fits, / 4 does not
  expect_equal(fb$status, "unknown")
  expect_equal(fb$nearest_measured$res_m, 1440)

  fb2 <- .wri_fallback_overview("air_quality_domain_score", 32, n, 5e7, health = h)
  expect_equal(fb2$factor, 8L)

  # nothing fits: the coarsest allowed level
  fb3 <- .wri_fallback_overview("air_quality_domain_score", 32, n, 10, health = h)
  expect_equal(fb3$factor, 32L)
  expect_equal(fb3$rel_to_native, 0.0026)

  # no overview can help a < 2x target
  expect_null(.wri_fallback_overview("air_quality_domain_score", 1.5, n, 10, health = h))
})

test_that("the fallback warning names the coverage loss", {
  h <- fake_health()
  fb <- .wri_fallback_overview("air_quality_domain_score", 32, 3.03e9, 2.5e8, health = h)
  msg <- .wri_fallback_warning("air_quality_domain_score", fb, 3.03e9, 2.5e8)
  expect_match(msg, "air_quality_domain_score", fixed = TRUE)
  expect_match(msg, "360 m overview", fixed = TRUE)
  expect_match(msg, "not measured", fixed = TRUE)
  expect_match(msg, "2% of valid cells", fixed = TRUE)
  expect_match(msg, "firex.max_read_cells", fixed = TRUE)

  fb3 <- .wri_fallback_overview("air_quality_domain_score", 32, 3.03e9, 10, health = h)
  expect_match(.wri_fallback_warning("x", fb3, 3.03e9, 10), "keeps about 0%")
})

# Resolution arguments ---------------------------------------------------------

test_that("res is normalised and validated", {
  expect_null(.wri_check_res(NULL))
  expect_null(.wri_check_res("native"))
  expect_equal(.wri_check_res("auto"), "auto")
  expect_equal(.wri_check_res(" AUTO "), "auto")
  expect_equal(.wri_check_res(90), 90)
  expect_equal(.wri_check_res(1000L), 1000)
  expect_error(.wri_check_res(30), "at least 90")
  for (bad in list("fast", c(100, 200), NA, NA_real_, Inf, TRUE, list(100))) {
    expect_error(.wri_check_res(bad), "`res` must be", info = deparse(bad))
  }
})

test_that("res = 'auto' picks the smallest power of two within firex.max_cells", {
  expect_equal(.wri_auto_factor(1e6, 4e6), 1L)
  expect_equal(.wri_auto_factor(4e6, 4e6), 1L)
  expect_equal(.wri_auto_factor(4e6 + 1, 4e6), 2L)
  whole <- .wri_native_cells(.wri_grid_extent())
  expect_equal(whole, 52355 * 57865)
  expect_equal(.wri_auto_factor(whole, 4e6), 32L)
  expect_lte(whole / 32^2, 4e6)
  expect_gt(whole / 16^2, 4e6)
  expect_equal(.wri_auto_factor(whole, 10), 128L)  # capped at the coarsest overview
  withr::local_options(firex.max_cells = 1e5)
  expect_equal(.wri_auto_factor(whole), 128L)
  withr::local_options(firex.max_cells = "lots")
  expect_error(.wri_auto_factor(whole), "firex.max_cells")
})

test_that("output grids snap outward and align with the WRI grid origin", {
  w <- terra::ext(-2200123, -2100456, 1950789, 2050999)
  for (tres in c(180, 900, 1000, 2880)) {
    e <- .wri_snap_extent(w, tres)
    off <- c((e$xmin - .wri_grid$xmin) / tres, (e$xmax - .wri_grid$xmin) / tres,
             (.wri_grid$ymax - e$ymin) / tres, (.wri_grid$ymax - e$ymax) / tres)
    expect_equal(unname(off), round(unname(off)), tolerance = 1e-9, info = tres)
    expect_true(e$xmin <= w$xmin && e$xmax >= w$xmax, info = tres)
    expect_true(e$ymin <= w$ymin && e$ymax >= w$ymax, info = tres)
    expect_lt(e$xmax - e$xmin - (w$xmax - w$xmin), 2 * tres)
    tm <- .wri_template(e, tres)
    expect_equal(terra::res(tm), c(tres, tres))
  }
  # an already aligned window is unchanged
  a <- terra::ext(.wri_grid$xmin + 900, .wri_grid$xmin + 9000,
                  .wri_grid$ymax - 9000, .wri_grid$ymax - 900)
  expect_equal(as.vector(.wri_snap_extent(a, 900)), as.vector(a))
})

# Plans ----------------------------------------------------------------------------

test_that("read plans choose native, overview or aggregated native reads", {
  local_fake_health()
  small <- list(window = terra::ext(-2200000, -2150000, 2000000, 2050000))

  expect_equal(.wri_plan_read("WRI_score", NULL, NULL)$kind, "lazy")
  expect_equal(.wri_plan_read("WRI_score", small, NULL)$kind, "native")
  expect_equal(.wri_plan_read("WRI_score", small, 90)$kind, "native")
  # small area: auto keeps native cells
  expect_equal(.wri_plan_read("WRI_score", small, "auto")$kind, "native")

  west <- .wri_plan_read("WRI_score", NULL, "auto")
  expect_equal(west$kind, "coarse")
  expect_equal(west$tres, 2880)
  expect_equal(west$source$level, 4L)
  expect_null(west$warning)

  # eroded layer, small area: average native cells, no warning
  aq <- .wri_plan_read("air_quality_domain_score", small, 1000)
  expect_equal(aq$kind, "coarse")
  expect_true(is.na(aq$source$level))
  expect_null(aq$warning)

  # eroded layer, whole West: over budget -> finest overview that fits + warning
  aqw <- .wri_plan_read("air_quality_domain_score", NULL, "auto")
  expect_equal(aqw$source$factor, 4L)
  expect_match(aqw$warning, "coverage", fixed = TRUE)
  expect_lte(aqw$read_cells, 2.5e8)

  withr::local_options(firex.max_read_cells = 5e7)
  expect_equal(.wri_plan_read("air_quality_domain_score", NULL, "auto")$source$factor, 8L)
  withr::local_options(firex.max_read_cells = -1)
  expect_error(.wri_plan_read("air_quality_domain_score", NULL, "auto"),
               "firex.max_read_cells")
})
