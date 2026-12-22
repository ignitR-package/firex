# Catalog & dictionary (module A) ----------------------------------------------

stac_item_ids <- function() {
  dir <- system.file("stac", "c", "wri", "items", package = "firex")
  tools::file_path_sans_ext(list.files(dir, pattern = "\\.json$"))
}

# Dictionary -------------------------------------------------------------------

test_that("dictionary has exactly one row per STAC layer id (82)", {
  dict <- .wri_dictionary(refresh = TRUE)
  ids <- stac_item_ids()
  expect_length(ids, 82)
  expect_equal(nrow(dict), 82)
  expect_false(anyDuplicated(dict$id) > 0)
  expect_setequal(dict$id, ids)
})

test_that("dictionary has the specified columns and sane content", {
  dict <- .wri_dictionary()
  expect_named(dict, c("id", "label", "short_label", "level", "domain", "subdomain",
                       "dimension", "indicator", "description", "source", "units",
                       "higher_is_better", "experimental", "size_mb"))
  expect_true(all(nzchar(dict$label)))
  expect_false(anyDuplicated(dict$label) > 0)
  expect_true(all(nchar(dict$short_label) <= 28))
  expect_true(all(nchar(dict$description) > 20))
  expect_true(all(nchar(dict$source) > 5))
  expect_true(all(dict$level %in% c("index", "domain", "dimension", "indicator")))
  expect_true(all(dict$higher_is_better))
  expect_true(is.numeric(dict$size_mb))
  expect_true(all(dict$size_mb > 0))
  is_score <- dict$id == "WRI_score" | grepl("domain_score$", dict$id)
  expect_true(all(grepl("^score 0.100$", dict$units[is_score])))
  expect_true(all(grepl("^indicator 0.1$", dict$units[!is_score])))
})

test_that("every id parses to a level that matches the dictionary", {
  dict <- .wri_dictionary()
  p <- .wri_parse_id(dict$id)
  expect_false(anyNA(p$level))
  expect_equal(p$level, dict$level)
  expect_equal(p$domain, dict$domain)
  expect_equal(p$subdomain, dict$subdomain)
  expect_equal(p$dimension, dict$dimension)
  expect_equal(p$indicator, dict$indicator)
  expect_equal(p$experimental, dict$experimental)
  expect_true(all(dict$domain %in% c(.wri_domain_ids, NA)))
})

test_that("catalog quirks are fixed: WRI score, sense of place, iconic species", {
  dict <- .wri_dictionary()
  row <- function(id) dict[dict$id == id, ]

  # WRI_score has wri_domain "unknown" in STAC -> index, no domain.
  expect_equal(row("WRI_score")$level, "index")
  expect_true(is.na(row("WRI_score")$domain))

  # Sense-of-place aggregates and indicators share domain + subdomain.
  sop <- dict[grepl("^sense_of_place_", dict$id), ]
  expect_true(all(sop$domain == "sense_of_place"))
  expect_true(all(sop$subdomain[grepl("iconic_places", sop$id)] == "iconic_places"))
  expect_true(all(sop$subdomain[grepl("iconic_species", sop$id)] == "iconic_species"))
  expect_equal(row("sense_of_place_iconic_places_domain_score")$level, "domain")

  # The three iconic-species indicators with NULL STAC dimension.
  expect_equal(row("sense_of_place_iconic_species_area_recovery")$dimension, "recovery")
  expect_equal(row("sense_of_place_iconic_species_traits_recovery")$dimension, "recovery")
  expect_equal(row("sense_of_place_iconic_species_traits_resistance")$dimension, "resistance")
  expect_equal(row("sense_of_place_iconic_species_area_recovery")$indicator, "area")

  # Only the leaked test layer is experimental.
  expect_equal(dict$id[dict$experimental],
               "infrastructure_resistance_wildland_urban_interface_test")
})

test_that(".wri_parse_id handles odd input without error", {
  p <- .wri_parse_id(c("", NA, "not_a_layer", "water", "water_bogus"))
  expect_true(all(is.na(p$level)))
  expect_equal(nrow(.wri_parse_id(character())), 0)
})

# Catalog ----------------------------------------------------------------------

test_that(".wri_catalog joins STAC and dictionary and is cached", {
  cat1 <- .wri_catalog(refresh = TRUE)
  expect_equal(nrow(cat1), 82)
  expect_named(cat1, c("id", "label", "short_label", "level", "domain", "subdomain",
                       "dimension", "indicator", "description", "source", "units",
                       "size_mb", "url", "experimental", "higher_is_better"))
  expect_true(all(grepl("^https://.*\\.tif$", cat1$url)))
  expect_equal(cat1$id[1], "WRI_score")
  expect_identical(.wri_catalog(), cat1)
})

