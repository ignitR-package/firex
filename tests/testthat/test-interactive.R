# Interactive maps and the explorer app (module F). Offline: rasters are
# synthetic and fetching is mocked; the app is loaded but not served.

skip_if_not_installed("terra")

# Method names of the calls queued on a leaflet widget
map_calls <- function(m) vapply(m$x$calls, `[[`, character(1), "method")
call_args <- function(m, method) {
  lapply(m$x$calls[map_calls(m) == method], `[[`, "args")
}

# An EPSG:4326 polygon around the fake raster (which sits near Stockton, CA)
fake_aoi <- function() {
  v <- terra::as.polygons(terra::ext(-2200000 + 450, -2200000 + 3600,
                                     1950000 + 450, 1950000 + 2700),
                          crs = "EPSG:5070")
  v$name <- "Test area"
  terra::project(v, "EPSG:4326")
}

test_that("wri_map_interactive returns a leaflet widget for a SpatRaster", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  m <- wri_map_interactive(r)
  expect_s3_class(m, "leaflet")
  expect_s3_class(m, "htmlwidget")
  calls <- map_calls(m)
  expect_identical(sum(calls == "addRasterImage"), 1L)
  expect_identical(sum(calls == "addLegend"), 1L)
  expect_true("addScaleBar" %in% calls)
  expect_true("addProviderTiles" %in% calls)
  expect_false("addLayersControl" %in% calls)  # one layer, one basemap
  # fitted to the data, which lies near Stockton, CA
  fb <- unlist(m$x$fitBounds[1:4])  # lat1, lng1, lat2, lng2
  ctr <- terra::crds(terra::project(
    terra::vect(rbind(colMeans(matrix(as.vector(terra::ext(r)), 2))),
                crs = "EPSG:5070"), "EPSG:4326"))
  expect_true(fb[1] < ctr[2] && fb[3] > ctr[2])
  expect_true(fb[2] < ctr[1] && fb[4] > ctr[1])
  expect_lt(fb[3] - fb[1], 0.2)
  # legend: dictionary label, units, high values on top, attribution
  leg <- call_args(m, "addLegend")[[1]][[1]]
  expect_match(leg$title, "Wildfire Resilience Index score")
  expect_match(leg$title, "higher = more resilient")
  labs <- suppressWarnings(as.numeric(leg$labels))
  expect_false(is.unsorted(rev(labs[!is.na(labs)])))
  img <- call_args(m, "addRasterImage")[[1]]
  expect_match(img[[1]], "^data:image/png;base64,")
  expect_match(img[[5]]$attribution, "Wildfire Resilience Index")
})

test_that("multi-layer rasters become one overlay group per layer", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster(c("WRI_score", "water_status", "species_resilience"))
  m <- wri_map_interactive(r, basemap = c("Esri.WorldGrayCanvas",
                                          Sat = "Esri.WorldImagery"))
  calls <- map_calls(m)
  expect_identical(sum(calls == "addRasterImage"), 3L)
  expect_identical(sum(calls == "addLegend"), 3L)
  ctl <- call_args(m, "addLayersControl")[[1]]
  expect_identical(ctl[[1]], c("Light gray", "Sat"))
  groups <- ctl[[2]]
  expect_length(groups, 3L)
  expect_identical(groups, .wri_layer_label(names(r)))
  # every image and legend sits in its layer's group
  img_groups <- vapply(call_args(m, "addRasterImage"), `[[`, "", 4)
  expect_identical(img_groups, groups)
  # only the first layer is visible at start
  hidden <- unlist(call_args(m, "hideGroup"))
  expect_setequal(hidden, groups[-1])
  # 0-1 indicators get indicator units in the legend
  leg2 <- call_args(m, "addLegend")[[2]][[1]]
  expect_match(leg2$title, "Indicator 0")
})

