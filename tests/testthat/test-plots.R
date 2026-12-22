# Charts (module E). Offline, synthetic inputs shaped like wri_profile(),
# wri_compare() and wri_correlation() output (SPEC section 3.D).

skip_if_not_installed("ggplot2")

# A profile in the wri_profile() column layout: 8 domains x 4 dimensions,
# sense of place as two sub-domains, plus the WRI_score row.
fake_profile <- function(place = "Example County", shift = 0,
                         dims = c("domain_score", "status", "resistance",
                                  "resilience")) {
  doms <- c("air_quality", "communities", "infrastructure", "livelihoods",
            "natural_habitats", "iconic_places", "iconic_species",
            "species", "water")
  prefix <- ifelse(grepl("^iconic", doms), paste0("sense_of_place_", doms),
                   doms)
  rows <- expand.grid(i = seq_along(doms), dimension = dims,
                      stringsAsFactors = FALSE)
  rows$domain <- ifelse(grepl("^iconic", doms[rows$i]), "sense_of_place",
                        doms[rows$i])
  rows$domain_label <- ifelse(
    doms[rows$i] == "iconic_places", "Sense of place: iconic places",
    ifelse(doms[rows$i] == "iconic_species", "Sense of place: iconic species",
           unname(.wri_domain_labels[rows$domain])))
  rows$id <- paste0(prefix[rows$i], "_", rows$dimension)
  is_score <- rows$dimension == "domain_score"
  base <- 50 + (rows$i * 37) %% 40 + shift
  rows$mean <- ifelse(is_score, base, base / 100 - 0.05)
  rows$west_median <- ifelse(is_score, 70, 0.6)
  rows$i <- NULL
  wri <- data.frame(domain = "wri", domain_label = "WRI score",
                    dimension = "domain_score", id = "WRI_score",
                    mean = 71 + shift, west_median = 73)
  out <- rbind(wri, rows[, names(wri)])
  out$place <- place
  out$median <- out$mean
  out$q25 <- out$mean * 0.95
  out$q75 <- out$mean * 1.05
  out$diff_vs_west <- out$mean - out$west_median
  out$n_cells <- 1000L
  class(out) <- c("wri_profile", "data.frame")
  out
}

builds <- function(p) {
  expect_s3_class(p, "ggplot")
  b <- ggplot2::ggplot_build(p)
  expect_true(length(b$data) >= 1L)
  invisible(b)
}

test_that("wri_plot_profile draws a sorted lollipop with WRI reference", {
  prof <- fake_profile(dims = "domain_score")
  p <- wri_plot_profile(prof)
  b <- builds(p)
  expect_match(p$labels$title, "^Example County: highest in .*, lowest in ")
  expect_match(p$labels$subtitle, "WRI score 71")
  geoms <- vapply(p$layers, function(l) class(l$geom)[1], character(1))
  expect_true(all(c("GeomSegment", "GeomPoint", "GeomVline", "GeomText") %in%
                    geoms))
  # rows sorted by score: top row (last level) is the highest score
  lev <- levels(p$data$row_label)
  dom <- prof[prof$domain != "wri", ]
  best <- dom$domain_label[which.max(dom$mean)]
  expect_identical(lev[length(lev)], best)
  # sub-domains keep distinct rows
  expect_true(all(c("Sense of place: iconic places",
                    "Sense of place: iconic species") %in% lev))
})

test_that("wri_plot_profile facets dimensions on one 0-100 axis", {
  p <- wri_plot_profile(fake_profile())
  b <- builds(p)
  expect_s3_class(p$facet, "FacetWrap")
  expect_true(all(p$data$mean >= 0 & p$data$mean <= 100))
  expect_match(p$labels$x, "100")
  p2 <- wri_plot_profile(fake_profile(), show_west = FALSE, full_scale = TRUE,
                         title = NA, subtitle = "Custom")
  b2 <- builds(p2)
  expect_null(p2$labels$title)
  expect_identical(p2$labels$subtitle, "Custom")
  expect_equal(p2$coordinates$limits$x, c(0, 100))
  # no west, zoomed: dots only (no stems)
  p3 <- wri_plot_profile(fake_profile(dims = "domain_score"),
                         show_west = FALSE)
  builds(p3)
})

