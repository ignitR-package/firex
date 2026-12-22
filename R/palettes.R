# =============================================================================
# Colour palettes and ggplot2 colour/fill scales for the WRI
#
# Design rules (see dev/SPEC-0.2.md section 3.E):
# * score magnitude  -> one-hue sequential ramp, light = low, dark = high
# * vs. the West     -> diverging red <-> gray <-> blue, equal arms
# * domain identity  -> 8 fixed categorical slots, never cycled
# All hex values below were checked with the dataviz palette validator
# (OKLab lightness monotone per ramp; domain slots pass adjacent CVD checks).
# =============================================================================

# Column names used inside ggplot2::aes() across the viz module; declared so
# R CMD check does not report "no visible binding for global variable".
if (getRversion() >= "2.15.1") {
  utils::globalVariables(c(
    "angle", "colour", "dim_label", "fill", "from", "group", "hi", "hjust",
    "lab_x", "label", "lo", "panel", "place", "row_label", "share",
    "text_col", "value", "var1", "var2", "west", "x", "xmax", "xmin", "y",
    "ymax", "ymin", "lab_w", "median", "poly", "top", "xi", "y0"
  ))
}

#' Validated colour values used by every firex plot
#'
#' * `wri`: 13-step blue ramp (steps 100-700), light -> dark.
#' * `red`: matching red ramp with the same OKLab lightness per step (hue of
#'   the categorical red `#ec4647`), used for the negative diverging arm.
#' * `diverging`: red arm (steps 650, 500, 350, 200) - gray `#efefef` - blue
#'   arm (steps 200, 350, 500, 650); both arms have equal lightness steps.
#' * `classes`: 5-step ordinal ramp (steps 250, 350, 450, 600, 700); the light
#'   end clears 2:1 contrast against white so every class is visible.
#' * `domains`: categorical slots in the fixed WRI domain order.
#' * `bivariate`: published 3x3 (and 2x2 / 4x4) schemes, see
#'   [wri_map_bivariate()].
#' @keywords internal
#' @noRd
.wri_colors <- list(
  wri = c(
    "#cce3fd", "#b6d5f8", "#9dc8f7", "#84b9f3", "#6aabf1", "#519ced",
    "#338ced", "#257de0", "#2370cd", "#1b64be", "#1757ac", "#0f4a96",
    "#0e3d7e"
  ),
  red = c(
    "#fed5d1", "#f8c3bd", "#f6afa8", "#f19a93", "#ec857e", "#e66f69",
    "#e25552", "#d34544", "#c13c3b", "#b23132", "#a02629", "#8b1e21",
    "#75181a"
  ),
  diverging = c(
    "#8b1e21", "#c13c3b", "#e66f69", "#f6afa8", "#efefef",
    "#9dc8f7", "#519ced", "#2370cd", "#0f4a96"
  ),
  classes = c("#84b9f3", "#519ced", "#257de0", "#1757ac", "#0e3d7e"),
  domains = c(
    air_quality = "#257de0",
    communities = "#f47230",
    infrastructure = "#00b894",
    livelihoods = "#f2a600",
    natural_habitats = "#ee7fac",
    sense_of_place = "#008a17",
    species = "#6a4ce2",
    water = "#ec4647"
  ),
  # Categorical slots for places / series that are not domains (first three
  # slots are the ones that validate all-pairs for dot plots).
  series = c("#257de0", "#f47230", "#00b894"),
  # Bivariate schemes, names "<x class>-<y class>" (1 = low, n = high).
  # BlueOr: the blue x orange scheme shipped by the biscale R package
  #   (Prener, Grossenbacher & Zehr; built with Joshua Stevens' blend method).
  #   Chosen as default: best colour-vision-deficiency separation of the
  #   published 3x3 schemes we tested (worst all-pairs OKLab dE 9.0, protan).
  # DkBlue: Joshua Stevens' original pink x blue scheme
  #   (joshuastevens.net/cartography/make-a-bivariate-choropleth-map/).
  bivariate = list(
    BlueOr = list(
      d2 = c("1-1" = "#d3d3d3", "2-1" = "#dd6a29", "1-2" = "#169dd0",
             "2-2" = "#174f28"),
      d3 = c("1-1" = "#d3d3d3", "2-1" = "#d8a386", "3-1" = "#dd6a29",
             "1-2" = "#7ebbd2", "2-2" = "#819185", "3-2" = "#845e29",
             "1-3" = "#169dd0", "2-3" = "#167984", "3-3" = "#174f28"),
      d4 = c("1-1" = "#d3d3d3", "2-1" = "#d6b3a0", "3-1" = "#d9926a",
             "4-1" = "#dd6a29", "1-2" = "#9cc4d2", "2-2" = "#9ea69f",
             "3-2" = "#a08769", "4-2" = "#a36229", "1-3" = "#5fb2d1",
             "2-3" = "#60979f", "3-3" = "#617b69", "4-3" = "#635929",
             "1-4" = "#169dd0", "2-4" = "#16869e", "3-4" = "#166d68",
             "4-4" = "#174f28")
    ),
    DkBlue = list(
      d2 = c("1-1" = "#e8e8e8", "2-1" = "#5ac8c8", "1-2" = "#be64ac",
             "2-2" = "#3b4994"),
      d3 = c("1-1" = "#e8e8e8", "2-1" = "#ace4e4", "3-1" = "#5ac8c8",
             "1-2" = "#dfb0d6", "2-2" = "#a5add3", "3-2" = "#5698b9",
             "1-3" = "#be64ac", "2-3" = "#8c62aa", "3-3" = "#3b4994")
    )
  )
)