test_that("duplicate layer names still get distinct groups", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster(c("WRI_score", "WRI_score"))
  m <- wri_map_interactive(r)
  groups <- call_args(m, "addLayersControl")[[1]][[2]]
  expect_identical(anyDuplicated(groups), 0L)
})

test_that("layer ids are fetched with get_layer() over the AOI", {
  skip_if_not_installed("leaflet")
  seen <- list()
  local_mocked_bindings(
    get_layer = function(id, aoi = NULL, aoi_crs = NULL, mask = TRUE,
                         res = NULL, cache = FALSE, quiet = TRUE) {
      seen[[length(seen) + 1L]] <<- list(id = id, aoi = aoi, res = res)
      fake_wri_raster(id)
    }
  )
  aoi <- fake_aoi()
  m <- wri_map_interactive(c("water_domain_score", "WRI_score"), aoi = aoi,
                           quiet = TRUE)
  expect_length(seen, 2L)
  expect_identical(vapply(seen, `[[`, "", "id"),
                   c("water_domain_score", "WRI_score"))
  expect_identical(seen[[1]]$res, "auto")
  expect_s4_class(seen[[1]]$aoi, "SpatVector")
  # AOI outline in its own group, and the map zooms to the AOI
  calls <- map_calls(m)
  expect_true("addPolylines" %in% calls)
  expect_true("Area of interest" %in% call_args(m, "addLayersControl")[[1]][[2]])
  fb <- unlist(m$x$fitBounds[1:4])
  e <- as.vector(terra::ext(aoi))
  expect_equal(fb, unname(e[c("ymin", "xmin", "ymax", "xmax")]),
               tolerance = 1e-6)
  # a wri_layers-like table works as x too
  m2 <- wri_map_interactive(data.frame(id = "WRI_score"), quiet = TRUE)
  expect_s3_class(m2, "leaflet")
})

test_that("a progress message is shown per fetched layer unless quiet", {
  skip_if_not_installed("leaflet")
  local_mocked_bindings(get_layer = function(id, ...) fake_wri_raster(id))
  expect_message(wri_map_interactive("WRI_score"), "Fetching WRI_score")
  expect_silent(wri_map_interactive("WRI_score", quiet = TRUE))
})

test_that("a SpatRaster is cropped to the AOI; no overlap is an error", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  m <- wri_map_interactive(r, aoi = fake_aoi())
  expect_s3_class(m, "leaflet")
  far <- terra::as.polygons(terra::ext(-110, -109, 40, 41), crs = "EPSG:4326")
  expect_error(wri_map_interactive(r, aoi = far), "does not overlap")
})

test_that("colour limits: stretched by default, fixed or explicit", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  r <- r * 0.3 + 40  # values 40-70
  names(r) <- "WRI_score"
  leg_vals <- function(m) {
    l <- call_args(m, "addLegend")[[1]][[1]]
    suppressWarnings(as.numeric(l$labels))
  }
  st <- leg_vals(wri_map_interactive(r))
  expect_true(min(st, na.rm = TRUE) >= 40 && max(st, na.rm = TRUE) <= 70)
  fx <- wri_map_interactive(r, limits = "fixed")
  expect_identical(range(leg_vals(fx), na.rm = TRUE), c(0, 100))
  ex <- leg_vals(wri_map_interactive(r, limits = c(50, 60)))
  expect_identical(range(ex, na.rm = TRUE), c(50, 60))
  expect_match(call_args(wri_map_interactive(r), "addLegend")[[1]][[1]]$title,
               "stretched")
})