test_that("wri_plot_profile hands several places to wri_plot_compare", {
  two <- rbind(fake_profile("A"), fake_profile("B", shift = 5))
  expect_message(p <- wri_plot_profile(two), "wri_plot_compare")
  builds(p)
})

test_that("wri_plot_profile validates input", {
  expect_error(wri_plot_profile("x"), "wri_profile")
  expect_error(wri_plot_profile(data.frame(domain = "water")), "missing")
  expect_error(wri_plot_profile(fake_profile()[0, ]), "no rows")
  bad <- fake_profile()
  bad$mean <- as.character(bad$mean)
  expect_error(wri_plot_profile(bad), "numeric")
  expect_error(wri_plot_profile(fake_profile(), show_west = "no"),
               "TRUE or FALSE")
  only_wri <- fake_profile()[1, ]
  expect_error(wri_plot_profile(only_wri), "no domain rows")
  # minimal data frame works (no place / id / west columns)
  mini <- data.frame(domain = c("water", "species"),
                     dimension = "domain_score", mean = c(60, 80))
  builds(wri_plot_profile(mini))
})

test_that("wri_plot_scorecard draws a labelled tile grid", {
  p <- wri_plot_scorecard(fake_profile())
  b <- builds(p)
  expect_match(p$labels$title, "scorecard")
  d <- p$data
  # text ink contrasts with the fill: dark tiles get white text
  hi <- d[!is.na(d$mean) & d$mean > 90, ]
  if (nrow(hi)) expect_true(all(hi$text_col == "#ffffff"))
  lo <- d[!is.na(d$mean) & d$mean < 35, ]
  if (nrow(lo)) expect_true(all(lo$text_col == .wri_ink$text))
  # WRI score row is on top
  expect_identical(levels(d$row_label)[nlevels(d$row_label)], "WRI score")
  two <- rbind(fake_profile("A"), fake_profile("B", shift = 3))
  p2 <- wri_plot_scorecard(two, show_west = FALSE)
  builds(p2)
  expect_s3_class(p2$facet, "FacetWrap")
})

test_that("wri_plot_compare handles few and many places", {
  two <- rbind(fake_profile("Alpha County"),
               fake_profile("Beta County", shift = 6))
  class(two) <- c("wri_comparison", "data.frame")
  p <- wri_plot_compare(two)
  b <- builds(p)
  expect_match(p$labels$title, "Alpha County vs Beta County")
  dot_layer <- which(vapply(p$layers, function(l) "fill" %in% names(l$mapping),
                            logical(1)))[1]
  fills <- unique(b$data[[dot_layer]]$fill)
  expect_true(all(fills %in% .wri_colors$series))
  builds(wri_plot_compare(two, dimension = "resilience"))
  expect_error(wri_plot_compare(two, dimension = "recovery"), "Available")
  expect_error(wri_plot_compare(two, dimension = c("a", "b")), "one dimension")

  many <- do.call(rbind, lapply(1:5, function(i) {
    fake_profile(paste("Place", i), shift = i)
  }))
  pm <- wri_plot_compare(many)
  builds(pm)
  expect_s3_class(pm$facet, "FacetWrap")
})

