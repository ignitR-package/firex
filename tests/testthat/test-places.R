# Places & boundaries on the real bundled GeoPackage (module B).
# Everything here is offline except the last test (Nominatim, opt-in).

skip_if_not_installed("terra")

area_km2 <- function(v) sum(terra::expanse(v, unit = "km"))

test_that("wri_boundaries() returns the bundled layers in EPSG:4326", {
  st <- wri_boundaries()
  expect_s4_class(st, "SpatVector")
  expect_equal(nrow(st), 14)
  expect_true(terra::same.crs(st, "EPSG:4326"))
  expect_true(all(c("name", "abbrev", "country", "type") %in% names(st)))
  expect_setequal(
    st$abbrev,
    c("AK", "AZ", "CA", "CO", "ID", "MT", "NV", "NM", "OR", "UT", "WA",
      "WY", "BC", "YT")
  )

  co <- wri_boundaries("county")
  expect_equal(terra::geomtype(co), "polygons")
  expect_true(all(c("name", "namelsad", "state", "state_abbrev", "geoid") %in%
                    names(co)))
  expect_gt(nrow(co), 400)

  ci <- wri_boundaries("city")
  expect_equal(terra::geomtype(ci), "points")
})

test_that("wri_boundaries() filters by state names or codes", {
  pnw <- wri_boundaries("county", states = c("or", "Washington"))
  expect_setequal(unique(pnw$state_abbrev), c("OR", "WA"))
  expect_equal(nrow(pnw), 36 + 39)
  ca <- wri_boundaries("state", states = "British Columbia")
  expect_equal(ca$abbrev, "BC")
  expect_error(wri_boundaries("county", states = "BC"), "no county-level")
  expect_warning(
    mixed <- wri_boundaries("county", states = c("BC", "MT")),
    "US counties only"
  )
  expect_equal(unique(mixed$state_abbrev), "MT")
  expect_error(wri_boundaries(states = "Texas"), "Unknown state")
  expect_error(wri_boundaries("province"), "should be one of")
})

test_that("returned boundaries are copies, not the session cache", {
  a <- wri_boundaries()
  a$name <- "changed"
  expect_false("changed" %in% wri_boundaries()$name)
})

test_that("wri_study_area() dissolves the 14 admin-1 units", {
  sa <- wri_study_area()
  expect_s4_class(sa, "SpatVector")
  expect_equal(nrow(sa), 1)
  expect_equal(sa$n_units, 14)
  expect_equal(sa$type, "study_area")
  expect_true(terra::same.crs(sa, "EPSG:4326"))
  st <- wri_boundaries()
  # dissolving only removes shared edges: area matches the units' total
  expect_equal(area_km2(sa), area_km2(st), tolerance = 0.01)
  # every unit lies inside the outline
  pts <- terra::centroids(st, inside = TRUE)
  expect_true(all(terra::is.related(pts, sa, "intersects")))
})

test_that("wri_place() finds states, provinces and counties offline", {
  ca <- wri_place("CA", geocode = FALSE)
  expect_s4_class(ca, "SpatVector")
  expect_equal(names(ca), c("name", "type", "source"))
  expect_equal(ca$name, "California")
  expect_equal(ca$type, "state")
  expect_true(terra::same.crs(ca, "EPSG:4326"))

  bc <- wri_place("british columbia", geocode = FALSE)
  expect_equal(bc$type, "province")
  expect_match(bc$source, "Natural Earth")

  spellings <- c("Butte County, CA", "Butte, California",
                 "butte county california", "butte co ca")
  for (x in spellings) {
    v <- wri_place(x, geocode = FALSE)
    expect_equal(v$name, "Butte County, CA", info = x)
    expect_equal(v$type, "county", info = x)
    expect_match(v$source, "US Census", info = x)
  }
  ak <- wri_place("Matanuska-Susitna", geocode = FALSE)
  expect_equal(ak$name, "Matanuska-Susitna Borough, AK")
  expect_equal(wri_place("Yukon-Koyukuk census area", geocode = FALSE)$name,
               "Yukon-Koyukuk Census Area, AK")
})

test_that("wri_place() returns one feature per input, in order", {
  v <- wri_place(c("Oregon", "butte co ca", "BC", "Oregon"),
                 geocode = FALSE)
  expect_equal(nrow(v), 4)
  expect_equal(v$name,
               c("Oregon", "Butte County, CA", "British Columbia", "Oregon"))
  expect_equal(v$type, c("state", "county", "province", "state"))
  expect_equal(terra::geomtype(v), "polygons")
  # factors work too
  expect_equal(wri_place(factor("Utah"), geocode = FALSE)$name, "Utah")
})

