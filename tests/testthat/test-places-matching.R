# Place-name matching rules (module B). These tests run on a small
# hand-built attribute index, so they need neither terra nor the GeoPackage.

# A slice of the real bundled attribute tables, enough to exercise every rule.
fixture_place_tables <- function() {
  admin1 <- data.frame(
    name = c("Alaska", "British Columbia", "California", "Colorado", "Idaho",
             "Montana", "Nevada", "New Mexico", "Oregon", "Utah",
             "Washington", "Yukon"),
    abbrev = c("AK", "BC", "CA", "CO", "ID", "MT", "NV", "NM", "OR", "UT",
               "WA", "YT"),
    country = c("United States", "Canada", rep("United States", 9),
                "Canada"),
    type = c("State", "Province", rep("State", 9), "Territory"),
    stringsAsFactors = FALSE
  )
  a2 <- matrix(c(
    "Matanuska-Susitna", "Matanuska-Susitna Borough", "AK",
    "North Slope", "North Slope Borough", "AK",
    "Juneau", "Juneau City and Borough", "AK",
    "Yukon-Koyukuk", "Yukon-Koyukuk Census Area", "AK",
    "Anchorage", "Anchorage Municipality", "AK",
    "Butte", "Butte County", "CA",
    "Butte", "Butte County", "ID",
    "Lake", "Lake County", "CA",
    "Lake", "Lake County", "CO",
    "Lake", "Lake County", "MT",
    "Lake", "Lake County", "OR",
    "Sacramento", "Sacramento County", "CA",
    "Nevada", "Nevada County", "CA",
    "Washington", "Washington County", "OR",
    "Washington", "Washington County", "UT",
    "Carson City", "Carson City", "NV",
    "Do\u00f1a Ana", "Do\u00f1a Ana County", "NM",
    "Salt Lake", "Salt Lake County", "UT",
    "San Juan", "San Juan County", "NM",
    "San Juan", "San Juan County", "UT"
  ), ncol = 3, byrow = TRUE)
  st_names <- stats::setNames(admin1$name, admin1$abbrev)
  admin2 <- data.frame(
    name = a2[, 1], namelsad = a2[, 2], state = unname(st_names[a2[, 3]]),
    state_abbrev = a2[, 3], geoid = sprintf("%05d", seq_len(nrow(a2))),
    stringsAsFactors = FALSE
  )
  cities <- data.frame(
    name = c("Anchorage", "Butte", "Sacramento", "Vancouver", "Vancouver",
             "Carson City", "Salt Lake City", "St. George", "Coeur d'Alene",
             "Mt. Shasta", "Utqia\u0121vik", "Whitehorse", "Seattle",
             "Missoula"),
    state_abbrev = c("AK", "MT", "CA", "BC", "WA", "NV", "UT", "UT", "ID",
                     "CA", "AK", "YT", "WA", "MT"),
    country = c("United States", "United States", "United States", "Canada",
                rep("United States", 7), "Canada", "United States",
                "United States"),
    pop_max = c(260283, 33000, 1604000, 2313328, 160000, 55000, 966000,
                80000, 50000, 3500, 4500, 23000, 3074000, 70000),
    stringsAsFactors = FALSE
  )
  list(admin1 = admin1, admin2 = admin2, cities = cities)
}

fixture_index <- function() .wri_build_place_index(fixture_place_tables())

matched <- function(x, type = "auto", index = fixture_index()) {
  m <- .wri_match_place(x, type = type, index = index)
  if (m$status == "ok") m$hit$display else m$status
}

test_that("normalisation ignores case, accents, punctuation and apostrophes", {
  expect_equal(.wri_norm_place("  Butte   County,  CA. "), "butte county ca")
  expect_equal(.wri_norm_place("Do\u00f1a Ana"), "dona ana")
  expect_equal(.wri_norm_place("Utqia\u0121vik"), "utqiagvik")
  expect_equal(.wri_norm_place("Coeur d'Alene"), "coeur dalene")
  expect_equal(.wri_norm_place("Coeur d\u2019Alene"), "coeur dalene")
  expect_equal(.wri_norm_place("Saint George"), "st george")
  expect_equal(.wri_norm_place("Mount Shasta"), "mt shasta")
  expect_equal(.wri_norm_place(c("A & B", NA)), c("a and b", ""))
  expect_equal(.wri_place_key("Matanuska-Susitna"),
               .wri_place_key("matanuska susitna"))
})