#' Chart inks: text, grid and surface colours
#' @keywords internal
#' @noRd
.wri_ink <- list(
  text = "#191919",
  muted = "#666666",
  grid = "#e6e6e6",
  axis = "#c2c2c2",
  surface = "#ffffff",
  na = "#f2f2f2"
)

#' WRI colour palettes
#'
#' Returns the colours firex uses for maps and charts, so your own plots can
#' match the package style.
#'
#' * `"wri"` (default): sequential blue ramp, light = low resilience,
#'   dark = high resilience. Use it for any score or indicator.
#' * `"diverging"`: red (below a reference, e.g. the West-wide median) through
#'   a neutral gray midpoint to blue (above). Use it for differences.
#' * `"domains"`: one fixed colour per WRI domain (named by domain id). Domain
#'   colours mark identity in charts; they are never cycled, so asking for
#'   more than 8 is an error.
#' * `"classes"`: 5 ordinal steps of the blue ramp for classified maps.
#' * `"viridis"`, `"mako"`, `"inferno"`: perceptually uniform alternatives
#'   from [grDevices::hcl.colors()] (dark = low, as in their originals).
#' * `"bivariate"`: the 3 x 3 blue x orange scheme used by
#'   [wri_map_bivariate()], named `"<x class>-<y class>"`.
#'
#' @param name Palette name, one of `"wri"`, `"diverging"`, `"domains"`,
#'   `"viridis"`, `"mako"`, `"inferno"`, `"classes"`, `"bivariate"`.
#' @param n Number of colours. `NULL` returns the palette's native steps
#'   (13 for `"wri"`, 9 for `"diverging"`, 8 for `"domains"`, 5 for
#'   `"classes"`, 9 for the hcl palettes and `"bivariate"`). Sequential and
#'   diverging palettes are interpolated in Lab space for other `n`;
#'   `"domains"` returns the first `n` slots.
#' @param reverse Logical; reverse the colour order.
#'
#' @return A character vector of hex colours (named by domain id for
#'   `"domains"` and by class for `"bivariate"`).
#'
#' @examples
#' wri_palette()
#' wri_palette("diverging", n = 7)
#' wri_palette("domains")
#' wri_palette("domains")[["water"]]
#'
#' # show a palette
#' pal <- wri_palette("wri", n = 9)
#' graphics::barplot(rep(1, 9), col = pal, border = NA, axes = FALSE)
#' @family visualization
#' @export
wri_palette <- function(name = c("wri", "diverging", "domains", "viridis",
                                 "mako", "inferno", "classes", "bivariate"),
                        n = NULL, reverse = FALSE) {
  if (!is.character(name) || length(name) < 1L || anyNA(name)) {
    stop("`name` must be a palette name such as \"wri\" or \"diverging\".",
         call. = FALSE)
  }
  choices <- eval(formals(wri_palette)$name)
  name <- tryCatch(
    match.arg(tolower(name[1]), choices),
    error = function(e) {
      stop("Unknown palette \"", name[1], "\". Choose one of: ",
           paste(choices, collapse = ", "), ".", call. = FALSE)
    }
  )
  if (!is.null(n)) {
    if (!is.numeric(n) || length(n) != 1L || is.na(n) || n < 1 ||
        n != round(n)) {
      stop("`n` must be a single positive whole number (or NULL).",
           call. = FALSE)
    }
    n <- as.integer(n)
  }
  if (!is.logical(reverse) || length(reverse) != 1L || is.na(reverse)) {
    stop("`reverse` must be TRUE or FALSE.", call. = FALSE)
  }

  out <- switch(
    name,
    wri = .wri_ramp(.wri_colors$wri, n),
    diverging = .wri_ramp(.wri_colors$diverging, n),
    classes = .wri_ordinal(n %||% 5L),
    domains = {
      pal <- .wri_colors$domains
      if (!is.null(n)) {
        if (n > length(pal)) {
          stop("The \"domains\" palette has 8 fixed colours (one per WRI ",
               "domain) and is never recycled; asked for ", n, ".\n",
               "Use facets or group the extra series as \"Other\".",
               call. = FALSE)
        }
        pal <- pal[seq_len(n)]
      }
      pal
    },
    bivariate = {
      if (!is.null(n) && !n %in% c(4L, 9L, 16L)) {
        stop("The \"bivariate\" palette comes in 4, 9 or 16 colours ",
             "(2x2, 3x3, 4x4).", call. = FALSE)
      }
      k <- if (is.null(n)) 3L else as.integer(round(sqrt(n)))
      .wri_colors$bivariate$BlueOr[[paste0("d", k)]]
    },
    # hcl.colors() palettes: keep their native order (dark = low)
    grDevices::hcl.colors(n %||% 9L, palette = switch(
      name, viridis = "viridis", mako = "Mako", inferno = "Inferno"
    ))
  )
  if (isTRUE(reverse)) out <- rev(out)
  out
}