test_that("differences get a symmetric diverging scale", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score") - 50
  names(r) <- "WRI_score"
  m <- wri_map_interactive(r)
  leg <- call_args(m, "addLegend")[[1]][[1]]
  v <- suppressWarnings(as.numeric(leg$labels))
  v <- v[!is.na(v)]
  expect_equal(max(v), -min(v))
  expect_match(leg$title, "West-wide median")
  # relative = TRUE goes through wri_relative()
  local_mocked_bindings(wri_relative = function(x, ...) x - 60)
  m2 <- wri_map_interactive(fake_wri_raster("WRI_score"), relative = TRUE)
  v2 <- suppressWarnings(as.numeric(
    call_args(m2, "addLegend")[[1]][[1]]$labels))
  v2 <- v2[!is.na(v2)]
  expect_equal(max(v2), -min(v2))
})

test_that("unknown layer names use the data range", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("my_layer", scale = 7)
  m <- wri_map_interactive(r)
  leg <- call_args(m, "addLegend")[[1]][[1]]
  expect_match(leg$title, "my_layer")
  v <- suppressWarnings(as.numeric(leg$labels))
  expect_true(max(v, na.rm = TRUE) > 1 && max(v, na.rm = TRUE) <= 7)
})

test_that("categorical rasters get one legend entry per class", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  cl <- terra::classify(r, cbind(c(0, 50), c(50, 100), 1:2),
                        include.lowest = TRUE)
  levels(cl) <- data.frame(value = 1:2, class = c("Lower", "Higher"))
  names(cl) <- "WRI_score"
  m <- wri_map_interactive(cl)
  leg <- call_args(m, "addLegend")[[1]][[1]]
  expect_identical(as.character(leg$labels), c("Higher", "Lower"))
  expect_length(leg$colors, 2L)
  expect_error(wri_map_interactive(cl, relative = TRUE), "continuous")
})

test_that("images respect the size budget", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score", nrow = 1200, ncol = 1500)
  m <- wri_map_interactive(r, max_mb = 0.2)
  uri <- call_args(m, "addRasterImage")[[1]][[1]]
  png_bytes <- nchar(sub("^data:image/png;base64,", "", uri)) * 3 / 4
  expect_lt(png_bytes, 0.2e6 * 1.25 + 65536)
})

test_that("a raster covering the whole WRI grid maps without a world-wide extent", {
  skip_if_not_installed("leaflet")
  g <- .wri_grid
  r <- terra::rast(xmin = g$xmin, xmax = g$xmax, ymin = g$ymin,
                   ymax = g$ymax, resolution = 90 * 128, crs = g$crs)
  terra::values(r) <- seq_len(terra::ncell(r)) %% 100
  names(r) <- "WRI_score"
  m <- wri_map_interactive(r)
  fb <- unlist(m$x$fitBounds[1:4])  # lat1, lng1, lat2, lng2
  expect_true(all(is.finite(fb)))
  expect_true(fb[2] >= -180 && fb[4] <= -60)
  expect_true(fb[1] > 10 && fb[3] <= 85)
})

test_that("point AOIs and tiny rasters still map", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  # a point inside the raster: zero-area extent must still overlap
  ctr <- terra::project(
    terra::vect(rbind(c(-2200000 + 2250, 1950000 + 1800)),
                crs = "EPSG:5070"), "EPSG:4326")
  m <- wri_map_interactive(r, aoi = ctr)
  expect_true("addCircleMarkers" %in% map_calls(m))
  expect_identical(sum(map_calls(m) == "addRasterImage"), 1L)
  # a single 90 m cell
  r1 <- terra::rast(nrows = 1, ncols = 1, xmin = -2200000,
                    xmax = -2200000 + 90, ymin = 1950000,
                    ymax = 1950000 + 90, crs = "EPSG:5070", vals = 50)
  names(r1) <- "WRI_score"
  expect_s3_class(wri_map_interactive(r1), "leaflet")
})

test_that("empty layers are skipped in multi-layer maps", {
  skip_if_not_installed("leaflet")
  r <- c(fake_wri_raster("WRI_score"), fake_wri_raster("water_status") * NA)
  names(r) <- c("WRI_score", "water_status")
  expect_warning(m <- wri_map_interactive(r), "Skipped .*water_status")
  expect_identical(sum(map_calls(m) == "addRasterImage"), 1L)
  expect_identical(sum(map_calls(m) == "addLegend"), 1L)
  expect_false("hideGroup" %in% map_calls(m))
  both <- r * NA
  names(both) <- names(r)
  expect_error(wri_map_interactive(both), "None of the layers")
})

