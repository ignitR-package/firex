# Analysis helpers (module D). All offline: synthetic rasters on the WRI grid
# (fake_wri_raster) and mocked fetches.

# A 2-feature polygon layer splitting the default fake raster in two
fake_halves <- function() {
  # fake_wri_raster(): x -2200000 .. -2195500, y 1950000 .. 1953600
  v <- terra::vect(c(
    "POLYGON((-2200000 1950000, -2198000 1950000, -2198000 1953600, -2200000 1953600, -2200000 1950000))",
    "POLYGON((-2198000 1950000, -2195500 1950000, -2195500 1953600, -2198000 1953600, -2198000 1950000))"
  ), crs = "EPSG:5070")
  v$name <- c("West part", "East part")
  v
}

# --- wri_benchmarks -----------------------------------------------------------

test_that("wri_benchmarks reads the bundled table with the documented columns", {
  skip_if_not(file.exists(.wri_extdata("wri_benchmarks.csv")))
  b <- wri_benchmarks(refresh = TRUE)
  expect_s3_class(b, "data.frame")
  expect_true(all(c("id", "n", "mean", "sd", "min", "q10", "q25", "median",
                    "q75", "q90", "max") %in% names(b)))
  expect_true("WRI_score" %in% b$id)
  expect_true(is.numeric(b$median))
  w <- b[b$id == "WRI_score", ]
  expect_true(w$min <= w$q25 && w$q25 <= w$median && w$median <= w$q75 &&
                w$q75 <= w$max)
  # cached in the package environment
  expect_identical(.wri_env$benchmarks, b)
  sub <- wri_benchmarks(c("water_domain_score", "wri_score"))
  expect_equal(sub$id, c("water_domain_score", "WRI_score"))
})

test_that("wri_benchmarks gives a clear error when the file is missing", {
  old <- .wri_env$benchmarks
  on.exit(assign("benchmarks", old, envir = .wri_env), add = TRUE)
  .wri_env$benchmarks <- NULL
  local_mocked_bindings(.wri_extdata = function(file) {
    stop("firex data file not found: ", file, call. = FALSE)
  })
  expect_error(wri_benchmarks(), "wri_benchmarks.csv\\) is missing")
  # helpers that only need a median degrade to NA instead of failing
  expect_true(is.na(.wri_west_median("WRI_score")))
})

# --- wri_stats ----------------------------------------------------------------

test_that("wri_stats matches base R per layer", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  s <- wri_stats(r)
  expect_equal(s$layer, c("WRI_score", "water_status"))
  expect_named(s, c("layer", "n_cells", "n_valid", "pct_valid", "mean", "sd",
                    "min", "q10", "q25", "q50", "q75", "q90", "max",
                    "sampled"))
  v <- terra::values(r[[2]], mat = FALSE)
  v <- v[!is.na(v)]
  expect_equal(s$n_cells[2], terra::ncell(r))
  expect_equal(s$n_valid[2], length(v))
  expect_equal(s$pct_valid[2], 100 * length(v) / terra::ncell(r))
  expect_equal(s$mean[2], mean(v))
  expect_equal(s$sd[2], stats::sd(v))
  expect_equal(s$q25[2], unname(stats::quantile(v, 0.25)))
  expect_equal(c(s$min[2], s$max[2]), range(v))
  expect_false(any(s$sampled))
})

test_that("wri_stats is exact for counts/mean when quantiles are sampled", {
  r <- fake_wri_raster("WRI_score")
  s <- wri_stats(r, max_cells = 200)
  v <- terra::values(r, mat = FALSE)
  v <- v[!is.na(v)]
  expect_true(s$sampled)
  expect_equal(s$n_valid, length(v))
  expect_equal(s$mean, mean(v), tolerance = 1e-8)
  expect_equal(s$q50, stats::median(v), tolerance = 0.05 * diff(range(v)))
})