test_that("cities become 10 km circles with type 'city'", {
  expect_message(
    s <- wri_place("Sacramento", geocode = FALSE),
    "city"
  )
  expect_equal(s$type, "county")
  m <- wri_place("Missoula", type = "city", geocode = FALSE)
  expect_equal(m$name, "Missoula, MT")
  expect_equal(m$type, "city")
  expect_match(m$source, "10 km buffer")
  expect_equal(area_km2(m), pi * 10^2, tolerance = 0.02)
  expect_silent(wri_place("Salt Lake City", geocode = FALSE, quiet = TRUE))
  mixed <- wri_place(c("Salt Lake City", "Utah"), geocode = FALSE)
  expect_equal(mixed$type, c("city", "state"))
})

test_that("ambiguous and unknown names give helpful errors", {
  expect_error(wri_place("Lake County", geocode = FALSE),
               "matches 4 places.*Lake County, CA.*Lake County, OR")
  expect_error(wri_place("Lake County", geocode = FALSE),
               "Add the state")
  # ambiguity is an error even when geocoding is allowed
  expect_error(wri_place("Lake County"), "matches 4 places")
  expect_error(wri_place("Buttte County", geocode = FALSE),
               "Did you mean: Butte County")
  expect_error(wri_place("Nowhereville", geocode = FALSE),
               "No bundled place matches 'Nowhereville'")
  expect_error(wri_place(c("Utah", NA)), "position\\(s\\) 2")
  expect_error(wri_place(""), "missing or empty")
  expect_error(wri_place(42), "character vector")
  expect_error(wri_place("Utah", geocode = NA), "TRUE or FALSE")
  expect_error(wri_place("Utah", type = "geocode", geocode = FALSE),
               "needs geocode = TRUE")
  expect_error(wri_place("Utah", timeout = "a"), "positive number")
  expect_error(wri_place("Utah", timeout = 0), "positive number")
})

test_that("type = 'state' / 'county' never fall back to the geocoder", {
  local_mocked_bindings(.wri_nominatim = function(query, timeout = 20) {
    stop("the geocoder must not be called")
  })
  expect_error(wri_place("Butte County, CA", type = "state"),
               "No bundled place matches.*type = \"state\"")
  expect_error(wri_place("Texas", type = "state"),
               "type = \"auto\" to also search")
  expect_error(wri_place("Oregon", type = "county"),
               "No bundled place matches.*type = \"county\"")
  # bundled matches still work with the explicit types
  expect_equal(wri_place("Butte County, CA", type = "county")$name,
               "Butte County, CA")
})

test_that("geocoding goes through Nominatim and buffers points (mocked)", {
  pt <- terra::vect(cbind(-121.6, 39.76), crs = "EPSG:4326")
  local_mocked_bindings(.wri_nominatim = function(query, timeout = 20) {
    expect_equal(query, "Paradise, California, United States")
    list(geom = pt, display_name = "Paradise, Butte County, California")
  })
  expect_message(
    v <- wri_place("Paradise, CA"),
    "Geocoded with OpenStreetMap Nominatim"
  )
  expect_equal(v$name, "Paradise, CA")
  expect_equal(v$type, "geocoded")
  expect_match(v$source, "OpenStreetMap")
  expect_equal(terra::geomtype(v), "polygons")
  expect_equal(area_km2(v), pi, tolerance = 0.02)
  expect_silent(wri_place("Paradise, CA", quiet = TRUE))

  # combined with bundled places, still one feature per input
  both <- wri_place(c("Paradise, CA", "Butte County, CA"), quiet = TRUE)
  expect_equal(both$type, c("geocoded", "county"))
})

test_that("no geocoder result is an error; outside the West warns", {
  local_mocked_bindings(.wri_nominatim = function(query, timeout = 20) {
    list(geom = NULL, display_name = NA_character_)
  })
  expect_error(wri_place("Nowhereville"),
               "bundled boundaries or by OpenStreetMap Nominatim")

  far <- terra::vect(cbind(-77.04, 38.9), crs = "EPSG:4326")
  local_mocked_bindings(.wri_nominatim = function(query, timeout = 20) {
    list(geom = far, display_name = "Washington, District of Columbia")
  })
  expect_warning(wri_place("Washington DC", quiet = TRUE),
                 "outside the WRI study area")
})

