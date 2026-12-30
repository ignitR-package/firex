# Static maps (module E). Offline: data and boundaries are synthetic, and
# the cross-module adapters (.wri_viz_*) are mocked.

skip_if_not_installed("terra")
skip_if_not_installed("ggplot2")

# Two side-by-side "states" covering the fake raster, in EPSG:4326 like the
# bundled boundaries.
fake_states <- function(xmin = -2200000, ymin = 1950000, w = 4500, h = 3600) {
  half <- xmin + w / 2
  p1 <- terra::as.polygons(terra::ext(xmin - 2000, half, ymin - 2000,
                                      ymin + h + 2000), crs = "EPSG:5070")
  p2 <- terra::as.polygons(terra::ext(half, xmin + w + 2000, ymin - 2000,
                                      ymin + h + 2000), crs = "EPSG:5070")
  v <- rbind(p1, p2)
  v$name <- c("West", "East")
  terra::project(v, "EPSG:4326")
}

raster_data <- function(p) {
  i <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomRaster"),
                    logical(1)))
  p$layers[[i[1]]]$data
}

builds <- function(p) {
  expect_s3_class(p, "ggplot")
  b <- ggplot2::ggplot_build(p)
  expect_true(length(b$data) >= 1L)
  invisible(b)
}

test_that("wri_map draws a SpatRaster with boundaries and returns a ggplot", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) fake_states())
  r <- fake_wri_raster("WRI_score")
  p <- wri_map(r)
  b <- builds(p)
  # raster layer + gray & white state lines
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], character(1))
  expect_true("GeomRaster" %in% geoms)
  expect_gte(sum(geoms == "GeomPath"), 2)
  expect_true(nzchar(p$labels$title))
  expect_match(p$labels$subtitle, "^Mean ")
  expect_match(p$labels$caption, "layer WRI_score")
  # legend limits are stretched to the data but stay inside 0-100
  lim <- b$plot$scales$get_scales("fill")$get_limits()
  expect_true(lim[1] >= 0 && lim[2] <= 100)
})

test_that("wri_map options: classify, relative, limits, palettes, titles", {
  local_mocked_bindings(
    .wri_viz_boundaries = function(level) fake_states(),
    .wri_viz_west_median = function(ids) rep(50, length(ids))
  )
  r <- fake_wri_raster("WRI_score")

  pc <- wri_map(r, classify = TRUE, boundaries = "none")
  bc <- builds(pc)
  expect_true(is.factor(raster_data(pc)$value))
  expect_identical(nlevels(raster_data(pc)$value), 5L)

  pb <- wri_map(r, classify = c(0, 50, 100), boundaries = "none")
  builds(pb)
  expect_identical(nlevels(raster_data(pb)$value), 2L)

  pr <- wri_map(r, relative = TRUE, boundaries = "none")
  br <- builds(pr)
  lim <- br$plot$scales$get_scales("fill")$get_limits()
  expect_equal(lim[1], -lim[2])
  expect_match(pr$labels$title, "compared with the West")

  pf <- wri_map(r, limits = "full", palette = "viridis", boundaries = "none",
                title = "My title", subtitle = NA, legend_title = "Score")
  bf <- builds(pf)
  expect_equal(bf$plot$scales$get_scales("fill")$get_limits(), c(0, 100),
               ignore_attr = TRUE)
  expect_identical(pf$labels$title, "My title")
  expect_null(pf$labels$subtitle)

  pn <- wri_map(r, limits = c(20, 80), boundaries = "none")
  expect_equal(builds(pn)$plot$scales$get_scales("fill")$get_limits(),
               c(20, 80), ignore_attr = TRUE)
  # 0-1 indicator layer
  ri <- fake_wri_raster("water_status")
  pi <- wri_map(ri, boundaries = "none", limits = "full")
  expect_equal(builds(pi)$plot$scales$get_scales("fill")$get_limits(), c(0, 1),
               ignore_attr = TRUE)
})