test_that("wri_stats accepts numerics, custom probs and validates", {
  s <- wri_stats(c(10, 20, 30, NA), probs = c(0.5, 0.025))
  expect_equal(s$n_cells, 4)
  expect_equal(s$n_valid, 3)
  expect_true(all(c("q2.5", "q50") %in% names(s)))
  expect_equal(s$q50, 20)
  e <- wri_stats(c(NA_real_, NA_real_))
  expect_equal(e$n_valid, 0)
  expect_true(is.na(e$mean))
  expect_error(wri_stats(r <- fake_wri_raster(), probs = 2), "between 0 and 1")
  expect_error(wri_stats("a"), "SpatRaster")
})

# --- wri_extract --------------------------------------------------------------

test_that("wri_extract summarises polygons into a tidy table", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  v <- fake_halves()
  out <- wri_extract(r, v)
  expect_named(out, c("place", "layer", "value", "n_cells"))
  expect_equal(out$place, rep(c("West part", "East part"), each = 2))
  expect_equal(out$layer, rep(c("WRI_score", "water_status"), 2))
  # hand computation for the first polygon / layer
  m <- terra::mask(terra::crop(r[[1]], v[1]), v[1])
  vals <- terra::values(m, mat = FALSE)
  vals <- vals[!is.na(vals)]
  expect_equal(out$value[1], mean(vals))
  expect_equal(out$n_cells[1], length(vals))
  # other summaries
  med <- wri_extract(r, v, fun = "median")
  expect_equal(med$value[1], stats::median(vals))
  cnt <- wri_extract(r, v, fun = function(z) sum(z > 50), ids = "WRI_score")
  expect_equal(cnt$value[1], sum(vals > 50))
  expect_equal(unique(cnt$layer), "WRI_score")
})

test_that("wri_extract reads values at points", {
  r <- fake_wri_raster("WRI_score")
  pts <- data.frame(lon = c(-2199955, -2100000), lat = c(1953555, 1952000))
  out <- wri_extract(r, pts, aoi_crs = 5070)
  expect_equal(nrow(out), 2L)
  expect_equal(out$value[1], terra::values(r, mat = FALSE)[1])
  expect_equal(out$n_cells, c(1L, 0L)) # second point is off the raster
  expect_true(is.na(out$value[2]))
  # unnamed points are labelled by their lon/lat
  expect_match(out$place[1], "^-?[0-9.]+, -?[0-9.]+$")
  named <- terra::vect(cbind(-2199955, 1953555), crs = "EPSG:5070")
  named$name <- "Site A"
  expect_equal(wri_extract(r, named)$place, "Site A")
})

test_that("wri_extract fetches per place when x is NULL", {
  calls <- list()
  local_mocked_bindings(.wri_analysis_fetch = function(ids, aoi = NULL, ...,
                                                       res = NULL,
                                                       mask = TRUE) {
    calls[[length(calls) + 1L]] <<- list(ids = ids, aoi = aoi, res = res,
                                         mask = mask)
    fake_wri_raster(ids)
  })
  out <- wri_extract(NULL, fake_halves(), ids = "wri_score", res = "auto")
  expect_equal(length(calls), 2L)
  expect_equal(calls[[1]]$ids, "WRI_score")
  expect_equal(calls[[1]]$res, "auto")
  expect_true(calls[[1]]$mask)
  expect_s4_class(calls[[1]]$aoi, "SpatVector")
  expect_equal(out$place, c("West part", "East part"))
  v <- terra::values(fake_wri_raster(), mat = FALSE)
  expect_equal(out$value[1], mean(v, na.rm = TRUE))
  expect_equal(out$n_cells[1], sum(!is.na(v)))
})

test_that("wri_extract resolves place names (bundled boundaries, offline)", {
  local_mocked_bindings(.wri_analysis_fetch = function(ids, aoi = NULL, ...) {
    fake_wri_raster(ids)
  })
  out <- wri_extract(NULL, "Butte County, CA", ids = "WRI_score")
  expect_equal(out$place, "Butte County, CA")
  expect_true(is.finite(out$value))
})

