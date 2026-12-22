# resolve_aoi() 0.2 additions: the "geom" attribute, place names, path-like
# strings, and AOI preparation for grid reads (module C). Offline.

skip_if_not_installed("terra")

test_that("resolve_aoi keeps the true geometry of vector inputs in attr 'geom'", {
  th <- seq(0, 2 * pi, length.out = 30)
  tri <- terra::vect(cbind(-121.5 + 0.3 * cos(th), 37.5 + 0.3 * sin(th)),
                     type = "polygons", crs = "EPSG:4326")
  res <- resolve_aoi(tri)
  expect_true(isTRUE(res))
  g <- attr(res, "geom")
  expect_s4_class(g, "SpatVector")
  expect_equal(terra::geomtype(g), "polygons")
  expect_equal(nrow(terra::geom(g)), nrow(terra::geom(tri)))
  # the 0.1 attributes are unchanged: "aoi" is still the extent polygon
  expect_equal(nrow(terra::geom(attr(res, "aoi"))), 5L)
  expect_equal(attr(res, "type"), "SpatVector")
})

test_that("bbox, extent and raster AOIs use the extent polygon as geom", {
  b <- resolve_aoi(c(-122, 37, -121, 38), aoi_crs = 4326)
  expect_equal(unname(as.vector(terra::ext(attr(b, "geom")))), c(-122, -121, 37, 38))
  expect_true(terra::same.crs(attr(b, "geom"), "EPSG:4326"))

  r <- terra::rast(terra::ext(-122, -121, 37, 38), crs = "EPSG:4326")
  expect_equal(unname(as.vector(terra::ext(attr(resolve_aoi(r), "geom")))), c(-122, -121, 37, 38))

  e <- resolve_aoi(terra::ext(-122, -121, 37, 38), aoi_crs = "EPSG:4326")
  expect_true(terra::same.crs(attr(e, "geom"), "EPSG:4326"))
})

test_that("vector files keep their geometry", {
  geojson <- system.file("demos/data/Eaton_Fire_Perimeter.geojson",
                         package = "firex", mustWork = TRUE)
  res <- resolve_aoi(geojson)
  expect_true(isTRUE(res))
  expect_equal(terra::geomtype(attr(res, "geom")), "polygons")
  expect_gt(nrow(terra::geom(attr(res, "geom"))), 5L)
})

test_that("character AOIs that are not files are resolved as place names", {
  testthat::local_mocked_bindings(
    .wri_as_spatvector = function(x, aoi_crs = NULL, ...) {
      terra::vect(terra::ext(-122, -121, 39, 40), crs = "EPSG:4326")
    },
    .package = "firex"
  )
  res <- resolve_aoi("Butte County, CA")
  expect_true(isTRUE(res))
  expect_equal(attr(res, "type"), "place")
  expect_equal(attr(res, "bbox"), c(xmin = -122, ymin = 39, xmax = -121, ymax = 40))
  expect_s4_class(attr(res, "geom"), "SpatVector")
})

test_that("place lookup failures come back as a structured message", {
  testthat::local_mocked_bindings(
    .wri_as_spatvector = function(x, aoi_crs = NULL, ...) {
      stop("No WRI place matches 'Atlantis'.", call. = FALSE)
    },
    .package = "firex"
  )
  res <- resolve_aoi("Atlantis")
  expect_false(isTRUE(res))
  expect_match(attr(res, "message"), "Atlantis")
})

test_that("bundled place names resolve offline", {
  skip_if_not(exists("wri_place", mode = "function"))
  res <- tryCatch(resolve_aoi("Butte County, CA"), error = function(e) NULL)
  skip_if(is.null(res) || !isTRUE(res), "places module unavailable")
  expect_equal(attr(res, "type"), "place")
  expect_equal(terra::geomtype(attr(res, "geom")), "polygons")
  expect_gt(attr(res, "bbox")[["xmax"]], attr(res, "bbox")[["xmin"]])
})

test_that("path-like strings that do not exist fail without a place lookup", {
  testthat::local_mocked_bindings(
    .wri_as_spatvector = function(...) stop("place lookup should not run"),
    .package = "firex"
  )
  for (p in c("data/fire.shp", "perimeter.geojson", "C:\\gis\\aoi.gpkg", "~/x/y")) {
    res <- resolve_aoi(p)
    expect_false(isTRUE(res), info = p)
    expect_match(attr(res, "message"), "does not exist", info = p)
  }
  expect_true(.wri_looks_like_path("a/b"))
  expect_true(.wri_looks_like_path("x.SHP"))
  expect_false(.wri_looks_like_path("Butte County, CA"))
  expect_false(.wri_looks_like_path("St. Helens"))
})

# AOI preparation ----------------------------------------------------------------