test_that("wri_map fetches ids and outlines the AOI", {
  fetched <- NULL
  local_mocked_bindings(
    .wri_viz_fetch = function(ids, aoi = NULL, aoi_crs = NULL, res = "auto") {
      fetched <<- list(ids = ids, aoi = aoi, res = res)
      fake_wri_raster(ids)
    },
    .wri_viz_boundaries = function(level) fake_states()
  )
  aoi <- c(-2199000, 1951000, -2197000, 1953000)
  p <- wri_map("water_domain_score", aoi = aoi, aoi_crs = "EPSG:5070")
  builds(p)
  expect_identical(fetched$ids, "water_domain_score")
  expect_identical(fetched$res, "auto")
  # the last path layer is the dark AOI outline
  cols <- vapply(p$layers, function(l) as.character(l$aes_params$colour %||%
                                                      NA), character(1))
  expect_true(.wri_ink$text %in% cols)
  # small area -> county lines requested too
  levels_seen <- character()
  local_mocked_bindings(.wri_viz_boundaries = function(level) {
    levels_seen <<- c(levels_seen, level)
    fake_states()
  })
  wri_map(fake_wri_raster("WRI_score"))
  expect_true(all(c("county", "state") %in% levels_seen))
})

test_that("wri_map gives clear errors and warnings for bad input", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL)
  r <- fake_wri_raster("WRI_score")
  expect_error(wri_map(42), "layer id .* or a terra")
  expect_error(wri_map(c("a", "b")), "wri_map_grid")
  expect_error(wri_map(r, classify = "yes"), "classify")
  expect_error(wri_map(r, relative = TRUE, classify = TRUE), "not both")
  expect_error(wri_map(r, relative = NA), "TRUE or FALSE")
  expect_error(wri_map(r, max_cells = 1), "max_cells")
  expect_error(wri_map(r, palette = "nope"), "must be one of")
  expect_error(wri_map(r, palette = "domains"), "must be one of")
  expect_error(wri_map(r, limits = "half"), "full")
  expect_error(wri_map(r, boundaries = "planet"))
  r2 <- fake_wri_raster(c("WRI_score", "water_status"))
  expect_warning(p <- wri_map(r2), "first")
  expect_s3_class(p, "ggplot")
  empty <- r
  terra::values(empty) <- NA
  expect_error(wri_map(empty), "no data")
  user <- r
  names(user) <- "my_layer"
  expect_error(wri_map(user, relative = TRUE), "not a WRI layer id")
  # unknown layers still map, with data-driven limits
  builds(wri_map(user * 3 - 50))
})

test_that("wri_map_grid accepts a custom legend title", {
  r <- fake_wri_raster(c("WRI_score", "water_domain_score"))
  names(r) <- c("WRI_score", "WRI_score_masked")
  p <- wri_map_grid(r, boundaries = "none", legend_title = "WRI score")
  builds(p)
  expect_identical(p$labels$fill %||% p$scales$get_scales("fill")$name,
                   "WRI score")
  expect_error(wri_map_grid(r, boundaries = "none", legend_title = 1:2),
               "legend_title")
})

test_that("wri_map_grid draws small multiples with one legend", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) fake_states())
  r <- fake_wri_raster(c("water_domain_score", "species_domain_score",
                         "WRI_score"))
  p <- wri_map_grid(r)
  b <- builds(p)
  expect_s3_class(p$facet, "FacetWrap")
  expect_identical(nlevels(raster_data(p)$panel), 3L)
  expect_match(levels(raster_data(p)$panel)[1], "mean")

  mixed <- fake_wri_raster(c("water_status", "WRI_score"))
  pm <- wri_map_grid(mixed, boundaries = "none")
  builds(pm)
  expect_match(pm$labels$caption, "100")

  pi <- wri_map_grid(mixed, shared_scale = FALSE, ncol = 1,
                     labels = c("A", "B"), boundaries = "none")
  bi <- builds(pi)
  expect_equal(bi$plot$scales$get_scales("fill")$get_limits(), c(0, 1),
               ignore_attr = TRUE)

  expect_error(wri_map_grid(r, labels = "x"), "one label per layer")
  expect_error(wri_map_grid(r, ncol = 0), "ncol")
  expect_error(wri_map_grid(r, palette = "domains"), "must be one of")
  dup <- r
  names(dup) <- c("a", "a", "b")
  expect_error(wri_map_grid(dup), "unique")
})