test_that(".wri_catalog fills unknown STAC ids from the id itself", {
  auto <- .wri_auto_dictionary(c("water_status_new_thing", "species_resilience"))
  expect_equal(auto$level, c("indicator", "dimension"))
  expect_equal(auto$domain, c("water", "species"))
  expect_true(all(nchar(auto$short_label) <= 28))
  expect_match(auto$source[1], "Unknown")
})

test_that(".wri_layer_row returns one row, case-insensitively", {
  r <- .wri_layer_row("water_status")
  expect_equal(nrow(r), 1)
  expect_equal(r$id, "water_status")
  expect_equal(.wri_layer_row("wri_SCORE")$id, "WRI_score")
  expect_equal(.wri_layer_row("water_status.tif")$id, "water_status")
  expect_error(.wri_layer_row(c("water_status", "WRI_score")), "exactly one")
})

test_that("unknown ids give 'Did you mean' suggestions", {
  expect_error(.wri_layer_row("water_statsu"), "Did you mean \"water_status\"")
  expect_error(.wri_layer_row("asthma"), "air_quality_resistance_asthma")
  expect_error(.wri_resolve_ids(c("WRI_score", "bogus_a", "bogus_b")), "bogus_a")
  expect_error(.wri_resolve_ids(NA_character_), "character vector")
  expect_error(.wri_resolve_ids(1), "character vector")
  expect_equal(.wri_resolve_ids(data.frame(id = "WRI_score")), "WRI_score")
})

test_that(".wri_suggest ranks typos and fragments", {
  ids <- c("water_status", "water_resistance", "species_status", "WRI_score")
  expect_equal(.wri_suggest("water_statsu", ids)[1], "water_status")
  expect_equal(.wri_suggest("wri", ids)[1], "WRI_score")
  expect_equal(.wri_suggest("zzzzzzzzzzzz", ids), character())
  expect_equal(.wri_suggest(NA, ids), character())
  expect_equal(.wri_suggest("x", character()), character())
})

test_that(".wri_layer_label falls back to the id", {
  expect_equal(.wri_layer_label("WRI_score"), "Wildfire Resilience Index score")
  expect_equal(.wri_layer_label("WRI_score", short = TRUE), "WRI score")
  expect_equal(.wri_layer_label(c("water_status", "my_layer"))[2], "my_layer")
  expect_equal(.wri_layer_label(character()), character())
})

# Domain matching --------------------------------------------------------------

test_that(".wri_match_domain accepts ids, labels, case and sub-domains", {
  expect_equal(.wri_match_domain("Air quality"), "air_quality")
  expect_equal(.wri_match_domain("AIR_QUALITY"), "air_quality")
  expect_equal(.wri_match_domain("air"), "air_quality")
  expect_equal(.wri_match_domain("Iconic places"), "iconic_places")
  expect_equal(.wri_match_domain("sense_of_place_iconic_species"), "iconic_species")
  expect_equal(.wri_match_domain("Sense of Place"), "sense_of_place")
  expect_equal(.wri_match_domain("biodiversity"), "species")
  expect_equal(.wri_match_domain(c("water", "Water", "species")), c("water", "species"))
  expect_error(.wri_match_domain("fire"), "Unknown WRI domain")
  expect_error(.wri_match_domain("watr"), "did you mean \"water\"")
  expect_error(.wri_match_domain(NA_character_), "character vector")
  expect_error(.wri_match_domain(3), "character vector")
})

test_that("dimension and level matching", {
  expect_equal(.wri_match_dimension("Domain score"), "domain_score")
  expect_equal(.wri_match_dimension(c("status", "Resilience")), c("status", "resilience"))
  expect_error(.wri_match_dimension("health"), "Unknown dimension")
  expect_equal(.wri_match_level("indicators"), "indicator")
  expect_equal(.wri_match_level("aggregate"), c("index", "domain", "dimension"))
  expect_error(.wri_match_level("leaf"), "Unknown level")
})

# wri_layers -------------------------------------------------------------------

test_that("wri_layers hides experimental layers by default", {
  x <- wri_layers()
  expect_s3_class(x, "wri_layers")
  expect_s3_class(x, "data.frame")
  expect_equal(nrow(x), 81)
  expect_false(any(x$experimental))
  expect_named(x, c("id", "label", "level", "domain", "subdomain", "dimension",
                    "indicator", "units", "size_mb", "url", "description",
                    "experimental"))
  all <- wri_layers(include_experimental = TRUE)
  expect_equal(nrow(all), 82)
  expect_error(wri_layers(include_experimental = NA), "TRUE or FALSE")
})