test_that("wri_extract validates its arguments", {
  r <- fake_wri_raster()
  expect_error(wri_extract(NULL, fake_halves()), "ids")
  expect_error(wri_extract(r, fake_halves(), fun = "mode"), "`fun` must be")
  expect_error(wri_extract(r, fake_halves(), ids = "water_status"),
               "not in `x`")
  expect_error(wri_extract(r, NULL), "required")
  expect_error(wri_extract(r, fake_halves(), fun = function(z) range(z)),
               "single number")
})

# --- wri_classify -------------------------------------------------------------

test_that("wri_classify creates labelled classes with the default breaks", {
  r <- fake_wri_raster("WRI_score")
  k <- wri_classify(r)
  expect_true(terra::is.factor(k))
  expect_equal(names(k), "WRI_score")
  lv <- terra::levels(k)[[1]]
  expect_equal(lv$value, 1:5)
  expect_equal(lv[[2]], c("Very low", "Low", "Moderate", "High", "Very high"))
  v <- terra::values(r, mat = FALSE)
  kv <- terra::values(k, mat = FALSE)
  expected <- as.integer(cut(v, c(0, 20, 40, 60, 80, 100),
                             include.lowest = TRUE, right = TRUE))
  expect_equal(kv, expected)
})

test_that("wri_classify rescales breaks for 0-1 layers", {
  r100 <- fake_wri_raster("WRI_score")
  r01 <- r100 / 100
  names(r01) <- "water_status"
  k100 <- wri_classify(r100)
  k01 <- wri_classify(r01)
  expect_equal(terra::values(k01, mat = FALSE),
               terra::values(k100, mat = FALSE))
  # explicit 0-1 breaks are used as given
  k2 <- wri_classify(r01, breaks = c(0, 0.5, 1), labels = c("lo", "hi"))
  expect_equal(terra::levels(k2)[[1]][[2]], c("lo", "hi"))
  # multi-layer input keeps names and levels per layer
  both <- wri_classify(c(r100, r01))
  expect_equal(names(both), c("WRI_score", "water_status"))
  expect_length(terra::levels(both), 2L)
})

test_that("wri_classify quantile classes and label handling", {
  r <- fake_wri_raster("WRI_score")
  k <- wri_classify(r, breaks = 4)
  tab <- table(terra::values(k, mat = FALSE))
  expect_equal(length(tab), 4L)
  expect_true(max(tab) - min(tab) <= 0.05 * sum(tab))
  expect_match(terra::levels(k)[[1]][[2]][1], "-")
  # auto labels for a non-default number of classes
  k3 <- wri_classify(r, breaks = c(0, 50, 100))
  expect_equal(terra::levels(k3)[[1]][[2]], c("0-50", "50-100"))
  expect_error(wri_classify(r, breaks = c(0, 50, 100),
                            labels = c("a", "b", "c")), "one label per class")
  expect_error(wri_classify(r, breaks = c(50, 0)), "increasing")
  expect_error(wri_classify(r, breaks = 1), ">= 2")
  # values outside the breaks become NA
  ko <- wri_classify(r, breaks = c(0, 50), labels = "lower half")
  expect_true(all(is.na(terra::values(ko)[terra::values(r) > 50])))
})

# --- wri_hotspots -------------------------------------------------------------

test_that("wri_hotspots flags about `prob` of the cells", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  h <- wri_hotspots(r, prob = 0.1)
  expect_equal(names(h), names(r))
  share <- terra::global(h, "notNA")[, 1] / terra::global(r, "notNA")[, 1]
  expect_true(all(abs(share - 0.1) < 0.01))
  thr <- attr(h, "threshold")
  hv <- terra::values(h[[1]], mat = FALSE)
  rv <- terra::values(r[[1]], mat = FALSE)
  expect_true(all(rv[!is.na(hv)] <= thr[1]))
  expect_true(all(unique(hv[!is.na(hv)]) == 1))

  hi <- wri_hotspots(r[[1]], prob = 0.25, direction = "high")
  expect_true(all(rv[!is.na(terra::values(hi, mat = FALSE))] >=
                    attr(hi, "threshold")))
  share_hi <- terra::global(hi, "notNA")[1, 1] / terra::global(r[[1]], "notNA")[1, 1]
  expect_equal(share_hi, 0.25, tolerance = 0.02)
})