#' Interpolate a ramp to n colours (Lab space); NULL n = native steps
#' @keywords internal
#' @noRd
.wri_ramp <- function(colours, n = NULL) {
  if (is.null(n) || n == length(colours)) return(colours)
  if (n == 1L) return(colours[ceiling(length(colours) / 2)])
  grDevices::colorRampPalette(colours, space = "Lab")(n)
}

#' n ordinal class colours from the blue ramp (light end clears 2:1)
#'
#' Uses the validated 5-step ramp for n = 5 and interpolates the 250-700
#' section of the ramp otherwise, so every class stays visible on white.
#' @keywords internal
#' @noRd
.wri_ordinal <- function(n) {
  if (n == 5L) return(.wri_colors$classes)
  .wri_ramp(.wri_colors$wri[4:13], max(1L, n))
}

#' Look up the colour of WRI domains (ids or labels; NA for unknown)
#' @keywords internal
#' @noRd
.wri_domain_colour <- function(domain) {
  pal <- .wri_colors$domains
  key <- tolower(gsub("[^A-Za-z]+", "_", as.character(domain)))
  key <- sub("^_+|_+$", "", key)
  # iconic_places / iconic_species inherit the sense-of-place colour
  key[key %in% names(.wri_subdomain_labels)] <- "sense_of_place"
  key[grepl("^sense_of_place", key)] <- "sense_of_place"
  out <- unname(pal[key])
  out[key %in% c("wri", "wri_score", "index")] <- .wri_ink$text
  out
}