test_that("wri_layers filters by domain, dimension and level", {
  expect_identical(wri_layers(domain = "Air quality")$id,
                   wri_layers(domain = "air_quality")$id)
  water <- wri_layers(domain = "water")
  expect_true(all(water$domain == "water"))
  expect_equal(nrow(water), 8)

  places <- wri_layers(domain = "iconic_places")
  expect_true(all(places$subdomain == "iconic_places"))
  sop <- wri_layers(domain = "sense of place")
  expect_true(all(c("iconic_places", "iconic_species") %in% sop$subdomain))

  doms <- wri_layers(level = "domain")
  expect_equal(nrow(doms), 9)
  expect_true(all(grepl("domain_score$", doms$id)))

  res <- wri_layers(domain = c("water", "species"), dimension = "resilience")
  expect_setequal(res$id, c("water_resilience", "species_resilience"))
  expect_equal(nrow(wri_layers(level = "index")), 1)
  expect_equal(nrow(wri_layers(domain = "natural_habitats", level = "indicator")), 0)

  s <- wri_layers(domain = "air quality", search = "asthma")
  expect_equal(s$id[1], "air_quality_resistance_asthma")
})

test_that("print.wri_layers groups by domain and returns invisibly", {
  x <- wri_layers()
  out <- capture.output(res <- withVisible(print(x)))
  expect_false(res$visible)
  expect_identical(res$value, x)
  expect_true(any(grepl("^# WRI layers: 81 layers", out)))
  expect_true(any(grepl("experimental layer hidden", out)))
  expect_true(any(grepl("^Air quality \\(11", out)))
  expect_true(any(grepl("^Sense of place: iconic places", out)))
  expect_true(any(grepl("WRI_score", out)))

  out_n <- capture.output(print(x, n = 3))
  expect_true(any(grepl("and 78 more", out_n)))

  empty <- wri_layers(domain = "natural_habitats", level = "indicator")
  expect_true(any(grepl("No layers match", capture.output(print(empty)))))

  # Selecting columns away falls back to the data.frame print method.
  expect_no_error(capture.output(print(x[, c("id", "level")])))
})

test_that("print.wri_layers is ASCII-only when the console is not UTF-8", {
  local_mocked_bindings(.wri_utf8 = function() FALSE)
  out <- capture.output(print(wri_layers(domain = "sense_of_place")))
  expect_true(all(!grepl("[^ -~]", out)))
})

# wri_search -------------------------------------------------------------------

test_that("wri_search ranks exact id first, then labels, then descriptions", {
  s <- wri_search("water_status")
  expect_s3_class(s, "wri_layers")
  expect_equal(s$id[1], "water_status")

  a <- wri_search("asthma")
  expect_equal(a$id[1], "air_quality_resistance_asthma")
  # The resistance aggregate mentions asthma only in its description.
  expect_true("air_quality_resistance" %in% a$id)
  expect_gt(match("air_quality_resistance", a$id), 1)

  egress <- wri_search("egress")
  expect_true(all(c("communities_resistance_egress", "infrastructure_resistance_egress",
                    "sense_of_place_iconic_places_resistance_egress") %in% egress$id))
})

test_that("wri_search treats several words as AND and supports regex", {
  s <- wri_search("water resistance")
  expect_gt(nrow(s), 0)
  hay <- tolower(paste(s$id, s$label, s$description))
  expect_true(all(grepl("water", hay) & grepl("resistance", hay)))
  expect_equal(s$id[1], "water_resistance")

  r <- wri_search("asthma|copd")
  expect_true(all(c("air_quality_resistance_asthma", "air_quality_resistance_copd") %in% r$id))

  none <- wri_search("xylophone")
  expect_equal(nrow(none), 0)
  expect_s3_class(none, "wri_layers")

  src <- wri_search("OpenStreetMap", fields = "source")
  expect_true("infrastructure_resistance_egress" %in% src$id)

  expect_false("infrastructure_resistance_wildland_urban_interface_test" %in%
                 wri_search("wildland")$id)
  expect_true("infrastructure_resistance_wildland_urban_interface_test" %in%
                wri_search("wildland", include_experimental = TRUE)$id)
})

