# Regression tests for review findings in the analysis area (offline).

# --- #6: domain scores whose status is only a mask --------------------------

test_that("wri_domain_score warns when status is a presence-mask layer", {
  res <- fake_wri_raster("infrastructure_resilience")
  st <- res * 0 + 1
  names(st) <- "infrastructure_status"
  expect_warning(d <- wri_domain_score(st, res), "100 x resilience")
  expect_equal(names(d), "infrastructure_domain_score")
  # The documented way reproduces the published layer: 100 x resilience
  d2 <- expect_silent(wri_domain_score(NA, res))
  expect_equal(terra::values(d2, mat = FALSE),
               terra::values(res, mat = FALSE) * 100)

  ip <- res * 0 + 1
  names(ip) <- "sense_of_place_iconic_places_status_presence"
  expect_warning(wri_domain_score(ip, res), "iconic_places_status_presence")

  # Ordinary domains: no warning, mean(status, resilience) x 100
  ws <- fake_wri_raster(c("water_status", "water_resilience"))
  expect_silent(wri_domain_score(ws[[1]], ws[[2]]))
  expect_equal(wri_domain_score(0.8, 0.6), 70)
})

# --- #7: as.data.frame(profile) must not be scaled twice --------------------

test_that("profile data frames without the class are not rescaled twice", {
  r <- fake_wri_raster(c("WRI_score", "water_domain_score", "water_status",
                         "water_resilience"))
  p <- wri_profile(NULL, raster = r, quiet = TRUE)
  expect_true(any(p$scale == 100))

  ref <- firex:::.wri_profile_prep(p)$mean
  expect_true(all(ref <= 100 + 1e-8, na.rm = TRUE))
  expect_equal(firex:::.wri_profile_prep(as.data.frame(p))$mean, ref)
  # plot() methods hand over native units: still no double scaling
  expect_equal(firex:::.wri_profile_prep(firex:::.wri_profile_native(p))$mean,
               ref)
  # CSV round trip
  f <- withr::local_tempfile(fileext = ".csv")
  utils::write.csv(as.data.frame(p), f, row.names = FALSE)
  expect_equal(firex:::.wri_profile_prep(utils::read.csv(f))$mean, ref,
               tolerance = 1e-6)

  skip_if_not_installed("ggplot2")
  xr <- function(g) range(ggplot2::layer_data(g, 2)$x, na.rm = TRUE)
  x_plot <- xr(plot(p))
  x_df <- xr(wri_plot_profile(as.data.frame(p)))
  expect_equal(x_df, x_plot)
  expect_true(max(x_df) <= 100)

  # A frame divided by `scale` by hand (as the wri_profile() docs say) keeps
  # scale = 100 on its 0-1 rows; it must not be divided a second time.
  nat <- as.data.frame(p)
  for (cc in c("mean", "median", "q25", "q75", "west_median")) {
    nat[[cc]] <- nat[[cc]] / nat$scale
  }
  expect_true(any(nat$scale == 100))
  expect_equal(firex:::.wri_profile_prep(nat)$mean, ref)
  expect_equal(xr(wri_plot_profile(nat)), x_plot)
})

# --- #8: hotspots warn when ties inflate the flagged share -----------------

test_that("wri_hotspots warns when ties flag far more than prob", {
  r <- terra::rast(nrows = 10, ncols = 10, xmin = 0, xmax = 900, ymin = 0,
                   ymax = 900, crs = "EPSG:5070")
  terra::values(r) <- c(rep(10, 80), seq(20, 100, length.out = 20))
  names(r) <- "communities_domain_score"
  expect_warning(h <- wri_hotspots(r, prob = 0.1), "80% of cells")
  expect_equal(terra::global(h, "notNA")[[1]], 80)

  # high direction too
  r2 <- -r + 110
  names(r2) <- "communities_domain_score"
  expect_warning(wri_hotspots(r2, prob = 0.1, direction = "high"),
                 "80% of cells")

  # No ties: no warning, about prob flagged
  u <- terra::rast(nrows = 10, ncols = 10, vals = 1:100, xmin = 0,
                   xmax = 900, ymin = 0, ymax = 900, crs = "EPSG:5070")
  names(u) <- "WRI_score"
  expect_silent(h2 <- wri_hotspots(u, prob = 0.1))
  expect_equal(terra::global(h2, "notNA")[[1]], 10)
  # Small rasters: discreteness alone does not warn
  s <- terra::rast(nrows = 1, ncols = 7, vals = 1:7)
  expect_silent(wri_hotspots(s, prob = 0.1))
})

# --- #9: quantile classes keep cells beyond the sampled extremes ----------

test_that("wri_classify quantile classes leave no valid cell as NA", {
  set.seed(1)
  r <- terra::rast(nrows = 1500, ncols = 1000, vals = stats::runif(1.5e6))
  names(r) <- "x"
  k <- wri_classify(r, breaks = 4)
  expect_equal(terra::global(k, "isNA")[[1]], 0)
  tab <- terra::freq(k)
  expect_equal(sum(tab$count), terra::ncell(r))
  # labels show the real range, not Inf
  lv <- terra::levels(k)[[1]]$class
  expect_false(any(grepl("Inf", lv)))
  mm <- terra::minmax(r)
  expect_match(lv[1], paste0("^", format(signif(mm[1, 1], 3),
                                          scientific = FALSE)))
})

# --- #10: scale detection is case-insensitive ------------------------------

test_that("wri_classify treats 'wri_score' and 'Water_Domain_Score' as 0-100", {
  r <- terra::rast(nrows = 5, ncols = 5, vals = seq(0, 100, length.out = 25))
  for (nm in c("WRI_score", "wri_score", "Water_Domain_Score")) {
    names(r) <- nm
    expect_equal(firex:::.wri_layer_top(r), 100)
    tab <- terra::freq(wri_classify(r))
    expect_equal(tab$count, rep(5, 5), info = nm)
  }
})
