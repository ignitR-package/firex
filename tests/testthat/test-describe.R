# Describe & hierarchy (module A) ----------------------------------------------

# Hierarchy ---------------------------------------------------------------------

test_that("wri_children follows the WRI formulas", {
  expect_equal(wri_children("water_domain_score"), c("water_status", "water_resilience"))
  expect_equal(wri_children("water_resilience"), "water_resistance")
  expect_setequal(wri_children("water_resistance"),
                  c("water_resistance_drought_plans", "water_resistance_water_treatment"))
  expect_equal(wri_children("water_resistance_drought_plans"), character())

  all_water <- wri_children("water_domain_score", recursive = TRUE)
  expect_setequal(all_water, setdiff(wri_layers(domain = "water")$id, "water_domain_score"))

  top <- wri_children("WRI_score")
  expect_length(top, 9)
  expect_true(all(grepl("domain_score$", top)))
  expect_true(all(c("sense_of_place_iconic_places_domain_score",
                    "sense_of_place_iconic_species_domain_score") %in% top))
})

test_that("recovery indicators hang off resilience when no recovery layer exists", {
  expect_equal(wri_parent("communities_recovery_owners"), "communities_resilience")
  expect_equal(wri_parent("sense_of_place_iconic_species_area_recovery"),
               "sense_of_place_iconic_species_resilience")
  expect_true("species_recovery_traits" %in% wri_children("species_resilience"))
})

test_that("wri_parent is vectorised and NA for the index", {
  p <- wri_parent(c("WRI_score", "species_status", "water_domain_score"))
  expect_equal(p, c(NA, "species_domain_score", "WRI_score"))
  # A status indicator without a status aggregate belongs to the domain score.
  expect_equal(wri_parent("sense_of_place_iconic_places_status_presence"),
               "sense_of_place_iconic_places_domain_score")
  expect_error(wri_parent("nope_layer"), "Unknown WRI layer id")
})

test_that("every non-index layer has exactly one parent in the edge table", {
  cat_all <- .wri_catalog()
  edges <- .wri_edges(cat_all)
  ids <- cat_all$id[!cat_all$experimental & cat_all$level != "index"]
  expect_setequal(edges$child, ids)
  expect_false(anyDuplicated(edges$child) > 0)
  expect_true(all(edges$parent %in% cat_all$id))
  expect_true("infrastructure_resistance_wildland_urban_interface_test" %in%
                .wri_edges(cat_all, include_experimental = TRUE)$child)
})

# wri_describe -------------------------------------------------------------------

test_that("wri_describe prints a card and returns the row invisibly", {
  out <- capture.output(res <- withVisible(wri_describe("water_resistance")))
  expect_false(res$visible)
  expect_s3_class(res$value, "data.frame")
  expect_equal(nrow(res$value), 1)
  expect_equal(res$value$id, "water_resistance")
  txt <- paste(out, collapse = "\n")
  expect_match(txt, "Water")
  expect_match(txt, "What it measures")
  expect_match(txt, "How it is calculated")
  expect_match(txt, "Mean of its 2 indicators")
  expect_match(txt, "Source")
  expect_match(txt, "WRI score")
  expect_match(txt, "https://knb.ecoinformatics.org")
})

test_that("wri_describe covers every layer without error", {
  ids <- .wri_catalog()$id
  out <- capture.output(res <- wri_describe(ids))
  expect_equal(res$id, ids)
  expect_true(any(grepl("Experimental", out)))
  expect_true(any(grepl("Sense of place", out)))
})

test_that("wri_describe explains formulas for aggregates", {
  aq <- paste(capture.output(wri_describe("air_quality_resilience")), collapse = " ")
  expect_match(aq, "no recovery dimension")
  ws <- paste(capture.output(wri_describe("WRI_score")), collapse = " ")
  expect_match(ws, "mean of the 8 domain scores")
  inf <- paste(capture.output(wri_describe("infrastructure_domain_score")), collapse = " ")
  expect_match(inf, "settled areas")
})

test_that("wri_describe gives 'Did you mean' for unknown ids", {
  expect_error(wri_describe("water_resistence"), "Did you mean \"water_resistance\"")
  expect_error(wri_describe(character()), "character vector")
})

test_that("wri_describe is ASCII-only on non-UTF-8 consoles", {
  local_mocked_bindings(.wri_utf8 = function() FALSE)
  out <- capture.output(wri_describe("sense_of_place_iconic_species_traits_recovery"))
  expect_true(all(!grepl("[^ -~]", out)))
  expect_true(any(grepl("Sense of place > Iconic species", out, fixed = TRUE)))
})

# wri_tree -----------------------------------------------------------------------

test_that("wri_tree prints the hierarchy and returns edges invisibly", {
  out <- capture.output(res <- withVisible(wri_tree()))
  expect_false(res$visible)
  edges <- res$value
  expect_named(edges, c("parent", "child", "level"))
  expect_equal(nrow(edges), 80)
  expect_match(out[1], "WRI score")
  expect_true(any(grepl("Sense of place", out)))
  expect_true(any(grepl("water_status_surface_water_timing", out)))
})

test_that("wri_tree can show one domain", {
  out <- capture.output(edges <- wri_tree("water"))
  expect_true(all(edges$parent != "WRI_score"))
  expect_setequal(c(edges$parent, edges$child), wri_layers(domain = "water")$id)
  expect_false(any(grepl("air_quality", out)))

  out_sop <- capture.output(e2 <- wri_tree("Sense of place"))
  expect_true(any(grepl("Iconic places", out_sop)))
  expect_true(any(grepl("Iconic species", out_sop)))
  expect_error(wri_tree("volcanoes"), "Unknown WRI domain")
})

test_that("wri_tree uses ASCII fallbacks on non-UTF-8 consoles", {
  local_mocked_bindings(.wri_utf8 = function() FALSE)
  out <- capture.output(wri_tree("species"))
  expect_true(all(!grepl("[^ -~]", out)))
  expect_true(any(grepl("^`-- |^\\|-- ", out)))
})

test_that("wri_tree uses box-drawing characters on UTF-8 consoles", {
  local_mocked_bindings(.wri_utf8 = function() TRUE)
  out <- capture.output(wri_tree("species"))
  expect_true(any(grepl("\u251c\u2500\u2500 |\u2514\u2500\u2500 ", out)))
})

test_that("iconic places domain score is described as 100 x resilience", {
  txt <- paste(capture.output(
    wri_describe("sense_of_place_iconic_places_domain_score")), collapse = " ")
  expect_match(txt, "100\\s+.\\s+resilience")
  expect_false(grepl("mean\\(status, resilience\\)", txt))
  pres <- paste(capture.output(
    wri_describe("sense_of_place_iconic_places_status_presence")), collapse = " ")
  expect_match(pres, "not\\s+averaged")
})
