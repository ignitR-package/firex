# Place profiles and comparisons (module D). Offline: wri_get() is replaced
# by a mock that returns synthetic layers on the WRI grid.

# Polygon covering the default fake_wri_raster() extent
fake_area <- function(name = "Test area") {
  v <- terra::vect(
    "POLYGON((-2200000 1950000, -2195500 1950000, -2195500 1953600, -2200000 1953600, -2200000 1950000))",
    crs = "EPSG:5070"
  )
  v$name <- name
  v
}

# Mock fetch: records the call, returns synthetic layers named by id
mock_fetch <- function(env) {
  function(ids, aoi = NULL, aoi_crs = NULL, res = NULL, mask = TRUE,
           quiet = TRUE) {
    env$calls <- c(env$calls, list(list(ids = ids, aoi = aoi, res = res,
                                        mask = mask)))
    fake_wri_raster(ids)
  }
}

test_that("wri_profile returns the documented structure", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  expect_s3_class(p, "wri_profile")
  expect_s3_class(p, "data.frame")
  expect_true(all(c("place", "domain", "domain_label", "dimension", "id",
                    "mean", "median", "q25", "q75", "west_median",
                    "diff_vs_west", "n_cells", "units", "scale",
                    "computed") %in% names(p)))
  expect_equal(unique(p$place), "Test area")
  # one fetch, res = "auto", masked to the geometry
  expect_length(rec$calls, 1L)
  expect_equal(rec$calls[[1]]$res, "auto")
  expect_true(rec$calls[[1]]$mask)
  expect_s4_class(rec$calls[[1]]$aoi, "SpatVector")
  expect_true("WRI_score" %in% rec$calls[[1]]$ids)
  expect_false(any(grepl("_test$", rec$calls[[1]]$ids))) # no experimental

  # WRI score first, then domains in the fixed WRI order
  ds <- p[p$dimension == "domain_score", ]
  expect_equal(ds$domain[1], "wri")
  expect_equal(ds$domain_label[1], "WRI score")
  dom <- unique(ds$domain[-1])
  expect_equal(dom, .wri_domain_ids[.wri_domain_ids %in% dom])
  # dimensions grouped in WRI order
  expect_equal(unique(p$dimension),
               intersect(c("domain_score", "status", "resistance",
                           "resilience"), p$dimension))
  expect_equal(attr(p, "res"), 90)
})

test_that("profile values are on 0-100 and match the raster", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  r <- fake_wri_raster(rec$calls[[1]]$ids)

  row <- p[p$id %in% "water_status", ]
  v <- terra::values(r[["water_status"]], mat = FALSE)
  v <- v[!is.na(v)]
  expect_equal(row$scale, 100)
  expect_equal(row$units, "indicator 0-1")
  expect_equal(row$mean, mean(v) * 100)
  expect_equal(row$median, stats::median(v) * 100)
  expect_equal(row$q25, unname(stats::quantile(v, 0.25)) * 100)
  expect_equal(row$n_cells, length(v))

  wri <- p[p$id %in% "WRI_score", ]
  w <- terra::values(r[["WRI_score"]], mat = FALSE)
  expect_equal(wri$scale, 1)
  expect_equal(wri$mean, mean(w, na.rm = TRUE))
  expect_true(all(p$mean >= 0 & p$mean <= 100, na.rm = TRUE))
})

test_that("profile joins West medians (scaled) and differences", {
  skip_if_not(file.exists(.wri_extdata("wri_benchmarks.csv")))
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  b <- wri_benchmarks()
  real <- !p$computed
  expect_equal(p$west_median[real],
               b$median[match(p$id[real], b$id)] * p$scale[real])
  expect_equal(p$diff_vs_west, p$mean - p$west_median)
  expect_true(all(p$west_percentile[real] >= 0 &
                    p$west_percentile[real] <= 100))
})