test_that("states and provinces match by name, code and common variants", {
  idx <- fixture_index()
  for (x in c("California", "CA", "ca", "Calif.", "state of california",
              "California, USA")) {
    expect_equal(matched(x, index = idx), "California", info = x)
  }
  for (x in c("British Columbia", "british columbia", "BC", "b.c.")) {
    expect_equal(matched(x, index = idx), "British Columbia", info = x)
  }
  expect_equal(matched("Yukon Territory", index = idx), "Yukon")
  expect_equal(matched("YT", index = idx), "Yukon")
  expect_equal(matched("Washington State", index = idx), "Washington")
  m <- .wri_match_place("BC", index = idx)
  expect_equal(m$hit$type, "province")
  expect_equal(.wri_match_place("Yukon", index = idx)$hit$type, "territory")
})

test_that("counties match in all the usual spellings", {
  idx <- fixture_index()
  spellings <- c(
    "Butte County, CA", "Butte, California", "butte county california",
    "butte co ca", "Butte County California", "BUTTE COUNTY, CA, USA",
    "Butte Co., Calif."
  )
  for (x in spellings) {
    expect_equal(matched(x, index = idx), "Butte County, CA", info = x)
  }
  expect_equal(matched("Lake County, OR", index = idx), "Lake County, OR")
  expect_equal(matched("lake co or", index = idx), "Lake County, OR")
  expect_equal(matched("Dona Ana County, NM", index = idx),
               "Do\u00f1a Ana County, NM")
  expect_equal(matched("Do\u00f1a Ana", index = idx),
               "Do\u00f1a Ana County, NM")
  expect_equal(matched("Salt Lake County, Utah", index = idx),
               "Salt Lake County, UT")
  expect_equal(matched("San Juan, NM", index = idx), "San Juan County, NM")
})

test_that("Alaska boroughs, census areas and municipalities match", {
  idx <- fixture_index()
  expect_equal(matched("Matanuska-Susitna Borough", index = idx),
               "Matanuska-Susitna Borough, AK")
  expect_equal(matched("matanuska susitna", index = idx),
               "Matanuska-Susitna Borough, AK")
  expect_equal(matched("North Slope Borough, Alaska", index = idx),
               "North Slope Borough, AK")
  expect_equal(matched("Juneau City and Borough", index = idx),
               "Juneau City and Borough, AK")
  expect_equal(matched("Yukon-Koyukuk Census Area", index = idx),
               "Yukon-Koyukuk Census Area, AK")
  expect_equal(matched("Anchorage", index = idx),
               "Anchorage Municipality, AK")
})

test_that("a state name wins over a county of the same name, unless asked", {
  idx <- fixture_index()
  expect_equal(matched("Nevada", index = idx), "Nevada")
  expect_equal(matched("Nevada County", index = idx), "Nevada County, CA")
  expect_equal(matched("Nevada, CA", index = idx), "Nevada County, CA")
  expect_equal(matched("Nevada", type = "county", index = idx),
               "Nevada County, CA")
  expect_equal(matched("Nevada", type = "state", index = idx), "Nevada")
  expect_equal(matched("Washington, OR", index = idx),
               "Washington County, OR")
  expect_equal(matched("Butte County", type = "state", index = idx), "none")
})

test_that("ambiguous county names report every candidate", {
  idx <- fixture_index()
  m <- .wri_match_place("Lake County", index = idx)
  expect_equal(m$status, "ambiguous")
  expect_setequal(m$candidates$state, c("CA", "CO", "MT", "OR"))
  m <- .wri_match_place("Butte", index = idx)
  expect_equal(m$status, "ambiguous")
  # the Montana city is listed alongside the two counties
  expect_setequal(m$candidates$display,
                  c("Butte County, CA", "Butte County, ID", "Butte, MT"))
  expect_equal(.wri_match_place("Washington County", index = idx)$status,
               "ambiguous")
  # "co" alone is read as "county" when Colorado has no such county
  expect_equal(.wri_match_place("butte co", index = idx)$status, "ambiguous")
})