test_that("categorical legends use the active category", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  cl <- terra::classify(r, cbind(c(0, 50), c(50, 100), 1:2),
                        include.lowest = TRUE)
  levels(cl) <- data.frame(value = 1:2, code = c("L", "H"),
                           class = c("Lower", "Higher"))
  terra::activeCat(cl) <- 2
  names(cl) <- "WRI_score"
  leg <- call_args(wri_map_interactive(cl), "addLegend")[[1]][[1]]
  expect_identical(as.character(leg$labels), c("Higher", "Lower"))
})

test_that("wri_map_interactive validates its arguments", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  expect_error(wri_map_interactive(), "layer id")
  expect_error(wri_map_interactive(42), "layer ids")
  expect_error(wri_map_interactive(NA_character_), "layer ids")
  expect_error(wri_map_interactive(r, opacity = 2), "opacity")
  expect_error(wri_map_interactive(r, palette = "nope"), "palette")
  expect_error(wri_map_interactive(r, palette = c("red", "notacolour")),
               "Not valid colours")
  expect_error(wri_map_interactive(r, basemap = "Esri.WorldImagry"),
               "Did you mean")
  expect_error(wri_map_interactive(r, limits = c(2, 1)), "limits")
  expect_error(wri_map_interactive(r, max_mb = 0), "max_mb")
  expect_error(wri_map_interactive(r, relative = NA), "relative")
  expect_error(wri_map_interactive(r * NA), "no data|no values")
  expect_error(wri_map_interactive(paste0("layer_", 1:21)), "at most 20")
  expect_error(wri_map_interactive(c(r, r, r, r, r, r, r)[[rep(1, 21)]]),
               "at most 20")
})

test_that("custom palettes, no basemap and CARTO notice", {
  skip_if_not_installed("leaflet")
  r <- fake_wri_raster("WRI_score")
  m <- wri_map_interactive(r, palette = c("white", "darkgreen"),
                           basemap = NULL)
  expect_false("addProviderTiles" %in% map_calls(m))
  expect_s3_class(wri_map_interactive(r, palette = "viridis",
                                      basemap = "none"), "leaflet")
  expect_message(wri_map_interactive(r, basemap = "CartoDB.Positron"),
                 "API key")
})

test_that("wri_map_interactive explains a missing leaflet", {
  local_mocked_bindings(.wri_need = function(pkg, why) {
    stop("Package '", pkg, "' is needed to ", why, ".", call. = FALSE)
  })
  expect_error(wri_map_interactive(fake_wri_raster()), "leaflet")
})

# ---- Explorer -----------------------------------------------------------------

# The app calls firex::<fun>; under load_all() that needs the regenerated
# NAMESPACE (roxygen), so skip until the integrator has run it.
skip_if_app_exports_missing <- function() {
  need <- c("wri_layers", "wri_domains", "wri_place", "wri_profile",
            "wri_map_interactive", "wri_describe")
  if (!all(need %in% getNamespaceExports("firex"))) {
    skip("NAMESPACE not regenerated yet: run roxygen2 to export the 0.2 API.")
  }
}


test_that("the explorer app is found, parses and loads without running", {
  skip_if_not_installed("shiny")
  dir <- .wri_explorer_dir()
  expect_true(file.exists(file.path(dir, "app.R")))
  expect_silent(parse(file.path(dir, "app.R")))
  skip_if_app_exports_missing()
  app <- shiny::shinyAppDir(dir)
  expect_s3_class(app, "shiny.appobj")
})

