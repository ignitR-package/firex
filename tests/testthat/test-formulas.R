# Formulas must reproduce the WRI pipeline arithmetic exactly (SPEC section 1).

# A small raster on the WRI grid with given values
formula_rast <- function(vals, name = "lyr") {
  r <- terra::rast(nrows = 2, ncols = 3, xmin = -2e6, xmax = -2e6 + 270,
                   ymin = 2e6, ymax = 2e6 + 180, crs = "EPSG:5070")
  terra::values(r) <- vals
  names(r) <- name
  r
}

# --- wri_resilience -----------------------------------------------------------

test_that("wri_resilience matches 1 - (1 - resistance) * (1 - recovery)", {
  expect_equal(wri_resilience(0.4, 0.5), 0.7)
  expect_equal(wri_resilience(0, 0), 0)
  expect_equal(wri_resilience(1, 0.2), 1)
  expect_equal(wri_resilience(c(0.2, 0.9), c(0.5, 0.1)),
               c(1 - 0.8 * 0.5, 1 - 0.1 * 0.9))
  # recycling of a single value
  expect_equal(wri_resilience(c(0.2, 0.9, 0.5), 0.5),
               1 - (1 - c(0.2, 0.9, 0.5)) * 0.5)
})

test_that("wri_resilience propagates NA like the pipeline", {
  expect_equal(wri_resilience(c(NA, 0.5), c(0.5, NA)), c(NA_real_, NA_real_))
  expect_true(is.na(wri_resilience(NA, 0.3)))
})

test_that("wri_resilience works on rasters, cell by cell", {
  res_v <- c(0.1, 0.4, 0.8, NA, 0, 1)
  rec_v <- c(0.5, 0.5, 0.2, 0.3, NA, 0.9)
  out <- wri_resilience(formula_rast(res_v, "water_resistance"),
                        formula_rast(rec_v, "water_recovery"))
  expect_s4_class(out, "SpatRaster")
  expect_equal(names(out), "water_resilience")
  expect_equal(terra::values(out, mat = FALSE),
               1 - (1 - res_v) * (1 - rec_v))
  # raster combined with a single number
  out2 <- wri_resilience(formula_rast(res_v), 0.5)
  expect_equal(terra::values(out2, mat = FALSE), 1 - (1 - res_v) * 0.5)
  expect_equal(names(out2), "resilience")
})

test_that("wri_resilience validates inputs", {
  expect_error(wri_resilience("a", 0.5), "numeric or a terra SpatRaster")
  expect_error(wri_resilience(numeric(), 0.5), "empty")
  expect_error(wri_resilience(c(0.1, 0.2), c(0.1, 0.2, 0.3)),
               "incompatible lengths")
  expect_warning(wri_resilience(40, 0.5), "0-100 scores")
})

# --- wri_domain_score ---------------------------------------------------------

test_that("wri_domain_score = mean(status, resilience, na.rm) * 100", {
  expect_equal(wri_domain_score(0.8, 0.6), 70)
  expect_equal(wri_domain_score(NA, 0.6), 60)
  expect_equal(wri_domain_score(0.9, NA), 90)
  expect_equal(wri_domain_score(c(0.8, NA, NA), c(0.6, 0.5, NA)),
               c(70, 50, NA))
})

test_that("wri_domain_score works on rasters (and mixed inputs)", {
  st <- c(0.8, NA, 0.2, NA, 1, 0)
  rs <- c(0.6, 0.5, NA, NA, 1, 0.5)
  out <- wri_domain_score(formula_rast(st, "water_status"),
                          formula_rast(rs, "water_resilience"))
  expect_equal(names(out), "water_domain_score")
  expect_equal(terra::values(out, mat = FALSE),
               c(70, 50, 20, NA, 100, 25))
  mixed <- wri_domain_score(NA, formula_rast(rs))
  expect_equal(terra::values(mixed, mat = FALSE), rs * 100)
})

test_that("domain_score works on multi-layer rasters layer by layer", {
  st <- c(formula_rast(rep(0.2, 6), "a_status"),
          formula_rast(rep(0.8, 6), "b_status"))
  rs <- c(formula_rast(rep(0.4, 6), "a_resilience"),
          formula_rast(c(NA, 0.6, 0.6, 0.6, 0.6, 0.6), "b_resilience"))
  out <- wri_domain_score(st, rs)
  expect_equal(terra::nlyr(out), 2L)
  expect_equal(names(out), c("a_domain_score", "b_domain_score"))
  expect_equal(terra::values(out)[, 1], rep(30, 6))
  expect_equal(terra::values(out)[, 2], c(80, rep(70, 5)))
})

test_that("domain_score rebuilt from parts matches the formula chain", {
  res <- wri_resilience(0.5, 0.4)
  expect_equal(wri_domain_score(0.9, res), mean(c(0.9, 1 - 0.5 * 0.6)) * 100)
})

# --- wri_dimension_score ------------------------------------------------------