#' Blend colours toward another colour (0 = unchanged, 1 = `with`)
#' @keywords internal
#' @noRd
.wri_mix <- function(col, amount = 0.5, with = "#ffffff") {
  a <- grDevices::col2rgb(col) / 255
  b <- as.vector(grDevices::col2rgb(with) / 255)
  m <- a * (1 - amount) + b * amount
  grDevices::rgb(m[1, ], m[2, ], m[3, ])
}

#' Pick a legible text ink for labels placed on a fill colour
#'
#' Chooses near-black or white, whichever has the higher WCAG contrast
#' ratio against the fill.
#' @keywords internal
#' @noRd
.wri_text_on <- function(fill) {
  out <- rep(.wri_ink$text, length(fill))
  ok <- !is.na(fill)
  if (!any(ok)) return(out)
  rgb <- grDevices::col2rgb(fill[ok]) / 255
  lin <- ifelse(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055)^2.4)
  lum <- colSums(lin * c(0.2126, 0.7152, 0.0722))
  # contrast vs white (L = 1) and vs ink #191919 (L ~ 0.0097)
  c_white <- 1.05 / (lum + 0.05)
  c_ink <- (lum + 0.05) / (0.0097 + 0.05)
  out[ok] <- ifelse(c_white > c_ink, "#ffffff", .wri_ink$text)
  out
}

#' Map numeric values to colours of a palette over given limits
#' @keywords internal
#' @noRd
.wri_value_colour <- function(v, colours, limits) {
  t <- (v - limits[1]) / (limits[2] - limits[1])
  t <- pmin(pmax(t, 0), 1)
  out <- rep(NA_character_, length(v))
  ok <- !is.na(t)
  if (any(ok)) {
    m <- grDevices::colorRamp(colours, space = "Lab")(t[ok])
    out[ok] <- grDevices::rgb(m[, 1], m[, 2], m[, 3], maxColorValue = 255)
  }
  out
}

# -----------------------------------------------------------------------------
# ggplot2 scales
# -----------------------------------------------------------------------------

#' Continuous WRI fill scale
#'
#' A ggplot2 fill scale using a firex palette - the sequential blue `"wri"`
#' ramp by default (light = low resilience, dark = high).
#'
#' @param palette Palette name passed to [wri_palette()]: `"wri"`,
#'   `"viridis"`, `"mako"`, `"inferno"` or `"diverging"`.
#' @param limits Numeric length-2 limits, or `NULL` to use the data range.
#'   Use `c(0, 100)` for scores and `c(0, 1)` for indicators to make maps
#'   comparable.
#' @param ... Passed on to [ggplot2::scale_fill_gradientn()] (for example
#'   `name`, `breaks`, `labels`, `guide`).
#' @param reverse Logical; reverse the palette.
#' @param na.value Colour for missing values (default transparent).
#' @param aesthetics Aesthetics the scale applies to.
#'
#' @return A ggplot2 `Scale` object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   df <- expand.grid(x = 1:20, y = 1:20)
#'   df$value <- df$x * 5
#'   ggplot2::ggplot(df, ggplot2::aes(x, y, fill = value)) +
#'     ggplot2::geom_raster() +
#'     scale_fill_wri_c(limits = c(0, 100)) +
#'     theme_wri(map = TRUE)
#' }
#' @family visualization
#' @export
scale_fill_wri_c <- function(palette = "wri", limits = NULL, ...,
                             reverse = FALSE, na.value = "transparent",
                             aesthetics = "fill") {
  .wri_check_limits(limits)
  if (is.character(palette) && length(palette) == 1L &&
      tolower(palette) %in% c("domains", "bivariate")) {
    stop("scale_fill_wri_c() needs a continuous palette (\"wri\", ",
         "\"viridis\", \"mako\", \"inferno\" or \"diverging\"). For domain ",
         "colours use scale_fill_wri_domain().", call. = FALSE)
  }
  ggplot2::scale_fill_gradientn(
    colours = wri_palette(palette, reverse = reverse),
    limits = limits,
    na.value = na.value,
    aesthetics = aesthetics,
    ...
  )
}

