# Regression tests for review findings in the places module (R/places.R).
# Offline: the bundled boundaries are used and the HTTP layer is mocked.

# Run wri_place() with the HTTP layer mocked; return the decoded `q` values
# sent to Nominatim. The mock answers with no features, so wri_place() errors.
sent_queries <- function(names) {
  old <- list(cache = .wri_env$geocode_cache, last = .wri_env$nominatim_last)
  withr::defer({
    .wri_env$geocode_cache <- old$cache
    .wri_env$nominatim_last <- old$last
  })
  qs <- character(0)
  local_mocked_bindings(.wri_http_download = function(url, dest, timeout) {
    q <- sub("&.*$", "", sub("^[^?]*\\?q=", "", url))
    qs <<- c(qs, utils::URLdecode(q))
    writeLines('{"type":"FeatureCollection","features":[]}', dest)
    NULL
  })
  for (nm in names) {
    .wri_env$geocode_cache <- NULL
    .wri_env$nominatim_last <- NULL # no rate-limit wait in tests
    expect_error(wri_place(nm, quiet = TRUE), "OpenStreetMap Nominatim",
                 info = nm)
  }
  qs
}

test_that("#11 geocoder query keeps the user's text, not normalised tokens", {
  got <- sent_queries(c(
    "Sierra Nevada", "Lake Washington", "Southern California",
    "Central Oregon", "Mount Washington", "Mount Shasta City CA",
    "Paradise, CA", "paradise ca", "Tiny Hamlet, BC", "Paradise, CA, USA",
    "Lake Washington, Seattle WA"
  ))
  expect_identical(got, c(
    "Sierra Nevada", "Lake Washington", "Southern California",
    "Central Oregon", "Mount Washington",
    "Mount Shasta City, California, United States",
    "Paradise, California, United States",
    "paradise, California, United States",
    "Tiny Hamlet, British Columbia, Canada",
    "Paradise, California, United States",
    "Lake Washington, Seattle, Washington, United States"
  ))
})

test_that("#11 only a 2-letter code or a state after a comma is expanded", {
  idx <- .wri_place_index()
  q <- function(x) .wri_geocode_query(x, idx)
  # full state names without a comma are sent as typed
  expect_identical(q("Paradise California"), "Paradise California")
  expect_identical(q("  Sierra Nevada "), "Sierra Nevada")
  # any spelling after a comma; the place part keeps its spelling
  expect_identical(q("Mount Shasta, Calif."),
                   "Mount Shasta, California, United States")
  expect_identical(q("Fort Collins Area, colorado"),
                   "Fort Collins Area, Colorado, United States")
  # trailing "Co" / "co" is a county suffix, "CO" is Colorado
  expect_identical(q("Foo Co"), "Foo Co")
  expect_identical(q("Foo Co."), "Foo Co.")
  expect_identical(q("Estes Park CO"),
                   "Estes Park, Colorado, United States")
  expect_identical(q("Whistler bc"), "Whistler, British Columbia, Canada")
})

test_that("#12 'Name Co' found in several states lists the candidates", {
  idx <- .wri_place_index()
  m <- .wri_match_place("Butte Co", index = idx)
  expect_equal(m$status, "ambiguous")
  expect_setequal(m$candidates$display, c("Butte County, CA",
                                          "Butte County, ID"))
  for (x in c("Lake Co", "Lake Co.", "lake co", "Park Co",
              "Washington Co")) {
    m <- .wri_match_place(x, index = idx)
    expect_equal(m$status, "ambiguous", info = x)
    expect_true("CO" %in% m$candidates$state, info = x)
    expect_gt(length(unique(m$candidates$state)), 1L)
  }
  m <- .wri_match_place("Lake Co", type = "county", index = idx)
  expect_equal(m$status, "ambiguous")
  expect_error(wri_place("Lake Co", geocode = FALSE),
               "'Lake Co' matches [0-9]+ places: .*Lake County, CO")
  expect_error(wri_place("Butte Co", geocode = FALSE),
               "'Butte Co' matches 2 places: Butte County, CA; Butte County, ID")
})

test_that("#12 'Co' still resolves when it is unambiguous or explicit", {
  idx <- .wri_place_index()
  hit <- function(x) {
    m <- .wri_match_place(x, index = idx)
    if (m$status == "ok") m$hit$display else m$status
  }
  # Larimer County exists only in Colorado
  expect_equal(hit("Larimer Co"), "Larimer County, CO")
  expect_equal(wri_place("Larimer Co", geocode = FALSE)$name,
               "Larimer County, CO")
  # an explicit Colorado
  for (x in c("Lake, CO", "Lake Co, CO", "Lake County, CO", "Lake Colorado",
              "Lake County Colorado", "Lake Co CO", "Lake, Colorado")) {
    expect_equal(hit(x), "Lake County, CO", info = x)
  }
  # other trailing states are unaffected
  expect_equal(hit("butte co ca"), "Butte County, CA")
  expect_equal(hit("lake co or"), "Lake County, OR")
})

test_that("#13 the HTTP helper always uses libcurl with the firex UA", {
  withr::local_options(download.file.method = "curl")
  seen <- NULL
  local_mocked_bindings(
    download.file = function(url, destfile, method, ...) {
      seen <<- list(method = method, ua = getOption("HTTPUserAgent"),
                    dots = list(...))
      0L
    },
    .package = "utils"
  )
  expect_null(.wri_http_download("https://example.invalid/x", tempfile(), 5))
  expect_identical(seen$method, "libcurl")
  expect_match(seen$ua, "^firex R package")
  # the UA is not duplicated in the headers
  expect_false("User-Agent" %in% names(seen$dots$headers))
})