test_that("wri_point() is vectorised and buffers by buffer_km", {
  p <- wri_point(-121.6, 39.76)
  expect_s4_class(p, "SpatVector")
  expect_equal(names(p), c("name", "type", "source"))
  expect_equal(p$type, "point")
  expect_equal(area_km2(p), pi, tolerance = 0.02)

  v <- wri_point(c(-122.4, -105.3, -149.9), c(37.8, 40.0, 61.2),
                 buffer_km = c(2, 10, 5), name = c("a", "b", "c"))
  expect_equal(nrow(v), 3)
  expect_equal(v$name, c("a", "b", "c"))
  expect_equal(terra::expanse(v, unit = "km"), pi * c(2, 10, 5)^2,
               tolerance = 0.02)
  expect_match(v$source[2], "10 km buffer")

  # recycling and alternative inputs
  expect_equal(nrow(wri_point(c(-120, -119), 40, buffer_km = 3)), 2)
  expect_equal(nrow(wri_point(c(-120, 40))), 1)
  df <- data.frame(latitude = c(40, 41), longitude = c(-120, -119))
  expect_equal(nrow(wri_point(df, buffer_km = 1)), 2)
  expect_equal(terra::crds(wri_point(df, buffer_km = 0))[, "x"], c(-120, -119))

  # buffer_km = 0 gives points
  pts <- wri_point(c(-120, -119), c(40, 41), buffer_km = 0)
  expect_equal(terra::geomtype(pts), "points")
})

test_that("wri_point() validates its input", {
  expect_error(wri_point(-120), "both `lon` and `lat`")
  expect_error(wri_point("a", 40), "numeric")
  expect_error(wri_point(40, -200), "did you swap them")
  expect_error(wri_point(-2e6, 2e6), "Invalid coordinates")
  expect_error(wri_point(-120, NA), "Invalid coordinates at position\\(s\\) 1")
  expect_error(wri_point(-120, 40, buffer_km = -1), "non-negative")
  expect_error(wri_point(-120, 40, buffer_km = 5000), "kilometres")
  expect_error(wri_point(c(-120, -119, -118), c(40, 41)), "same length")
  expect_error(wri_point(c(-120, -119), c(40, 41), buffer_km = c(0, 1)),
               "all zero")
})

test_that("wri_place_names() lists what wri_place() can find", {
  all <- wri_place_names()
  expect_s3_class(all, "data.frame")
  expect_equal(names(all), c("name", "type", "state", "country", "population"))
  expect_true("Butte County, CA" %in% all$name)
  mt <- wri_place_names(type = "county", states = "Montana")
  expect_true(all(mt$state == "MT"))
  expect_true(all(mt$type == "county"))
  san <- wri_place_names("^San ")
  expect_true(all(grepl("^San ", san$name)))
  expect_error(wri_place_names("("), "not a valid regular expression")
  expect_equal(nrow(wri_place_names("no such place zzz")), 0)
  # every listed name round-trips through wri_place()
  some <- all$name[all$type == "county"][1:20]
  expect_equal(wri_place(some, geocode = FALSE, quiet = TRUE)$name, some)
})

test_that(".wri_as_spatvector() handles NULL, SpatVector, names and files", {
  expect_null(.wri_as_spatvector(NULL))

  st <- wri_boundaries(states = "UT")
  expect_identical(.wri_as_spatvector(st), st)
  expect_error(.wri_as_spatvector(st, aoi_crs = 5070), "already has a CRS")
  expect_s4_class(.wri_as_spatvector(st, aoi_crs = "EPSG:4326"), "SpatVector")

  v <- .wri_as_spatvector("Butte County, CA", geocode = FALSE)
  expect_equal(v$name, "Butte County, CA")
  v2 <- .wri_as_spatvector(c("Utah", "Idaho"), geocode = FALSE)
  expect_equal(nrow(v2), 2)

  path <- tempfile(fileext = ".gpkg")
  withr::defer(unlink(path))
  terra::writeVector(st, path)
  from_file <- .wri_as_spatvector(path)
  expect_equal(nrow(from_file), 1)
  expect_true(terra::same.crs(from_file, "EPSG:4326"))

  bad <- tempfile(fileext = ".txt")
  withr::defer(unlink(bad))
  writeLines("not spatial", bad)
  expect_error(.wri_as_spatvector(bad), "Could not read")

  expect_error(.wri_as_spatvector(list(1)), "Unsupported area of interest")
  expect_error(.wri_as_spatvector(NA_character_), "without NA")
  expect_error(.wri_as_spatvector(st[st$name == "none", ]), "no features")
})

