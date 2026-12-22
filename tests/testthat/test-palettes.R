# Palettes, scales and theme (module E). Offline.

is_hex <- function(x) all(grepl("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", x))

test_that("wri_palette returns valid hex vectors of the right length", {
  expect_length(wri_palette(), 13)
  expect_true(is_hex(wri_palette()))
  expect_identical(wri_palette()[1], "#cce3fd")
  expect_identical(wri_palette()[13], "#0e3d7e")
  for (nm in c("wri", "diverging", "domains", "viridis", "mako", "inferno",
               "classes", "bivariate")) {
    pal <- wri_palette(nm)
    expect_true(is_hex(pal), info = nm)
    expect_gt(length(pal), 1)
  }
  for (k in c(1, 2, 5, 7, 20)) {
    expect_length(wri_palette("wri", n = k), k)
    expect_length(wri_palette("diverging", n = k), k)
    expect_length(wri_palette("viridis", n = k), k)
    expect_true(is_hex(wri_palette("wri", n = k)))
  }
  expect_length(wri_palette("classes"), 5)
  expect_length(wri_palette("bivariate"), 9)
  expect_length(wri_palette("bivariate", n = 16), 16)
})

test_that("diverging palette has a gray midpoint and equal arms", {
  pal <- wri_palette("diverging")
  expect_length(pal, 9)
  expect_identical(pal[5], "#efefef")
  # odd n keeps the neutral midpoint
  expect_identical(toupper(wri_palette("diverging", n = 9)[5]), "#EFEFEF")
  # arms are mirror images in lightness: compare luminance of matched steps
  lum <- function(h) colSums(grDevices::col2rgb(h) * c(0.2126, 0.7152, 0.0722))
  l <- lum(pal)
  expect_true(all(abs(l[1:4] - rev(l[6:9])) < 25))
})

test_that("domain palette is named, fixed and never recycled", {
  pal <- wri_palette("domains")
  expect_named(pal, .wri_domain_ids)
  expect_identical(pal[["air_quality"]], "#257de0")
  expect_identical(pal[["water"]], "#ec4647")
  expect_identical(unname(wri_palette("domains", n = 3)), unname(pal[1:3]))
  expect_error(wri_palette("domains", n = 9), "never recycled")
})

test_that("wri_palette validates its arguments", {
  expect_error(wri_palette("rainbow"), "Unknown palette")
  expect_error(wri_palette(42), "palette name")
  expect_error(wri_palette("wri", n = 0), "positive whole number")
  expect_error(wri_palette("wri", n = 2.5), "positive whole number")
  expect_error(wri_palette("wri", n = c(2, 3)), "positive whole number")
  expect_error(wri_palette("wri", reverse = NA), "TRUE or FALSE")
  expect_error(wri_palette("bivariate", n = 5), "4, 9 or 16")
  expect_identical(wri_palette("wri", reverse = TRUE), rev(wri_palette()))
  expect_identical(wri_palette("WRI"), wri_palette("wri"))
})

test_that("text ink helper picks legible contrast", {
  expect_identical(.wri_text_on("#0e3d7e"), "#ffffff")
  expect_identical(.wri_text_on("#cce3fd"), .wri_ink$text)
  expect_identical(.wri_text_on(c("#ffffff", NA)), rep(.wri_ink$text, 2))
})

test_that("colour helpers behave at the edges", {
  expect_identical(.wri_mix("#000000", 1), "#FFFFFF")
  expect_identical(.wri_mix("#ff0000", 0), "#FF0000")
  v <- .wri_value_colour(c(-5, 0, 50, 100, 500, NA), wri_palette(), c(0, 100))
  expect_true(is.na(v[6]))
  expect_identical(v[1], v[2]) # clamped
  expect_identical(v[4], v[5])
  expect_identical(.wri_domain_colour(c("water", "Water", "iconic_places",
                                        "wri", "nope")),
                   c("#ec4647", "#ec4647", "#008a17", .wri_ink$text, NA))
})

