# Regression tests for review findings on the interactive map (R/leaflet.R).
# Offline: synthetic rasters only.

skip_if_not_installed("terra")
skip_if_not_installed("leaflet")

legend_args <- function(m) {
  calls <- m$x$calls
  meth <- vapply(calls, `[[`, character(1), "method")
  calls[[which(meth == "addLegend")[1]]]$args[[1]]
}

# Parse a numeric leaflet legend: the gradient stops ("#col p%"), the label
# values and the position (0 = top, 1 = bottom) where each label is drawn.
parse_numeric_legend <- function(leg) {
  stops <- strsplit(leg$colors, ", ", fixed = TRUE)[[1]]
  st_col <- sub(" .*$", "", stops)
  st_p <- suppressWarnings(as.numeric(sub("%$", "", sub("^\\S+ ", "", stops))))
  labs <- as.numeric(gsub(",", "", trimws(leg$labels)))
  n <- length(labs)
  pos <- if (n == 1L) leg$extra$p_1 else
    seq(leg$extra$p_1, leg$extra$p_n, length.out = n)
  list(labels = labs, pos = pos,
       stop_col = st_col[-c(1, length(st_col))],
       stop_p = st_p[-c(1, length(st_p))] / 100)
}

ramp <- function(ids, lo, hi) {
  r <- terra::rast(nrows = 60, ncols = 60, xmin = -2200000,
                   xmax = -2200000 + 60 * 90, ymin = 1950000,
                   ymax = 1950000 + 60 * 90, crs = "EPSG:5070")
  terra::values(r) <- seq(lo, hi, length.out = terra::ncell(r))
  names(r) <- ids
  r
}

hex_dist <- function(a, b) {
  max(abs(grDevices::col2rgb(a) - grDevices::col2rgb(b)))
}

test_that("#21 each continuous legend label sits where its colour is drawn", {
  cases <- list(
    list(r = ramp("WRI_score", 0, 100), limits = c(10, 75)),
    list(r = ramp("WRI_score", 0, 100), limits = c(3, 97)),
    list(r = ramp("WRI_score", 0, 100), limits = "fixed"),
    list(r = ramp("WRI_score", 0, 100), limits = NULL),
    list(r = ramp("WRI_score", 65.13, 79.77), limits = NULL),
    list(r = ramp("my_layer", 3.7, 47.2), limits = "fixed"),
    list(r = ramp("my_layer", 3.7, 47.2), limits = NULL),
    list(r = ramp("water_status", 0.12, 0.83), limits = c(0.1, 0.7)),
    list(r = ramp("diff_layer", -20, 30), limits = NULL),
    list(r = ramp("my_layer", 1234, 98765), limits = "fixed")
  )
  for (cs in cases) {
    lim_lab <- paste(names(cs$r), paste(cs$limits, collapse = "-"))
    m <- wri_map_interactive(cs$r, limits = cs$limits)
    leg <- legend_args(m)
    lg <- parse_numeric_legend(leg)
    # The map's own colour scale for the same layer and limits
    sc <- .wri_leaflet_scale(cs$r, names(cs$r), wri_palette("wri"),
                             limits = cs$limits)
    lims <- sc$legend$values
    tol <- 0.5 * 10^-sc$legend$digits + 1e-9 * diff(lims)
    expect_gte(length(lg$labels), 2L)
    # high at top: labels decrease down the legend
    expect_false(is.unsorted(rev(lg$labels)), label = lim_lab)
    # value shown at position p of the reversed gradient is hi - p * span
    shown <- lims[2] - lg$pos * diff(lims)
    expect_true(all(abs(lg$labels - shown) <= tol), label = lim_lab)
    # and the gradient stop at the label's position has the label's map colour
    for (i in seq_along(lg$labels)) {
      j <- which.min(abs(lg$stop_p - lg$pos[i]))
      expect_equal(lg$stop_p[j], lg$pos[i], tolerance = 1e-9)
      expect_lte(hex_dist(lg$stop_col[j], sc$pal(lg$labels[i])), 3,
                 label = paste(lim_lab, lg$labels[i]))
    }
  }
})

test_that("#21 the reported asymmetric case labels 75 at the top", {
  m <- wri_map_interactive(ramp("WRI_score", 0, 100), limits = c(10, 75))
  lg <- parse_numeric_legend(legend_args(m))
  expect_equal(lg$labels[1], 75 - lg$pos[1] * 65)
  expect_false(any(abs(lg$labels - (75 - lg$pos * 65)) > 1e-6))
})

test_that("#22 categorical legend colours follow codes, not table order", {
  r <- terra::rast(nrows = 30, ncols = 10, xmin = -2200000,
                   xmax = -2200000 + 900, ymin = 1950000,
                   ymax = 1950000 + 2700, crs = "EPSG:5070")
  terra::values(r) <- rep(c(10, 20, 30), each = 100)
  levels(r) <- data.frame(value = c(30, 10, 20),
                          class = c("High", "Low", "Mid"))
  names(r) <- "my_classes"
  m <- wri_map_interactive(r)
  leg <- legend_args(m)
  key <- stats::setNames(as.character(leg$colors), as.character(leg$labels))
  sty <- .wri_leaflet_classes(r, terra::levels(r)[[1]])
  drawn <- sty$pal(c(10, 20, 30))
  expect_identical(unname(key[c("Low", "Mid", "High")]), drawn)
  # legend still runs high code at top
  expect_identical(as.character(leg$labels), c("High", "Mid", "Low"))
})

test_that("#23 palette = \"WRI\" (any case) keeps the diverging default", {
  r <- ramp("diff_layer", -20, 30)
  leg_cols <- function(p) legend_args(wri_map_interactive(r, palette = p))$colors
  expect_identical(leg_cols("WRI"), leg_cols("wri"))
  expect_identical(leg_cols("Wri"), leg_cols("wri"))
  local_mocked_bindings(wri_relative = function(x, ...) x - 60)
  rel <- function(p) {
    legend_args(wri_map_interactive(ramp("WRI_score", 0, 100),
                                    relative = TRUE, palette = p))$colors
  }
  expect_identical(rel("WRI"), rel("wri"))
  # a real custom palette is still honoured
  expect_false(identical(leg_cols(c("#000000", "#FFFFFF")), leg_cols("wri")))
})

test_that("#21 a limit just inside a pretty value still draws the legend", {
  r <- ramp("WRI_score", 0, 100)
  expect_no_error(m <- wri_map_interactive(r, limits = c(0, 99.99999995)))
  lg <- parse_numeric_legend(legend_args(m))
  expect_equal(lg$labels, c(80, 60, 40, 20, 0), tolerance = 1e-6)
  expect_no_error(wri_map_interactive(r, limits = c(0, 1000.0000003)))
})