test_that(".wri_prepare_aoi projects to the grid CRS and clips the window", {
  p <- .wri_prepare_aoi(c(-122, 37, -121, 38), aoi_crs = 4326)
  expect_true(isTRUE(p$overlap))
  expect_equal(attr(p$overlap, "status"), "inside")
  expect_true(terra::same.crs(p$geom_grid, "EPSG:5070"))
  # a bbox only crops: it is never used as a mask (SPEC section C)
  expect_false(p$polygonal)
  expect_true(isTRUE(attr(p$resolved, "geom_is_extent")))
  expect_equal(p$bbox_lonlat, c(xmin = -122, ymin = 37, xmax = -121, ymax = 38))
  # the densified box is wider than the four projected corners
  corners <- terra::ext(terra::project(
    terra::as.polygons(terra::ext(-122, -121, 37, 38), crs = "EPSG:4326"), "EPSG:5070"))
  expect_true(p$bbox_grid[["ymax"]] >= corners$ymax - 1e-6)
  expect_true(p$bbox_grid[["ymin"]] <= corners$ymin + 1e-6)
  expect_s4_class(p$window, "SpatExtent")
  expect_null(p$wkt)
  expect_match(.wri_aoi_wkt(p), "^POLYGON")
  expect_equal(.wri_aoi_wkt(NULL), "none")

  expect_null(.wri_prepare_aoi(NULL))
  expect_error(.wri_prepare_aoi(c(1, 2, 3)), "has no CRS")
})

test_that(".wri_prepare_aoi reports partial and no overlap with the grid", {
  far <- .wri_prepare_aoi(c(-80, -90, -60, -70), aoi_crs = 4326)
  expect_equal(attr(far$overlap, "status"), "none")
  expect_null(far$window)

  edge <- .wri_prepare_aoi(
    c(.wri_grid$xmin - 1000, 2e6, .wri_grid$xmin + 1000, 2.1e6), aoi_crs = 5070
  )
  expect_equal(attr(edge$overlap, "status"), "partial")
  expect_equal(edge$window$xmin[[1]], .wri_grid$xmin)

  # non-lonlat AOIs still get a lon/lat bbox for the 0.1 path
  merc <- .wri_prepare_aoi(c(-13580000, 4440000, -13470000, 4580000), aoi_crs = 3857)
  expect_true(all(is.finite(merc$bbox_lonlat)))
  expect_equal(attr(merc$overlap, "status"), "inside")
})

test_that("points are kept as geometry but are not polygonal", {
  pts <- terra::vect(cbind(c(-122, -121), c(37, 38)), crs = "EPSG:4326")
  p <- .wri_prepare_aoi(pts)
  expect_false(p$polygonal)
  expect_equal(terra::geomtype(p$geom), "points")
})

test_that(".wri_densify_rect only touches simple polygons", {
  box <- terra::as.polygons(terra::ext(0, 10, 0, 10), crs = "EPSG:4326")
  d <- .wri_densify_rect(box, n = 8L)
  expect_equal(nrow(terra::geom(d)), 4L * 8L + 1L)
  expect_equal(as.vector(terra::ext(d)), as.vector(terra::ext(box)))
  pts <- terra::vect(cbind(1:3, 1:3), crs = "EPSG:4326")
  expect_identical(.wri_densify_rect(pts), pts)
})

test_that("only real polygon geometries are polygonal (mask); extents crop", {
  th <- seq(0, 2 * pi, length.out = 30)
  circ <- terra::vect(cbind(-121.5 + 0.3 * cos(th), 37.5 + 0.3 * sin(th)),
                      type = "polygons", crs = "EPSG:4326")
  expect_true(.wri_prepare_aoi(circ)$polygonal)
  expect_false(isTRUE(attr(resolve_aoi(circ), "geom_is_extent")))

  # a box drawn as a SpatVector polygon is a real geometry and masks
  boxv <- terra::as.polygons(terra::ext(-122, -121, 37, 38), crs = "EPSG:4326")
  expect_true(.wri_prepare_aoi(boxv)$polygonal)

  # extents, rasters and numeric bboxes only crop
  expect_false(.wri_prepare_aoi(terra::ext(-122, -121, 37, 38), "EPSG:4326")$polygonal)
  r <- terra::rast(terra::ext(-122, -121, 37, 38), crs = "EPSG:4326")
  expect_false(.wri_prepare_aoi(r)$polygonal)
  expect_false(.wri_prepare_aoi(c(-2.2e6, 1.95e6, -2.1e6, 2.05e6), 5070)$polygonal)
})

test_that("empty or coordinate-less vector AOIs give a clear error", {
  empty <- terra::vect(cbind(-121.5, 37.5), crs = "EPSG:4326")[0]
  res <- resolve_aoi(empty)
  expect_false(isTRUE(res))
  expect_match(attr(res, "message"), "no usable extent", fixed = TRUE)
  expect_error(.wri_prepare_aoi(empty), "no usable extent", fixed = TRUE)
})