test_that("cities match, with county-first precedence and notes", {
  idx <- fixture_index()
  m <- .wri_match_place("Sacramento", index = idx)
  expect_equal(m$hit$display, "Sacramento County, CA")
  expect_match(m$note, "type = \"city\"", fixed = TRUE)
  expect_equal(matched("Sacramento", type = "city", index = idx),
               "Sacramento, CA")
  expect_equal(matched("city of Sacramento", index = idx), "Sacramento, CA")
  expect_equal(matched("Salt Lake City", index = idx), "Salt Lake City, UT")
  expect_equal(matched("Salt Lake", index = idx), "Salt Lake County, UT")
  expect_equal(matched("St. George, UT", index = idx), "St. George, UT")
  expect_equal(matched("Saint George", index = idx), "St. George, UT")
  expect_equal(matched("Coeur d Alene", index = idx), "Coeur d'Alene, ID")
  expect_equal(matched("Mount Shasta", index = idx), "Mt. Shasta, CA")
  expect_equal(matched("Utqiagvik", index = idx), "Utqia\u0121vik, AK")
  expect_equal(matched("Whitehorse, Yukon, Canada", index = idx),
               "Whitehorse, YT")
  expect_equal(matched("Seattle, Washington, USA", index = idx),
               "Seattle, WA")
  # consolidated city-county: county, without a redundant note
  m <- .wri_match_place("Carson City", index = idx)
  expect_equal(m$hit$display, "Carson City, NV")
  expect_null(m$note)
  # a city-only lookup never returns a county
  expect_equal(matched("Butte County, CA", type = "city", index = idx), "none")
})

test_that("duplicate city names pick the most populous unless a state is given", {
  idx <- fixture_index()
  m <- .wri_match_place("Vancouver", index = idx)
  expect_equal(m$hit$display, "Vancouver, BC")
  expect_match(m$note, "Vancouver, WA", fixed = TRUE)
  expect_equal(matched("Vancouver, WA", index = idx), "Vancouver, WA")
  expect_equal(matched("Vancouver BC", index = idx), "Vancouver, BC")
})

test_that("unknown names return none with spelling suggestions", {
  idx <- fixture_index()
  expect_equal(matched("Buttte County", index = idx), "none")
  sug <- .wri_place_suggest("Buttte County", idx)
  expect_true("Butte County, CA" %in% sug)
  expect_true(any(grepl("(city)", sug, fixed = TRUE)))
  expect_length(.wri_place_suggest("zzqqxx", idx), 0)
  expect_equal(matched("Paradise, CA", index = idx), "none")
  # state-specific suggestions come first
  sug <- .wri_place_suggest("Lake Cnty, MT", idx)
  expect_equal(sug[1], "Lake County, MT")
})

test_that("geocoder queries spell out the state so CA is not Canada", {
  idx <- fixture_index()
  expect_equal(.wri_geocode_query("Paradise, CA", idx),
               "Paradise, California, United States")
  expect_equal(.wri_geocode_query("paradise ca", idx),
               "paradise, California, United States")
  expect_equal(.wri_geocode_query("Kelowna, BC", idx),
               "Kelowna, British Columbia, Canada")
  expect_equal(.wri_geocode_query("Yosemite National Park", idx),
               "Yosemite National Park")
})

test_that("state resolution accepts names and codes and rejects others", {
  idx <- fixture_index()
  expect_equal(.wri_resolve_states(c("ca", "Oregon", "BC", "yt"), idx),
               c("CA", "OR", "BC", "YT"))
  expect_equal(.wri_resolve_states(c("CA", "California"), idx), "CA")
  expect_error(.wri_resolve_states(c("CA", "Texas"), idx),
               "Unknown state / province: 'Texas'")
  expect_error(.wri_resolve_states(NA_character_, idx), "character vector")
  expect_error(.wri_resolve_states(1, idx), "character vector")
})