test_that("scales are ggplot2 Scale objects", {
  skip_if_not_installed("ggplot2")
  expect_s3_class(scale_fill_wri_c(), "Scale")
  expect_s3_class(scale_fill_wri_c("viridis", limits = c(0, 1)), "Scale")
  expect_s3_class(scale_fill_wri_d(), "Scale")
  expect_s3_class(scale_fill_wri_diverging(), "Scale")
  expect_s3_class(scale_colour_wri_domain(), "Scale")
  expect_s3_class(scale_color_wri_domain(), "Scale")
  expect_s3_class(scale_fill_wri_domain(), "Scale")
  expect_error(scale_fill_wri_c(limits = c(1, 0)), "two increasing")
  expect_error(scale_fill_wri_c(limits = "a"), "two increasing")
  expect_error(scale_fill_wri_diverging(midpoint = NA), "finite number")
  expect_error(scale_fill_wri_d("domains"), "scale_fill_wri_domain")
  expect_error(scale_fill_wri_d("nope"), "Unknown palette")
})

test_that("scales map data as intended when a plot is built", {
  skip_if_not_installed("ggplot2")
  df <- data.frame(x = 1:6, y = 1, v = c(-2, -1, 0, 1, 2, 6))
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = v)) +
    ggplot2::geom_tile() + scale_fill_wri_diverging()
  b <- ggplot2::ggplot_build(p)
  fills <- b$data[[1]]$fill
  # zero lands on the neutral gray, limits are symmetric (-6, 6)
  expect_identical(toupper(fills[3]), "#EFEFEF")
  expect_equal(b$plot$scales$get_scales("fill")$get_limits(), c(-6, 6))

  cls <- factor(c("a", "b", "c"), levels = c("a", "b", "c"))
  p2 <- ggplot2::ggplot(data.frame(x = 1:3, cls = cls),
                        ggplot2::aes(x, 1, fill = cls)) +
    ggplot2::geom_tile() + scale_fill_wri_d()
  f2 <- ggplot2::ggplot_build(p2)$data[[1]]$fill
  expect_length(unique(f2), 3)
  expect_true(is_hex(f2))

  p3 <- ggplot2::ggplot(data.frame(x = 1:3,
                                   d = c("water", "Species", "wri")),
                        ggplot2::aes(x, 1, colour = d)) +
    ggplot2::geom_point() + scale_colour_wri_domain()
  c3 <- ggplot2::ggplot_build(p3)$data[[1]]$colour
  expect_identical(c3, c("#ec4647", "#6a4ce2", .wri_ink$text))
})

test_that("theme_wri returns a ggplot2 theme and validates input", {
  skip_if_not_installed("ggplot2")
  expect_s3_class(theme_wri(), "theme")
  th <- theme_wri(map = TRUE)
  expect_s3_class(th, "theme")
  expect_s3_class(th$axis.text, "element_blank")
  expect_identical(th$legend.position, "bottom")
  expect_error(theme_wri(base_size = -1), "positive number")
  expect_error(theme_wri(map = "yes"), "TRUE or FALSE")
})

test_that("label helpers fall back gracefully", {
  expect_identical(.wri_guess_label("WRI_score"), "WRI score")
  expect_identical(.wri_guess_label("water_domain_score", short = TRUE),
                   "Water")
  expect_match(.wri_guess_label("water_resistance"), "^Water")
  expect_match(.wri_guess_label("sense_of_place_iconic_places_resistance"),
               "^Iconic places")
  expect_identical(.wri_guess_label("lyr.1"), "lyr.1")
  expect_length(.wri_viz_label(character()), 0)
  expect_identical(.wri_viz_label("my_layer"), "my_layer")
  expect_match(.wri_caption("WRI_score"), "layer WRI_score$")
  expect_match(.wri_caption(letters[1:5]), "5 layers")
  expect_identical(.wri_num(c(72.456, NA), scale_max = 100), c("72", "NA"))
  expect_identical(.wri_num(0.4567, scale_max = 1), "0.46")
  expect_identical(.wri_num(-0.001, digits = 1L), "0.0")
  expect_equal(.wri_nice_limits(c(61.3, 83.2), bound = c(0, 100)), c(60, 85))
})

test_that("continuous scale rejects categorical palettes", {
  expect_error(scale_fill_wri_c("domains"), "scale_fill_wri_domain")
  expect_error(scale_fill_wri_c("bivariate"), "continuous palette")
  expect_identical(.wri_nice_limits(c(NA, NA), bound = c(0, 100)), c(0, 100))
})