#' Discrete (classified) WRI fill scale
#'
#' For classified maps and ordered categories (e.g. the output of
#' `wri_classify()`). Colours come from the ordinal blue ramp, so the first
#' (lowest) class is light and the last is dark; every class stays visible on
#' a white background.
#'
#' @param palette `"wri"` (ordinal blue steps), `"diverging"`, `"viridis"`,
#'   `"mako"` or `"inferno"`.
#' @param ... Passed on to [ggplot2::discrete_scale()] (for example `name`,
#'   `labels`, `drop`, `guide`).
#' @param reverse Logical; reverse the colour order.
#' @param na.value Colour for missing values.
#' @param aesthetics Aesthetics the scale applies to.
#'
#' @return A ggplot2 `Scale` object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   df <- data.frame(
#'     class = factor(c("Very low", "Low", "Moderate", "High", "Very high"),
#'                    levels = c("Very low", "Low", "Moderate", "High",
#'                               "Very high")),
#'     n = c(5, 12, 30, 22, 8)
#'   )
#'   ggplot2::ggplot(df, ggplot2::aes(class, n, fill = class)) +
#'     ggplot2::geom_col(width = 0.7) +
#'     scale_fill_wri_d() +
#'     theme_wri()
#' }
#' @family visualization
#' @export
scale_fill_wri_d <- function(palette = "wri", ..., reverse = FALSE,
                             na.value = .wri_ink$na, aesthetics = "fill") {
  if (!is.character(palette) || length(palette) != 1L) {
    stop("`palette` must be a single palette name, e.g. \"wri\".",
         call. = FALSE)
  }
  if (identical(palette, "domains")) {
    stop("For domain colours use scale_fill_wri_domain().", call. = FALSE)
  }
  wri_palette(palette) # validates the name early, with a helpful error
  pal_fun <- function(n) {
    cols <- if (identical(palette, "wri") || identical(palette, "classes")) {
      .wri_ordinal(n)
    } else {
      wri_palette(palette, n = n)
    }
    if (isTRUE(reverse)) rev(cols) else cols
  }
  ggplot2::discrete_scale(
    aesthetics = aesthetics,
    palette = pal_fun,
    na.value = na.value,
    ...
  )
}

#' Diverging WRI fill scale
#'
#' Red (below the midpoint) - neutral gray (at the midpoint) - blue (above).
#' Limits are symmetric around the midpoint by default, so equal distances
#' above and below get equally strong colours. Use it for differences from
#' the West-wide median (see `wri_relative()`) or for correlations.
#'
#' @param midpoint Value shown as neutral gray (default 0).
#' @param limits Numeric length-2 limits, or `NULL` for limits symmetric
#'   around `midpoint` that cover the data.
#' @param ... Passed on to [ggplot2::scale_fill_gradientn()].
#' @param reverse Logical; swap the red and blue arms.
#' @param na.value Colour for missing values (default transparent).
#' @param aesthetics Aesthetics the scale applies to.
#'
#' @return A ggplot2 `Scale` object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   df <- expand.grid(x = 1:20, y = 1:20)
#'   df$diff <- (df$x - 8) * 1.5
#'   ggplot2::ggplot(df, ggplot2::aes(x, y, fill = diff)) +
#'     ggplot2::geom_raster() +
#'     scale_fill_wri_diverging(name = "Points vs West median") +
#'     theme_wri(map = TRUE)
#' }
#' @family visualization
#' @export
scale_fill_wri_diverging <- function(midpoint = 0, limits = NULL, ...,
                                     reverse = FALSE,
                                     na.value = "transparent",
                                     aesthetics = "fill") {
  if (!is.numeric(midpoint) || length(midpoint) != 1L ||
      !is.finite(midpoint)) {
    stop("`midpoint` must be a single finite number.", call. = FALSE)
  }
  .wri_check_limits(limits)
  if (is.null(limits)) {
    # A limits function makes the scale (and legend) symmetric around the
    # midpoint whatever the data range is.
    limits <- function(r) {
      half <- max(abs(r - midpoint), na.rm = TRUE)
      if (!is.finite(half) || half == 0) half <- 1
      midpoint + c(-half, half)
    }
  }
  # Rescale so the midpoint always lands on the gray centre of the ramp, even
  # when user-supplied limits are not symmetric.
  rescaler <- function(x, to = c(0, 1), from = range(x, na.rm = TRUE)) {
    half <- max(abs(from - midpoint))
    if (!is.finite(half) || half == 0) half <- 1
    (x - midpoint) / (2 * half) + 0.5
  }
  ggplot2::scale_fill_gradientn(
    colours = wri_palette("diverging", reverse = reverse),
    limits = limits,
    rescaler = rescaler,
    na.value = na.value,
    aesthetics = aesthetics,
    ...
  )
}