test_that("wri_search validates its arguments", {
  expect_error(wri_search(""), "non-empty string")
  expect_error(wri_search(c("a", "b")), "single")
  expect_error(wri_search("("), "regular expression")
  expect_error(wri_search("water", fields = "colour"), "Unknown search field")
})

# wri_domains ------------------------------------------------------------------

test_that("wri_domains lists the 8 domains with colours and counts", {
  d <- wri_domains()
  expect_equal(nrow(d), 8)
  expect_named(d, c("domain", "label", "description", "color", "n_layers",
                    "n_indicators", "subdomains"))
  expect_equal(d$domain, .wri_domain_ids)
  expect_true(all(grepl("^#[0-9a-fA-F]{6}$", d$color)))
  expect_equal(sum(d$n_layers), 80)  # 82 minus WRI_score and the test layer
  expect_equal(d$n_indicators[d$domain == "natural_habitats"], 0L)
  expect_equal(d$subdomains[d$domain == "sense_of_place"], "iconic_places, iconic_species")
  expect_true(is.na(d$subdomains[d$domain == "water"]))
})

# Text helpers -----------------------------------------------------------------

test_that(".wri_text makes dictionary text ASCII when needed", {
  x <- .wri_layer_label("water_resistance")
  expect_equal(.wri_text(x, utf8 = FALSE), "Water - resistance")
  expect_identical(.wri_text(x, utf8 = TRUE), x)
  expect_true(all(!grepl("[^ -~]", .wri_text(.wri_dictionary()$description, utf8 = FALSE))))
})

test_that(".wri_parse_http_date is locale independent", {
  d <- .wri_parse_http_date(c("Fri, 30 Jan 2026 12:24:31 GMT", NA, "garbage"))
  expect_s3_class(d, "POSIXct")
  expect_equal(format(d[1], "%Y-%m-%d %H:%M:%S", tz = "UTC"), "2026-01-30 12:24:31")
  expect_true(all(is.na(d[2:3])))
  h <- c("HTTP/1.1 302 Found", "Content-Length: 0", "HTTP/1.1 200 OK",
         "Content-Length: 1000000", "last-modified: x")
  expect_equal(.wri_header_value(h, "content-length"), "1000000")
  expect_true(is.na(.wri_header_value(h, "etag")))
})

# Availability (network) -------------------------------------------------------

test_that("wri_check_availability validates input offline", {
  expect_error(wri_check_availability("WRI_score", timeout = -1), "positive")
  expect_error(wri_check_availability("not_a_layer"), "Unknown WRI layer id")
})

test_that("wri_check_availability reaches KNB", {
  skip_if_not_remote()
  res <- wri_check_availability(c("water_status", "WRI_score"), quiet = TRUE)
  expect_named(res, c("id", "url", "available", "status_code", "size_mb_remote",
                      "last_modified"))
  expect_true(all(res$available))
  expect_true(all(res$status_code == 200L))
  expect_true(all(res$size_mb_remote > 10))
  expect_s3_class(res$last_modified, "POSIXct")
})

# Review fixes -----------------------------------------------------------------

test_that("print.wri_layers accepts n = Inf (as its footer suggests) and odd n", {
  x <- wri_layers(domain = "water")
  full <- capture.output(print(x))
  expect_no_warning(inf <- capture.output(print(x, n = Inf)))
  expect_identical(inf, full)
  expect_identical(capture.output(print(x, n = NA)), full)
  out0 <- capture.output(print(x, n = 0))
  expect_true(any(grepl("and 8 more", out0)))
})

test_that("wri_search reports hidden experimental matches", {
  s <- wri_search("wildland")
  expect_equal(attr(s, "n_hidden"), 1L)
  expect_true(any(grepl("experimental layer hidden", capture.output(print(s)))))
  expect_equal(attr(wri_search("asthma"), "n_hidden"), 0L)
})

test_that("wri_layers(search =) errors name the `search` argument", {
  expect_error(wri_layers(search = ""), "`search` must be")
})

test_that("dimension matching accepts plurals", {
  expect_equal(.wri_match_dimension(c("statuses", "resiliences")),
               c("status", "resilience"))
})

test_that("the dev-mode package path is only used inside the firex source tree", {
  skip_if_not_installed("pkgload")
  skip_if_not_installed("withr")
  other <- file.path(tempfile("otherpkg"), "otherpkg")
  dir.create(other, recursive = TRUE)
  writeLines(c("Package: otherpkg", "Version: 0.0.1"), file.path(other, "DESCRIPTION"))
  withr::local_dir(other)
  expect_error(wri_get_pkg_path(), "Could not determine package path")
})