test_that("wri_map_domains fetches domain scores and merges sense of place", {
  seen <- NULL
  local_mocked_bindings(
    .wri_viz_fetch = function(ids, aoi = NULL, aoi_crs = NULL, res = "auto") {
      seen <<- ids
      fake_wri_raster(ids, nrow = 12, ncol = 15)
    },
    .wri_viz_boundaries = function(level) NULL
  )
  p <- wri_map_domains()
  builds(p)
  expect_true("WRI_score" %in% seen)
  expect_true("sense_of_place_iconic_places_domain_score" %in% seen)
  panels <- levels(raster_data(p)$panel)
  expect_length(panels, 9)
  expect_match(panels[6], "^Sense of place")
  expect_match(panels[9], "^(WRI|Wildfire)")
  expect_identical(p$labels$title, "Wildfire resilience by domain")
})

test_that("wri_map_bivariate classifies two layers and adds a key", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) fake_states())
  a <- fake_wri_raster("communities_domain_score")
  b <- fake_wri_raster("natural_habitats_domain_score")
  terra::values(b) <- rev(terra::values(b))
  p <- wri_map_bivariate(a, b)
  bb <- builds(p)
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], character(1))
  expect_true("GeomCustomAnn" %in% geoms)
  vals <- raster_data(p)$value
  expect_true(all(levels(vals) %in% names(wri_palette("bivariate"))))
  expect_gt(length(unique(vals)), 4)

  builds(wri_map_bivariate(a, b, n = 4, labels = c("People", "Nature"),
                           boundaries = "none"))
  builds(wri_map_bivariate(a, b, palette = "DkBlue", n = 2,
                           boundaries = "none"))
  expect_error(wri_map_bivariate(a, b, n = 5), "2, 3 or 4")
  expect_error(wri_map_bivariate(a, b, n = 4, palette = "DkBlue"),
               "no 4 x 4")
  expect_error(wri_map_bivariate(a, b, labels = "x"), "length 2")
  # different grids are aligned with a message
  b2 <- terra::aggregate(b, 2)
  expect_message(wri_map_bivariate(a, b2, boundaries = "none"), "Resampling")
})

test_that(".wri_raster_df and .wri_vect_df convert terra objects", {
  r <- fake_wri_raster(c("WRI_score", "water_status"), nrow = 200, ncol = 200)
  long <- .wri_raster_df(r, max_cells = 1e6)
  expect_named(long, c("x", "y", "layer", "value"))
  expect_false(anyNA(long$value))
  expect_setequal(unique(long$layer), c("WRI_score", "water_status"))
  small <- .wri_raster_df(r, max_cells = 2e4)
  expect_lt(nrow(small), nrow(long))
  wide <- .wri_raster_df(r, long = FALSE)
  expect_named(wide, c("x", "y", "WRI_score", "water_status"))
  expect_error(.wri_raster_df(1:3), "SpatRaster")

  outer <- terra::vect("POLYGON ((0 0, 10 0, 10 10, 0 10, 0 0),
                        (2 2, 4 2, 4 4, 2 4, 2 2))")
  d <- .wri_vect_df(outer)
  expect_identical(length(unique(d$group)), 2L)
  for (g in unique(d$group)) {
    gd <- d[d$group == g, ]
    expect_equal(gd[1, c("x", "y")], gd[nrow(gd), c("x", "y")],
                 ignore_attr = TRUE)
  }
  expect_null(.wri_vect_df(NULL))
  expect_error(.wri_vect_df("x"), "SpatVector")
  ln <- terra::vect("LINESTRING (0 0, 1 1, 2 0)")
  expect_identical(nrow(.wri_vect_df(ln)), 3L)
})

test_that("quantile classes are balanced and keep ties together", {
  v <- c(1:90, NA)
  cls <- .wri_quantile_class(v, 3)
  expect_identical(as.vector(table(cls)), c(30L, 30L, 30L))
  expect_true(is.na(cls[91]))
  tie <- .wri_quantile_class(c(1, 1, 1, 1, 2, 3), 3)
  expect_length(unique(tie[1:4]), 1)
})

test_that("AOI adapter handles bounding boxes and extents", {
  v <- .wri_viz_aoi(c(-120, 38, -119, 39))
  expect_s4_class(v, "SpatVector")
  expect_true(terra::same.crs(v, "EPSG:4326"))
  v2 <- .wri_viz_aoi(c(-2.2e6, 1.95e6, -2.1e6, 2e6))
  expect_true(terra::same.crs(v2, "EPSG:5070"))
  expect_error(.wri_viz_aoi(c(1, 2, 3)), "xmin, ymin, xmax, ymax")
  expect_null(.wri_viz_aoi(NULL))
  expect_identical(.wri_place_name("Butte County, CA"), "Butte County, CA")
  expect_null(.wri_place_name(NULL))
  expect_match(.wri_place_name(NULL, fetched = TRUE), "British Columbia")
})