test_that("wri_hotspots can return dissolved polygons", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  p <- wri_hotspots(r, prob = 0.2, as_polygons = TRUE)
  expect_s4_class(p, "SpatVector")
  expect_equal(nrow(p), 2L)
  expect_equal(p$layer, names(r))
  expect_true(all(c("direction", "prob", "threshold", "area_km2") %in%
                    names(p)))
  # area ~ 20% of the valid cells (90 m cells = 0.0081 km2)
  n_valid <- terra::global(r[[1]], "notNA")[1, 1]
  expect_equal(p$area_km2[1], 0.2 * n_valid * 0.0081, tolerance = 0.05)
})

test_that("wri_hotspots validates arguments", {
  r <- fake_wri_raster()
  expect_error(wri_hotspots(r, prob = 0), "between 0 and 1")
  expect_error(wri_hotspots(r, prob = 1.5), "between 0 and 1")
  expect_error(wri_hotspots(r, direction = "middle"))
  expect_error(wri_hotspots(r, as_polygons = NA), "TRUE or FALSE")
  expect_error(wri_hotspots(1:3), "SpatRaster")
})

# --- wri_relative -------------------------------------------------------------

test_that("wri_relative subtracts the West-wide median per layer", {
  skip_if_not(file.exists(.wri_extdata("wri_benchmarks.csv")))
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  b <- wri_benchmarks()
  rel <- wri_relative(r)
  expect_equal(names(rel), names(r))
  meds <- b$median[match(names(r), b$id)]
  expect_equal(unname(attr(rel, "benchmark")), meds)
  expect_equal(terra::values(rel), sweep(terra::values(r), 2, meds),
               ignore_attr = TRUE)
})

test_that("wri_relative aoi benchmark and unknown layers", {
  r <- fake_wri_raster("WRI_score")
  rel <- wri_relative(r, "aoi")
  expect_equal(stats::median(terra::values(rel), na.rm = TRUE), 0)
  odd <- r
  names(odd) <- "my_layer"
  expect_error(wri_relative(odd), "No West-wide benchmark")
  expect_s4_class(wri_relative(odd, "aoi"), "SpatRaster")
})

# --- wri_correlation ----------------------------------------------------------

test_that("wri_correlation is symmetric with a unit diagonal", {
  r <- fake_wri_raster(c("WRI_score", "water_status", "species_status"))
  r[[3]] <- r[[1]] / 100 * 0.7 + r[[2]] * 0.3
  names(r) <- c("WRI_score", "water_status", "species_status")
  cm <- wri_correlation(r)
  expect_s3_class(cm, "wri_correlation")
  m <- unclass(cm)
  attributes(m) <- attributes(m)[c("dim", "dimnames")]
  expect_equal(m, t(m))
  expect_equal(unname(diag(m)), rep(1, 3))
  expect_equal(rownames(m), names(r))
  expect_equal(attr(cm, "method"), "spearman")
  expect_true(attr(cm, "n") > 0)
  expect_true(m[1, 3] > 0.5)
  # matches stats::cor on the same cells (all cells are sampled here)
  vals <- terra::values(r)
  expect_equal(m[1, 2], stats::cor(vals[, 1], vals[, 2],
                                   use = "pairwise.complete.obs",
                                   method = "spearman"))
})