test_that("geodesic circles have the requested radius", {
  cc <- .wri_circle_coords(c(-121, -150), c(39, 64), c(10, 1))
  expect_equal(colnames(cc), c("id", "part", "x", "y"))
  expect_equal(as.numeric(table(cc[, "id"])), c(90, 90))
  # 10 km north-south half-width ~ 0.0899 degrees of latitude
  y1 <- cc[cc[, "id"] == 1, "y"]
  expect_equal(diff(range(y1)) / 2, 10 / 111.195, tolerance = 1e-3)
  # in Alaska the circle is wider in degrees of longitude than latitude
  p2 <- cc[cc[, "id"] == 2, ]
  expect_gt(diff(range(p2[, "x"])), 1.9 * diff(range(p2[, "y"])))
})

test_that("lon/lat columns are found by name or position", {
  expect_equal(.wri_lonlat_columns(data.frame(Latitude = 1, Longitude = 2)),
               list(lon = 2, lat = 1, cols = c(2L, 1L)))
  expect_equal(.wri_lonlat_columns(data.frame(lng = 3, lat = 4)),
               list(lon = 3, lat = 4, cols = c(1L, 2L)))
  expect_equal(.wri_lonlat_columns(cbind(5, 6)),
               list(lon = 5, lat = 6, cols = c(1L, 2L)))
  expect_error(.wri_lonlat_columns(matrix(1, ncol = 1)), "two columns")
  # factors use their labels, not their integer codes; text becomes NA
  # without a coercion warning
  f <- data.frame(lon = factor(c("-120.5", "-119")), lat = c("40", "oops"))
  expect_silent(xy <- .wri_lonlat_columns(f))
  expect_equal(xy$lon, c(-120.5, -119))
  expect_equal(xy$lat, c(40, NA))
})

test_that("Nominatim requests are rate-limited, cached and identify firex", {
  old <- list(cache = .wri_env$geocode_cache, last = .wri_env$nominatim_last)
  withr::defer({
    .wri_env$geocode_cache <- old$cache
    .wri_env$nominatim_last <- old$last
  })
  .wri_env$geocode_cache <- NULL
  .wri_env$nominatim_last <- NULL

  calls <- list()
  local_mocked_bindings(.wri_http_download = function(url, dest, timeout) {
    calls[[length(calls) + 1L]] <<- list(url = url, time = Sys.time(),
                                         ua = getOption("HTTPUserAgent"))
    writeLines('{"type":"FeatureCollection","features":[]}', dest)
    NULL
  })
  r1 <- .wri_nominatim("Nowhere One")
  r2 <- .wri_nominatim("Nowhere Two")
  r3 <- .wri_nominatim("Nowhere One") # cached: no new request
  expect_null(r1$geom)
  expect_null(r2$geom)
  expect_length(calls, 2)
  gap <- as.numeric(difftime(calls[[2]]$time, calls[[1]]$time, units = "secs"))
  expect_gte(gap, 1)
  u <- calls[[1]]$url
  expect_match(u, "^https://nominatim.openstreetmap.org/search\\?q=Nowhere%20One")
  expect_match(u, "format=geojson", fixed = TRUE)
  expect_match(u, "polygon_geojson=1", fixed = TRUE)
  expect_match(u, "limit=1", fixed = TRUE)
})

test_that("Nominatim failures give an actionable error", {
  old <- list(cache = .wri_env$geocode_cache, last = .wri_env$nominatim_last)
  withr::defer({
    .wri_env$geocode_cache <- old$cache
    .wri_env$nominatim_last <- old$last
  })
  .wri_env$geocode_cache <- NULL
  .wri_env$nominatim_last <- NULL
  local_mocked_bindings(
    .wri_http_download = function(url, dest, timeout) "Could not resolve host"
  )
  expect_error(.wri_nominatim("Somewhere"),
               "Could not reach OpenStreetMap Nominatim.*Could not resolve")
})

test_that("the HTTP helper restores options", {
  before <- options("HTTPUserAgent", "timeout")
  # an unreachable file URL fails fast without touching the network
  msg <- .wri_http_download("file:///nonexistent/firex-test", tempfile(), 3)
  expect_type(msg, "character")
  expect_identical(options("HTTPUserAgent", "timeout"), before)
})