test_that("map edge cases: constant, empty panels, points, CRS-less AOIs", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL)
  r <- fake_wri_raster("WRI_score")
  # constant user layer: classify = TRUE must not fail on duplicate breaks
  const <- r
  terra::values(const) <- 42
  names(const) <- "my_layer"
  pc <- wri_map(const, classify = TRUE)
  builds(pc)
  expect_identical(nlevels(raster_data(pc)$value), 5L)

  # a layer with no data does not break per-panel stretching
  g <- fake_wri_raster(c("water_status", "WRI_score"))
  terra::values(g[[1]]) <- NA
  builds(wri_map_grid(g, shared_scale = FALSE))

  # a point AOI is marked with a point, not a (degenerate) path
  pt <- terra::vect(cbind(-2199000, 1951500), crs = "EPSG:5070")
  pp <- wri_map(r, aoi = pt)
  expect_no_message(builds(pp))
  geoms <- vapply(pp$layers, function(l) class(l$geom)[1], character(1))
  expect_true("GeomPoint" %in% geoms)

  # an outline without a CRS is taken to be in the map CRS
  nocrs <- terra::as.polygons(terra::ext(-2199000, -2198000, 1951000,
                                         1952000))
  builds(wri_map(r, aoi = nocrs))
})

test_that("ids are matched case-insensitively to catalog ids before fetching", {
  fetched <- NULL
  local_mocked_bindings(
    .wri_viz_fetch = function(ids, aoi = NULL, aoi_crs = NULL, res = "auto") {
      fetched <<- ids
      fake_wri_raster(ids)
    },
    .wri_viz_boundaries = function(level) NULL
  )
  p <- wri_map("wri_score")
  expect_identical(fetched, "WRI_score")
  expect_match(p$labels$caption, "layer WRI_score$")
  # 0-100 layer recognised: full limits are 0-100, not 0-1
  pf <- wri_map("wri_score", limits = "full")
  expect_equal(ggplot2::ggplot_build(pf)$plot$scales$get_scales("fill")$
                 get_limits(), c(0, 100), ignore_attr = TRUE)
  expect_error(wri_map("wri_scor"), "Did you mean")
})

test_that("maps draw a gray no-data underlay and say so in the caption", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL)
  r <- fake_wri_raster("WRI_score") # every 37th cell is NA
  aoi <- terra::as.polygons(terra::ext(r), crs = "EPSG:5070")
  p <- wri_map(r, aoi = aoi)
  builds(p)
  expect_true(inherits(p$layers[[1]]$geom, "GeomPolygon"))
  expect_identical(p$layers[[1]]$aes_params$fill, "#ececec")
  expect_match(p$labels$caption, "Gray = no data")
  # the underlay is distinct from white and from the light end of the ramp
  expect_false(toupper(.wri_nodata_style()$fill) %in%
                 toupper(c("#ffffff", wri_palette("wri"))))
  # diverging maps use a darker gray than their near-white midpoint
  expect_false(identical(.wri_nodata_style("diverging")$fill, "#ececec"))

  # no NA inside the area -> no caption note
  full <- r
  terra::values(full) <- 70
  pf <- wri_map(full, aoi = aoi)
  builds(pf)
  expect_false(grepl("no data", pf$labels$caption))

  # without an AOI the WRI study area is the underlay
  local_mocked_bindings(.wri_viz_study_area = function(crs) aoi)
  pw <- wri_map(r)
  expect_true(inherits(pw$layers[[1]]$geom, "GeomPolygon"))
  expect_match(pw$labels$caption, "Gray = no data")
  pg <- wri_map_grid(fake_wri_raster(c("WRI_score", "water_domain_score")))
  expect_match(pg$labels$caption, "Gray = no data")
  grid <- expand.grid(x = seq(45, 1755, by = 90), y = seq(45, 1755, by = 90))
  grid$value <- 1
  sq <- terra::as.polygons(terra::ext(0, 1800, 0, 1800), crs = "EPSG:5070")
  expect_false(.wri_nodata_inside(grid, sq))
  mid <- which(grid$x > 600 & grid$x < 1200 & grid$y > 800 & grid$y < 1000)
  expect_true(.wri_nodata_inside(grid[-mid, ], sq)) # interior cells missing
  grid$value[mid] <- NA                             # or NA-valued
  expect_true(.wri_nodata_inside(grid, sq))
  # missing cells hugging the outline are edge noise, not "no data"
  rim <- grid$x < 100 | grid$y < 100
  grid$value <- ifelse(rim, NA, 1)
  expect_false(.wri_nodata_inside(grid, sq))
})