test_that("wri_correlation methods, data frames and errors", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  expect_equal(attr(wri_correlation(r, "pearson"), "method"), "pearson")
  k <- wri_correlation(r, "kendall", sample = 400)
  expect_equal(attr(k, "method"), "kendall")
  df <- wri_correlation(data.frame(a = 1:10, b = (1:10)^2, c = letters[1:10]))
  expect_equal(dim(df), c(2L, 2L))
  expect_equal(df[1, 2], 1)
  expect_error(wri_correlation(r[[1]]), "at least 2 layers")
  const <- c(r[[1]], r[[1]] * 0 + 1)
  names(const) <- c("a", "b")
  expect_warning(cc <- wri_correlation(const), "without variation")
  expect_true(is.na(cc[1, 2]))
})

test_that("print.wri_correlation is compact and returns invisibly", {
  cm <- wri_correlation(fake_wri_raster(c("WRI_score", "water_status")))
  out <- capture.output(res <- print(cm))
  expect_identical(res, cm)
  expect_match(out[1], "Spearman correlation of 2 layers")
  expect_true(any(grepl("\\[1\\] WRI_score", out)))
})

test_that("plot.wri_correlation delegates to wri_plot_correlation", {
  skip_if_not_installed("ggplot2")
  skip_if_not(exists("wri_plot_correlation", mode = "function"))
  cm <- wri_correlation(fake_wri_raster(c("WRI_score", "water_status")))
  expect_s3_class(plot(cm), "ggplot")
})

# --- wri_as_df ----------------------------------------------------------------

test_that("wri_as_df keeps layer names and xy", {
  r <- fake_wri_raster(c("WRI_score", "water_status"))
  d <- wri_as_df(r)
  expect_named(d, c("x", "y", "WRI_score", "water_status"))
  expect_false(attr(d, "sampled"))
  expect_equal(nrow(d), sum(stats::complete.cases(terra::values(r))))
  d2 <- wri_as_df(r, xy = FALSE, na.rm = FALSE)
  expect_named(d2, c("WRI_score", "water_status"))
  expect_equal(nrow(d2), terra::ncell(r))
  # the contract the map module relies on
  d3 <- wri_as_df(r, na.rm = FALSE, max_cells = Inf)
  expect_equal(nrow(d3), terra::ncell(r))
})

test_that("wri_as_df samples a regular grid above max_cells", {
  r <- fake_wri_raster("WRI_score")
  d <- wri_as_df(r, na.rm = FALSE, max_cells = 500)
  expect_true(attr(d, "sampled"))
  expect_true(nrow(d) <= 500)
  expect_true(nrow(d) >= 400)
  expect_named(d, c("x", "y", "WRI_score"))
  # coordinates stay inside the raster extent
  e <- terra::ext(r)
  expect_true(all(d$x > e$xmin & d$x < e$xmax & d$y > e$ymin & d$y < e$ymax))
  expect_error(wri_as_df(r, max_cells = 0), ">= 1")
  expect_error(wri_as_df(r, xy = NA), "TRUE or FALSE")
  expect_error(wri_as_df(data.frame(a = 1)), "SpatRaster")
})

test_that("wri_classify keeps a WRI 0-1 layer on 0-1 despite overshoot", {
  # coarse overviews overshoot the valid range slightly (SPEC section 8)
  r <- terra::rast(nrows = 5, ncols = 5, xmin = 0, xmax = 450, ymin = 0,
                   ymax = 450, crs = "EPSG:5070",
                   vals = seq(0, 1.05, length.out = 25))
  names(r) <- "water_status"
  k <- wri_classify(r)
  kv <- terra::values(k, mat = FALSE)
  expect_false(anyNA(kv))                   # overshoot clamped, not dropped
  expect_equal(length(unique(kv)), 5L)      # breaks divided by 100
  expect_equal(kv[25], 5L)
  # an unknown layer with the same values is judged by its values (> 1)
  names(r) <- "my_layer"
  expect_true(all(terra::values(wri_classify(r), mat = FALSE) %in% 1L))
})