test_that("sense of place: sub-domain rows plus a computed combined row", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  r <- fake_wri_raster(rec$calls[[1]]$ids)
  sop <- p[p$domain == "sense_of_place" & p$dimension == "domain_score", ]
  expect_equal(nrow(sop), 3L)
  expect_equal(sop$computed, c(TRUE, FALSE, FALSE))
  expect_true(is.na(sop$id[1]))
  expect_equal(sop$subdomain[-1], c("iconic_places", "iconic_species"))
  expect_equal(sop$domain_label, c("Sense of place", "Iconic places",
                                   "Iconic species"))
  # combined row = cell-wise mean of the two sub-domain scores
  m <- terra::values(r[[c("sense_of_place_iconic_places_domain_score",
                          "sense_of_place_iconic_species_domain_score")]])
  cell <- rowMeans(m, na.rm = TRUE)
  cell <- cell[is.finite(cell)]
  expect_equal(sop$mean[1], mean(cell))
  expect_equal(sop$n_cells[1], length(cell))
  expect_true(is.na(sop$west_median[1]))
})

test_that("include selects dimensions; WRI score always present", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), include = "Domain score", quiet = TRUE)
  expect_equal(unique(p$dimension), "domain_score")
  expect_true("WRI_score" %in% p$id)
  expect_true(all(grepl("domain_score$|^WRI_score$", rec$calls[[1]]$ids)))
  p2 <- wri_profile(fake_area(), include = "resilience", quiet = TRUE)
  expect_setequal(unique(p2$dimension), c("domain_score", "resilience"))
  expect_equal(p2$id[p2$dimension == "domain_score"], "WRI_score")
  expect_error(wri_profile(fake_area(), include = "bogus", quiet = TRUE),
               "Unknown dimension")
})

test_that("wri_profile resolves place names offline and names the place", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile("Butte County, CA", quiet = TRUE)
  expect_equal(unique(p$place), "Butte County, CA")
  expect_equal(terra::geomtype(rec$calls[[1]]$aoi), "polygons")
  p2 <- wri_profile(fake_area(), name = "My land", quiet = TRUE)
  expect_equal(unique(p2$place), "My land")
  expect_message(wri_profile(fake_area()), "fetching")
})

test_that("wri_profile can summarise a raster you already have", {
  r <- fake_wri_raster(c("WRI_score", "water_domain_score", "water_status",
                         "not_a_wri_layer"))
  p <- wri_profile(NULL, raster = r, name = "Given")
  expect_equal(p$id, c("WRI_score", "water_domain_score", "water_status"))
  # masked to a smaller place
  half <- terra::vect(
    "POLYGON((-2200000 1950000, -2198000 1950000, -2198000 1953600, -2200000 1953600, -2200000 1950000))",
    crs = "EPSG:5070")
  ph <- wri_profile(half, raster = r, quiet = TRUE)
  expect_true(ph$n_cells[1] < p$n_cells[1])
  expect_error(wri_profile(NULL, raster = r[[4]]), "none of the profile")
})

test_that("wri_profile argument errors are helpful", {
  expect_error(wri_profile(), "Give a place")
  expect_error(wri_profile(c("Oregon", "Idaho")), "wri_compare")
  pts <- terra::vect(cbind(-120, 40), crs = "EPSG:4326")
  expect_error(wri_profile(pts, quiet = TRUE), "needs an area")
  expect_error(wri_profile(fake_area(), name = 1:2), "single string")
})

test_that("print.wri_profile shows a text scorecard (UTF-8 and ASCII)", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  local_mocked_bindings(.wri_utf8 = function() TRUE)
  out <- capture.output(res <- print(p))
  expect_identical(res, p)
  expect_match(out[1], "Test area")
  expect_true(any(grepl("WRI score", out)))
  expect_true(any(grepl("█", out)))
  expect_true(any(grepl("▲|▼", out)))
  expect_true(any(grepl("Domain score", out)))
  expect_true(any(grepl("(cell-wise mean of sub-domains)", out, fixed = TRUE)))
  # sub-domains are indented only under the combined sense-of-place row
  expect_true(any(grepl("^    Iconic places", out)))   # under Sense of place
  expect_true(any(grepl("^  Iconic species", out)))   # status: no parent row

  local_mocked_bindings(.wri_utf8 = function() FALSE)
  ascii <- capture.output(print(p))
  expect_true(any(grepl("#", ascii, fixed = TRUE)))
  expect_false(any(grepl("[^ -~]", ascii)))
})