test_that("wri_plot_distribution draws histograms for rasters and vectors", {
  skip_if_not_installed("terra")
  local_mocked_bindings(.wri_viz_west_median = function(ids) {
    ifelse(ids == "WRI_score", 50, 0.5)
  })
  r <- fake_wri_raster("WRI_score")
  p <- wri_plot_distribution(r)
  b <- builds(p)
  expect_match(p$labels$title, "half of the area is below")
  expect_match(p$labels$subtitle, "West-wide median")
  shares <- p$data$share
  expect_equal(sum(shares), 100, tolerance = 1e-6)

  multi <- fake_wri_raster(c("WRI_score", "water_status"))
  pm <- wri_plot_distribution(multi, bins = 10)
  builds(pm)
  expect_s3_class(pm$facet, "FacetWrap")

  pv <- wri_plot_distribution(stats::rnorm(500), show_west = FALSE)
  builds(pv)

  areas <- rbind(
    terra::as.polygons(terra::ext(-2200000, -2197750, 1950000, 1953600),
                       crs = "EPSG:5070"),
    terra::as.polygons(terra::ext(-2197750, -2195500, 1950000, 1953600),
                       crs = "EPSG:5070")
  )
  areas$name <- c("West half", "East half")
  pb <- wri_plot_distribution(r, by = areas)
  builds(pb)
  expect_setequal(levels(pb$data$panel), c("West half", "East half"))
  pg <- wri_plot_distribution(multi, by = areas)
  builds(pg)
  expect_s3_class(pg$facet, "FacetGrid")

  expect_error(wri_plot_distribution("x"), "SpatRaster")
  expect_error(wri_plot_distribution(c(NA_real_, NaN)), "no finite values")
  expect_error(wri_plot_distribution(r, bins = 1), "bins")
  expect_error(wri_plot_distribution(1:10, by = areas), "SpatRaster")
})

test_that("wri_plot_correlation draws a lower triangle", {
  m <- matrix(c(1, 0.8, -0.3, 0.8, 1, 0.1, -0.3, 0.1, 1), 3,
              dimnames = list(c("WRI_score", "water_status", "species_status"),
                              c("WRI_score", "water_status", "species_status")))
  class(m) <- c("wri_correlation", class(m))
  attr(m, "method") <- "spearman"
  attr(m, "n") <- 12345
  p <- wri_plot_correlation(m)
  b <- builds(p)
  expect_identical(nrow(p$data), 3L) # 3 x 3 -> 3 lower-triangle cells
  expect_match(p$labels$subtitle, "12,345")
  expect_identical(p$data$label[p$data$value == 0.8], ".80")
  expect_true(all(p$data$text_col %in% c("#ffffff", .wri_ink$text)))

  skip_if_not_installed("terra")
  r <- fake_wri_raster(c("WRI_score", "water_status", "species_status"))
  local_mocked_bindings(.wri_viz_correlation = function(x, method, sample) {
    out <- stats::cor(terra::values(x), use = "pairwise.complete.obs",
                      method = method)
    attr(out, "n") <- 100
    out
  })
  builds(wri_plot_correlation(r, method = "pearson"))
  expect_error(wri_plot_correlation(r[[1]]), "at least two")
  expect_error(wri_plot_correlation(matrix(1:6, 2)), "square")
  expect_error(wri_plot_correlation(matrix(c(1, 3, 3, 1), 2)), "-1..1")
  expect_error(wri_plot_correlation(m, method = "magic"))
})