test_that("wri_explorer validates arguments and needs shiny", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("leaflet")
  expect_error(wri_explorer(layer = c("a", "b")), "single layer id")
  expect_error(wri_explorer(layer = "WRI_scor"), "Did you mean")
  expect_error(wri_explorer(place = 3), "single place name")
  local_mocked_bindings(.wri_need = function(pkg, why) {
    stop("Package '", pkg, "' is needed to ", why, ".", call. = FALSE)
  })
  expect_error(wri_explorer(), "shiny")
})

test_that("wri_explorer runs the app with start-up options, then restores them", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("leaflet")
  got <- NULL
  local_mocked_bindings(
    runApp = function(appDir, ...) {
      got <<- list(dir = appDir, args = list(...),
                   layer = getOption("firex.explorer.layer"),
                   place = getOption("firex.explorer.place"))
      "stopped"
    },
    .package = "shiny"
  )
  withr::local_options(firex.explorer.layer = NULL,
                       firex.explorer.place = NULL)
  out <- wri_explorer(launch.browser = FALSE, layer = "water_domain_score",
                      place = "Butte County, CA", port = 8765)
  expect_identical(out, "stopped")
  expect_true(file.exists(file.path(got$dir, "app.R")))
  expect_identical(got$layer, "water_domain_score")
  expect_identical(got$place, "Butte County, CA")
  expect_identical(got$args$port, 8765)
  expect_false(got$args$launch.browser)
  expect_null(getOption("firex.explorer.layer"))
  expect_null(getOption("firex.explorer.place"))
})

test_that("explorer server: place lookup, map, profile and layer info", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("leaflet")
  skip_if_app_exports_missing()
  aoi <- fake_aoi()
  local_mocked_bindings(
    wri_place = function(name, ...) {
      if (identical(name, "Test area")) return(aoi)
      stop("No place called '", name, "'.", call. = FALSE)
    },
    get_layer = function(id, ...) fake_wri_raster(id),
    wri_profile = function(place, ...) {
      structure(data.frame(place = "Test area", domain = "wri",
                           domain_label = "WRI score",
                           dimension = "domain_score", id = "WRI_score",
                           mean = 60, median = 61, q25 = 50, q75 = 70,
                           west_median = 55, diff_vs_west = 5,
                           n_cells = 100L),
                class = c("wri_profile", "data.frame"))
    }
  )
  app <- shiny::shinyAppDir(.wri_explorer_dir())
  shiny::testServer(app, {
    session$setInputs(domain = "all", layer = "WRI_score", res = "auto",
                      relative = FALSE, place = "")
    # profiling needs a place first
    session$setInputs(profile = 1)
    expect_null(profile())
    # unknown place: notification, place unchanged
    session$setInputs(place = "Nowhere", go = 1)
    expect_null(place())
    session$setInputs(place = "Test area", go = 2)
    expect_identical(place_label(), "Test area")
    expect_match(output$map_code, "aoi = \"Test area\"")
    expect_true(nchar(output$map) > 1000)
    # finer resolutions apply once a place is set
    session$setInputs(res = "native")
    expect_identical(res_used(), "native")
    # ... but not for places too large to read at that resolution
    big <- terra::as.polygons(terra::ext(-124, -114, 32, 42),
                              crs = "EPSG:4326")
    big$name <- "Big \"quoted\" place"
    place(big)
    expect_identical(res_used(), "auto")
    # the R code shown is valid R even with quotes in the name
    expect_silent(parse(text = output$map_code))
    place(aoi)
    session$setInputs(profile = 2)
    expect_s3_class(profile(), "wri_profile")
    expect_identical(names(profile_df())[1:3],
                     c("place", "domain_label", "dimension"))
    expect_match(output$layer_info, "Wildfire Resilience Index score")
    # clearing the place goes back to the whole West at Auto
    session$setInputs(place = "", go = 3)
    expect_null(place())
    expect_identical(res_used(), "auto")
  })
})