test_that(".wri_as_spatvector() handles bboxes, extents, rasters, points", {
  b <- .wri_as_spatvector(c(-122, 37, -121, 38))
  expect_true(terra::same.crs(b, "EPSG:4326"))
  expect_equal(as.vector(terra::ext(b)), c(xmin = -122, xmax = -121,
                                           ymin = 37, ymax = 38))
  b5070 <- .wri_as_spatvector(c(-2200000, 1950000, -2190000, 1960000))
  expect_true(terra::same.crs(b5070, "EPSG:5070"))
  expect_error(.wri_as_spatvector(c(1, 2, 3)), "xmin, ymin, xmax, ymax")

  e <- terra::ext(-2200000, -2190000, 1950000, 1960000)
  expect_error(.wri_as_spatvector(e), "no CRS")
  expect_true(terra::same.crs(.wri_as_spatvector(e, aoi_crs = 5070),
                              "EPSG:5070"))

  r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 180, ymin = 0,
                   ymax = 180, crs = "EPSG:5070")
  rv <- .wri_as_spatvector(r)
  expect_equal(terra::geomtype(rv), "polygons")
  expect_true(terra::same.crs(rv, "EPSG:5070"))

  pts <- .wri_as_spatvector(data.frame(lon = c(-120, -119), lat = c(40, 41)))
  expect_equal(terra::geomtype(pts), "points")
  expect_equal(nrow(pts), 2)
  expect_error(.wri_as_spatvector(c(-122, 37, -121, 38), aoi_crs = "nope"),
               "not recognized")
})

test_that(".wri_as_spatvector() validates coordinate tables and keeps columns", {
  sites <- data.frame(site = c("a", "b"), lon = c(-120, -119),
                      lat = c(40, 41), elev = c(1200, 900))
  v <- .wri_as_spatvector(sites)
  expect_equal(names(v), c("site", "elev"))
  expect_equal(v$site, c("a", "b"))
  expect_equal(unname(terra::crds(v)[, "x"]), c(-120, -119))
  expect_true(terra::same.crs(v, "EPSG:4326"))

  expect_error(.wri_as_spatvector(data.frame(lon = c(-120, NA),
                                             lat = c(40, 41))),
               "row\\(s\\) 2")
  expect_error(.wri_as_spatvector(data.frame(lon = c("x", "-119"),
                                             lat = c(40, 41))),
               "non-numeric coordinates")
  # projected coordinates are not silently labelled as degrees
  m <- cbind(x = -2200000, y = 1950000)
  expect_true(terra::same.crs(.wri_as_spatvector(m), "EPSG:5070"))
  expect_true(terra::same.crs(.wri_as_spatvector(m, aoi_crs = 5070),
                              "EPSG:5070"))
  # factors are place names, like character
  expect_equal(.wri_as_spatvector(factor("Utah"), geocode = FALSE)$name,
               "Utah")
})

test_that(".wri_norm_crs() accepts codes, WKT and sf crs objects", {
  expect_null(.wri_norm_crs(NULL))
  expect_equal(.wri_norm_crs(4326), "EPSG:4326")
  expect_equal(.wri_norm_crs("5070"), "EPSG:5070")
  expect_equal(.wri_norm_crs("EPSG:4326"), "EPSG:4326")
  expect_error(.wri_norm_crs(c(4326, 5070)), "single EPSG code")
  expect_error(.wri_norm_crs(NA), "single EPSG code")
  expect_error(.wri_norm_crs(TRUE), "single EPSG code")
  # unknown codes are one clean error, without a GDAL warning
  expect_warning(
    expect_error(.wri_norm_crs(99999999), "not recognized"),
    regexp = NA
  )
  skip_if_not_installed("sf")
  wkt <- .wri_norm_crs(sf::st_crs(4326))
  expect_true(terra::same.crs(wkt, "EPSG:4326"))
})

test_that(".wri_as_spatvector() accepts sf objects when sf is installed", {
  skip_if_not_installed("sf")
  st <- wri_boundaries(states = c("UT", "NV"))
  s <- sf::st_as_sf(st)
  v <- .wri_as_spatvector(s)
  expect_s4_class(v, "SpatVector")
  expect_equal(nrow(v), 2)
  expect_equal(nrow(.wri_as_spatvector(sf::st_geometry(s))), 2)
  expect_equal(nrow(.wri_as_spatvector(sf::st_geometry(s)[[1]],
                                       aoi_crs = 4326)), 1)
})

test_that("Nominatim geocodes a real place (remote)", {
  skip_if_not_remote()
  skip_if_offline("nominatim.openstreetmap.org")
  expect_message(
    v <- wri_place("Paradise, CA", type = "geocode"),
    "Geocoded with OpenStreetMap Nominatim"
  )
  expect_equal(v$type, "geocoded")
  expect_true(terra::same.crs(v, "EPSG:4326"))
  ctr <- terra::crds(terra::centroids(v))
  expect_equal(unname(ctr[1, ]), c(-121.6, 39.76), tolerance = 0.01)
  # cached for the session: the second call does not wait for the rate limit
  t0 <- Sys.time()
  wri_place("Paradise, CA", type = "geocode", quiet = TRUE)
  expect_lt(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
})