test_that("wri_plot_structure draws the index hierarchy", {
  # A layer table shaped like wri_layers(), derived from the bundled ids.
  ids <- c(
    "WRI_score", "water_domain_score", "water_status", "water_resistance",
    "water_resilience", "water_resistance_drought_plans",
    "water_status_surface_water_quantity", "natural_habitats_domain_score",
    "natural_habitats_status", "natural_habitats_resistance",
    "species_recovery_range_area", "species_resistance_traits",
    "species_status", "sense_of_place_iconic_places_resistance_wui",
    "sense_of_place_iconic_species_traits_recovery",
    "infrastructure_resistance_wildland_urban_interface_test"
  )
  tab <- data.frame(
    id = ids,
    level = c("index", "domain", "dimension", "dimension", "dimension",
              "indicator", "indicator", "domain", "dimension", "dimension",
              "indicator", "indicator", "dimension", "indicator",
              "indicator", "indicator"),
    domain = c(NA, "water", "water", "water", "water", "water", "water",
               "natural_habitats", "natural_habitats", "natural_habitats",
               "species", "species", "species", "sense_of_place",
               "sense_of_place", "infrastructure"),
    subdomain = c(rep(NA, 13), "iconic_places", "iconic_species", NA),
    dimension = c(NA, "domain_score", "status", "resistance", "resilience",
                  "resistance", "status", "domain_score", "status",
                  "resistance", "recovery", "resistance", "status",
                  "resistance", "recovery", "resistance"),
    experimental = c(rep(FALSE, 15), TRUE),
    stringsAsFactors = FALSE
  )
  p <- wri_plot_structure(tab)
  b <- builds(p)
  expect_s3_class(p$coordinates, "CoordPolar")
  expect_match(p$labels$subtitle, "^4 domains")
  # the experimental layer is left out
  s <- .wri_structure_data(tab)
  expect_false("infrastructure" %in% s$dom$domain)
  expect_identical(nrow(s$ind), 6L)
  expect_true(all(s$blocks$end > s$blocks$start))
  builds(wri_plot_structure(tab, labels = "none", title = NA))
  builds(wri_plot_structure(tab, labels = "domains"))
  expect_error(wri_plot_structure(data.frame(id = "x")), "layer table")
  expect_error(wri_plot_structure(tab, labels = "some"))
  expect_identical(
    .wri_indicator_name("water_resistance_drought_plans", "water", "",
                        "resistance"),
    "drought plans"
  )
})

test_that("classed wri_profile objects (values x scale) are not scaled twice", {
  # wri_profile() stores 0-1 dimensions x 100 with a `scale` column; calling
  # wri_plot_*() on it directly must give the same values as plot() does.
  prof <- fake_profile()
  prof$scale <- ifelse(prof$dimension == "domain_score" |
                         prof$domain == "wri", 1, 100)
  for (col in c("mean", "median", "q25", "q75", "west_median")) {
    prof[[col]] <- prof[[col]] * prof$scale
  }
  p <- wri_plot_profile(prof)
  expect_true(all(p$data$mean >= 0 & p$data$mean <= 100))
  native <- prof
  class(native) <- "data.frame"
  for (col in c("mean", "median", "q25", "q75", "west_median")) {
    native[[col]] <- native[[col]] / native$scale
  }
  p_native <- wri_plot_profile(native)
  expect_equal(sort(p$data$mean), sort(p_native$data$mean))
  sc <- wri_plot_scorecard(prof)
  expect_true(all(sc$data$mean <= 100, na.rm = TRUE))
  two <- rbind(prof, transform(prof, place = "Other County"))
  class(two) <- c("wri_comparison", "data.frame")
  cp <- wri_plot_compare(two, dimension = "status")
  expect_true(all(cp$data$mean <= 100))
})

test_that("distribution of a big raster is sampled, not averaged", {
  skip_if_not_installed("terra")
  big <- fake_wri_raster("WRI_score", nrow = 600, ncol = 600)
  set.seed(1)
  terra::values(big) <- stats::rnorm(terra::ncell(big), 70, 8)
  v <- .wri_distribution_values(big, max_cells = 2e4)
  expect_lt(nrow(v), terra::ncell(big))
  # block means would shrink the spread to ~8 / fact
  expect_gt(stats::sd(v$value), 7)
})

test_that("all-NA profiles and scorecards fail or draw cleanly", {
  expect_error(
    wri_plot_profile(data.frame(domain = c("wri", "water"),
                                dimension = "domain_score",
                                mean = c(NA, NA))),
    "no domain rows"
  )
  expect_no_warning(wri_plot_scorecard(
    data.frame(domain = "water", dimension = "domain_score", mean = NA)
  ))
})