#' Domain colour scales
#'
#' Fixed identity colours for the 8 WRI domains, matched by domain id
#' (`"water"`) or label (`"Water"`). The overall WRI score (`"wri"`,
#' `"WRI score"`) is drawn in the text ink. The legend always lists domains
#' in the WRI order. Use these only where identity matters (charts, not
#' maps).
#'
#' @param ... Passed on to [ggplot2::scale_colour_manual()] /
#'   [ggplot2::scale_fill_manual()].
#' @param aesthetics Aesthetics the scale applies to.
#'
#' @return A ggplot2 `Scale` object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   df <- data.frame(domain = c("water", "species", "communities"),
#'                    score = c(61, 74, 55))
#'   ggplot2::ggplot(df, ggplot2::aes(score, domain, colour = domain)) +
#'     ggplot2::geom_point(size = 3) +
#'     scale_colour_wri_domain() +
#'     theme_wri()
#' }
#' @family visualization
#' @export
scale_colour_wri_domain <- function(..., aesthetics = "colour") {
  vals <- .wri_domain_values()
  ggplot2::scale_colour_manual(
    ...,
    values = vals,
    breaks = names(vals),
    aesthetics = aesthetics
  )
}

#' @rdname scale_colour_wri_domain
#' @export
scale_color_wri_domain <- function(..., aesthetics = "colour") {
  scale_colour_wri_domain(..., aesthetics = aesthetics)
}

#' @rdname scale_colour_wri_domain
#' @export
scale_fill_wri_domain <- function(..., aesthetics = "fill") {
  vals <- .wri_domain_values()
  ggplot2::scale_fill_manual(
    ...,
    values = vals,
    breaks = names(vals),
    aesthetics = aesthetics
  )
}

#' Domain colours keyed by id AND label (plus subdomains and the WRI score)
#' @keywords internal
#' @noRd
.wri_domain_values <- function() {
  pal <- .wri_colors$domains
  sop <- pal[["sense_of_place"]]
  c(
    pal,
    stats::setNames(unname(pal), unname(.wri_domain_labels[names(pal)])),
    iconic_places = sop, iconic_species = sop,
    stats::setNames(c(sop, sop), unname(.wri_subdomain_labels)),
    wri = .wri_ink$text, "WRI score" = .wri_ink$text
  )
}

#' Validate a limits argument (NULL or finite increasing length-2 numeric)
#' @keywords internal
#' @noRd
.wri_check_limits <- function(limits) {
  if (is.null(limits) || is.function(limits)) return(invisible(TRUE))
  if (!is.numeric(limits) || length(limits) != 2L || anyNA(limits) ||
      !all(is.finite(limits)) || limits[1] >= limits[2]) {
    stop("`limits` must be NULL or two increasing numbers, e.g. c(0, 100).",
         call. = FALSE)
  }
  invisible(TRUE)
}