test_that("wri_dimension_score averages indicators with na.rm", {
  expect_equal(wri_dimension_score(0.2, 0.4, NA), 0.3)
  expect_true(is.na(wri_dimension_score(0.2, NA, na.rm = FALSE)))
  expect_equal(wri_dimension_score(c(0.2, 0.5), c(0.4, NA)), c(0.3, 0.5))
  stack <- c(formula_rast(c(0.1, 0.2, NA, 0.4, NA, 0), "i1"),
             formula_rast(c(0.3, NA, NA, 0.8, 0.5, 1), "i2"))
  out <- wri_dimension_score(stack)
  expect_equal(terra::values(out, mat = FALSE),
               c(0.2, 0.2, NA, 0.6, 0.5, 0.5))
  expect_error(wri_dimension_score(), "at least one")
})

# --- wri_composite ------------------------------------------------------------

scores <- c(air_quality = 75, communities = 60, infrastructure = 70,
            livelihoods = 65, natural_habitats = 80, iconic_places = 84,
            iconic_species = 78, species = 77, water = 69)

test_that("composite averages sense-of-place sub-domains first", {
  expected <- mean(c(75, 60, 70, 65, 80, mean(c(84, 78)), 77, 69))
  expect_equal(wri_composite(as.list(scores)), expected)
  # NOT the plain mean of all 9 numbers
  expect_false(isTRUE(all.equal(wri_composite(as.list(scores)),
                                mean(scores))))
  # named arguments in any order give the same answer
  expect_equal(do.call(wri_composite, rev(as.list(scores))), expected)
})

test_that("composite accepts labels, layer ids and sense_of_place directly", {
  direct <- list(`Air quality` = 75, communities = 60,
                 infrastructure_domain_score = 70, livelihoods = 65,
                 natural_habitats = 80, sense_of_place = 81, species = 77,
                 water = 69)
  expect_equal(wri_composite(direct),
               mean(c(75, 60, 70, 65, 80, 81, 77, 69)))
  ids <- list(sense_of_place_iconic_places_domain_score = 84,
              sense_of_place_iconic_species_domain_score = NA)
  expect_warning(out <- wri_composite(ids), "2 of 8|1 of 8")
  expect_equal(out, 84) # sense of place = iconic places when species is NA
})

test_that("composite warns when both sense_of_place and sub-domains given", {
  x <- c(as.list(scores), sense_of_place = 50)
  expect_warning(out <- wri_composite(x), "ignoring the sub-domains")
  expect_equal(out, mean(c(75, 60, 70, 65, 80, 50, 77, 69)))
})

test_that("composite handles NA domains, na.rm and missing domains", {
  s <- as.list(scores)
  s$water <- NA
  expect_equal(wri_composite(s),
               mean(c(75, 60, 70, 65, 80, mean(c(84, 78)), 77)))
  expect_true(is.na(wri_composite(s, na.rm = FALSE)))
  expect_warning(wri_composite(water = 60, species = 80), "2 of 8")
  expect_error(wri_composite(water = 1, Water = 2), "more than once")
  expect_error(wri_composite(water_status = 0.5), "Cannot tell which domain")
  expect_error(wri_composite(), "Give domain scores")
})

test_that("composite with weights", {
  w <- wri_composite(as.list(scores), weights = c(water = 2))
  vals <- c(75, 60, 70, 65, 80, 81, 77, 69)
  expect_equal(w, sum(vals * c(1, 1, 1, 1, 1, 1, 1, 2)) / 9)
  expect_error(wri_composite(as.list(scores), weights = c(2, 1)), "named")
})

test_that("composite on a raster stack matches a hand computation", {
  dom_ids <- c("air_quality_domain_score", "communities_domain_score",
               "infrastructure_domain_score", "livelihoods_domain_score",
               "natural_habitats_domain_score",
               "sense_of_place_iconic_places_domain_score",
               "sense_of_place_iconic_species_domain_score",
               "species_domain_score", "water_domain_score")
  r <- fake_wri_raster(c("WRI_score", dom_ids))
  out <- wri_composite(r) # WRI_score layer is ignored
  expect_s4_class(out, "SpatRaster")
  expect_equal(names(out), "WRI_score")
  m <- terra::values(r[[dom_ids]])
  sop <- rowMeans(m[, 6:7], na.rm = TRUE)
  sop[is.nan(sop)] <- NA
  hand <- rowMeans(cbind(m[, c(1:5, 8, 9)], sop), na.rm = TRUE)
  hand[is.nan(hand)] <- NA
  expect_equal(terra::values(out, mat = FALSE), hand, tolerance = 1e-6)
  # cells where every domain is NA stay NA
  r2 <- r[[dom_ids]]
  r2[1] <- NA
  expect_true(is.na(terra::values(wri_composite(r2))[1]))
})

test_that("composite rejects misaligned rasters with a helpful error", {
  a <- fake_wri_raster("water_domain_score")
  b <- fake_wri_raster("species_domain_score", nrow = 10)
  expect_error(suppressWarnings(wri_composite(a, b)), "same grid")
})

test_that("numbers mixed with rasters must be single values", {
  r <- formula_rast(rep(0.5, 6), "water_resistance")
  # terra would otherwise recycle the vector over layers -> 3-layer output
  expect_error(wri_resilience(r, c(0.1, 0.2, 0.3)), "single values")
  expect_error(wri_domain_score(c(0.1, 0.9), r), "single values")
  expect_error(wri_dimension_score(r, c(0.2, 0.4)), "single values")
  expect_equal(terra::nlyr(wri_resilience(r, 0.2)), 1L)
})