test_that("profile value labels near the top of the axis go left (never clipped)", {
  # pure placement rule: top of the axis -> left; middle / bottom -> right
  lab <- .wri_lollipop_labels(mean = c(100, 50, 2), from = NA,
                              label = c("100", "50", "2"),
                              lims = c(0, 100), nf = 4)
  expect_identical(lab$hjust, c(1, 0, 0))
  # a stem to the right pushes a low value's label left only if it fits
  lab2 <- .wri_lollipop_labels(mean = c(60, 1), from = c(70, 10),
                               label = c("60", "1"), lims = c(0, 100), nf = 4)
  expect_identical(lab2$hjust, c(1, 0))

  # status values of 1.0 (= 100) in a 4-panel profile
  prof <- fake_profile()
  prof$mean[prof$dimension == "status"][1:2] <- 1
  p <- wri_plot_profile(prof)
  b <- builds(p)
  d <- p$data
  at_top <- d$mean >= 99.5
  expect_true(any(at_top))
  expect_true(all(d$hjust[at_top] == 1))
  # every label's estimated extent stays inside the expanded panel
  lims <- b$layout$panel_params[[1]]$x.range
  lo <- ifelse(d$hjust == 1, d$lab_x - d$lab_w, d$lab_x)
  hi <- ifelse(d$hjust == 0, d$lab_x + d$lab_w, d$lab_x)
  expect_true(all(lo >= lims[1] - 1e-9 & hi <= lims[2] + 1e-9))

  # the WRI reference label sits on the roomier side of its line
  prof$mean[prof$domain == "wri"] <- 95
  p2 <- wri_plot_profile(prof)
  wl <- Filter(function(l) inherits(l$geom, "GeomText") &&
                 "xi" %in% names(l$data), p2$layers)[[1]]$data
  expect_match(wl$label, "^WRI score 95")
  expect_identical(wl$hjust, 1)
  expect_lt(wl$x, wl$xi)
})

test_that("wri_plot_compare dodges places so equal values stay visible", {
  two <- rbind(fake_profile("Alpha County", dims = "domain_score"),
               fake_profile("Beta County", dims = "domain_score"))
  class(two) <- c("wri_comparison", "data.frame")
  # identical values in every row
  p <- wri_plot_compare(two)
  b <- builds(p)
  pts <- which(vapply(p$layers, function(l) inherits(l$geom, "GeomPoint") &&
                        "fill" %in% names(l$mapping), logical(1)))
  expect_length(pts, 2L)
  y1 <- b$data[[pts[1]]]$y
  y2 <- b$data[[pts[2]]]$y
  x1 <- b$data[[pts[1]]]$x
  x2 <- b$data[[pts[2]]]$x
  expect_equal(x1, x2)
  expect_true(all(abs(y1 - y2) >= 0.2))
  # first place is drawn on top, as in the legend
  expect_true(all(y1 > y2))
  expect_equal(.wri_dodge_offsets(3), c(0.25, 0, -0.25))
  expect_equal(.wri_dodge_offsets(1), 0)
})

test_that("distribution labels go on the side of their line with room", {
  skip_if_not_installed("terra")
  sides <- .wri_line_label_sides(fm = c(0.05, 0.9, 0.6), fw = c(NA, 0.1, 0.5),
                                 wm = 0.25, ww = 0.2)
  expect_identical(sides$median_right, c(TRUE, FALSE, TRUE))
  expect_identical(sides$west_right, c(NA, TRUE, FALSE))

  # West median near the left edge of the panel: its label goes right,
  # median and West labels sit at different heights
  local_mocked_bindings(.wri_viz_west_median = function(ids) 1)
  r <- fake_wri_raster("WRI_score")
  p <- wri_plot_distribution(r)
  builds(p)
  txt <- Filter(function(l) inherits(l$geom, "GeomText"), p$layers)
  labs <- do.call(rbind, lapply(txt, function(l) l$data[, c("x", "y", "label",
                                                            "hjust")]))
  w <- labs[grepl("^West", labs$label), ]
  m <- labs[grepl("^Median", labs$label), ]
  expect_lt(w$hjust, 0.5)
  expect_false(isTRUE(all.equal(w$y, m$y)))
})