test_that("plot.wri_profile hands native units to the viz module", {
  skip_if_not_installed("ggplot2")
  skip_if_not(exists("wri_plot_profile", mode = "function"))
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  p <- wri_profile(fake_area(), quiet = TRUE)
  nat <- .wri_profile_native(p)
  st <- nat$id %in% "water_status"
  expect_equal(nat$mean[st], p$mean[st] / 100)
  expect_equal(nat$mean[!st & p$scale == 1], p$mean[!st & p$scale == 1])
  expect_s3_class(plot(p), "ggplot")
  expect_s3_class(plot(p, type = "scorecard"), "ggplot")
  expect_false(inherits(as.data.frame(p), "wri_profile"))
})

test_that("wri_compare stacks profiles with a place column", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  areas <- rbind(fake_area("Alpha"), fake_area("Beta"))
  cmp <- wri_compare(areas, include = "domain_score", quiet = TRUE)
  expect_s3_class(cmp, "wri_comparison")
  expect_equal(unique(cmp$place), c("Alpha", "Beta"))
  expect_length(rec$calls, 2L)
  expect_equal(sum(cmp$place == "Alpha"), sum(cmp$place == "Beta"))
  out <- capture.output(print(cmp))
  expect_match(out[1], "2 places")
  expect_true(any(grepl("Highest WRI score", out)))
  expect_false(inherits(as.data.frame(cmp), "wri_comparison"))
})

test_that("wri_compare works with names, lists and one shared raster", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  cmp <- wri_compare(c("Butte County, CA", "Butte County, CA"),
                     include = "domain_score", quiet = TRUE)
  expect_equal(unique(cmp$place), c("Butte County, CA", "Butte County, CA #1"))

  lst <- wri_compare(list(North = fake_area(), South = fake_area()),
                     include = "domain_score", quiet = TRUE)
  expect_equal(unique(lst$place), c("North", "South"))

  # with a shared raster nothing is fetched
  rec$calls <- NULL
  r <- fake_wri_raster(c("WRI_score", "water_domain_score"))
  halves <- terra::vect(c(
    "POLYGON((-2200000 1950000, -2198000 1950000, -2198000 1953600, -2200000 1953600, -2200000 1950000))",
    "POLYGON((-2198000 1950000, -2195500 1950000, -2195500 1953600, -2198000 1953600, -2198000 1950000))"
  ), crs = "EPSG:5070")
  halves$name <- c("W", "E")
  sh <- wri_compare(halves, raster = r, quiet = TRUE)
  expect_null(rec$calls)
  expect_equal(unique(sh$place), c("W", "E"))
  expect_error(wri_compare(halves, name = "x"), "named automatically")
  expect_error(wri_compare(NULL), "Give places")
})

test_that("plot.wri_comparison delegates to wri_plot_compare", {
  skip_if_not_installed("ggplot2")
  skip_if_not(exists("wri_plot_compare", mode = "function"))
  r <- fake_wri_raster(c("WRI_score", "water_domain_score",
                         "species_domain_score"))
  halves <- rbind(fake_area("A"), fake_area("B"))
  cmp <- wri_compare(halves, raster = r, quiet = TRUE)
  expect_s3_class(plot(cmp), "ggplot")
})

test_that("wri_profile warns about dimensions without layers and empty areas", {
  rec <- new.env()
  local_mocked_bindings(.wri_analysis_fetch = mock_fetch(rec))
  expect_warning(p <- wri_profile(fake_area(), include = "recovery",
                                  quiet = TRUE),
                 "No domain-level layers.*recovery")
  expect_equal(p$domain, "wri")
  r <- fake_wri_raster(c("WRI_score", "water_domain_score")) * NA
  names(r) <- c("WRI_score", "water_domain_score")
  expect_warning(wri_profile(fake_area(), raster = r, quiet = TRUE),
                 "No WRI data inside Test area")
})