test_that("small-multiple legends name the units", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL,
                        .wri_viz_study_area = function(crs) NULL)
  title_of <- function(p) {
    ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$name
  }
  expect_match(title_of(wri_map_grid(fake_wri_raster(
    c("water_domain_score", "WRI_score")))), "^Score \\(0.100\\)")
  expect_match(title_of(wri_map_grid(fake_wri_raster(
    c("water_status", "water_resilience")))), "^Indicator value \\(0.1\\)")
  u <- fake_wri_raster(c("a", "b"))
  expect_identical(title_of(wri_map_grid(u)),
                   "Value (each panel's own units)")
  # the merged sense-of-place layer of wri_map_domains() is a 0-100 score
  s <- fake_wri_raster(c("sense_of_place_domain_score", "WRI_score"))
  names(s) <- c("sense_of_place_domain_score", "WRI_score")
  expect_match(title_of(wri_map_grid(s)), "^Score \\(0.100\\)")
})

test_that("classify = TRUE uses West-wide fifths; 'absolute' keeps 0-20-...-100", {
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL,
                        .wri_viz_study_area = function(crs) NULL)
  r <- fake_wri_raster("WRI_score")
  q <- .wri_viz_west_quintiles("WRI_score")
  b <- wri_benchmarks("WRI_score")
  expect_length(q, 4L)
  expect_true(all(diff(q) > 0))
  # interpolated between the stored quantiles
  expect_equal(q[1], b$q10 + (b$q25 - b$q10) * (0.10 / 0.15))
  expect_equal(q[2], b$q25 + (b$median - b$q25) * (0.15 / 0.25))

  p <- wri_map(r, classify = TRUE)
  builds(p)
  lev <- levels(raster_data(p)$value)
  expect_length(lev, 5L)
  expect_match(lev[1], "^Lowest fifth of the West")
  expect_match(lev[5], "^Highest fifth of the West")
  leg <- ggplot2::ggplot_build(p)$plot$scales$get_scales("fill")$name
  expect_match(leg, "compared with the whole WRI area")
  v <- raster_data(p)
  v <- v[!is.na(v$value), ]
  expect_identical(levels(wri_map(r, classify = "west")$layers[[
    which(vapply(p$layers, function(l) inherits(l$geom, "GeomRaster"),
                 logical(1)))]]$data$value), lev)

  pa <- wri_map(r, classify = "absolute")
  expect_identical(levels(raster_data(pa)$value)[1], "Very low (0–20)")

  local_mocked_bindings(.wri_viz_west_quintiles = function(id) NULL)
  expect_message(pm <- wri_map(r, classify = TRUE), "absolute")
  expect_match(levels(raster_data(pm)$value)[1], "^Very low")
  expect_error(wri_map(r, classify = "fifths"), "classify")
})

test_that("bivariate titles name a shared domain once", {
  expect_identical(
    .wri_shared_prefix(c("Natural habitats status",
                         "Natural habitats resilience")),
    list(prefix = "Natural habitats", rest = c("status", "resilience"))
  )
  expect_identical(.wri_shared_prefix(c("Water", "Species"))$prefix, "")
  local_mocked_bindings(.wri_viz_boundaries = function(level) NULL,
                        .wri_viz_study_area = function(crs) NULL)
  a <- fake_wri_raster("natural_habitats_status")
  b <- fake_wri_raster("natural_habitats_resilience")
  terra::values(b) <- rev(terra::values(b))
  p <- wri_map_bivariate(a, b)
  expect_identical(p$labels$title, "Natural habitats: status and resilience")
  expect_match(p$labels$subtitle, "high status only; blue = high resilience only")
  expect_false(grepl("Natural habitats", p$labels$subtitle))
})
