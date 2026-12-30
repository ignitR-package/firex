# =============================================================================
# Charts: place profiles, scorecards, comparisons, distributions,
# correlations and the structure of the index.
#
# Every function returns a ggplot object (never prints). Profile-type inputs
# follow the wri_profile() contract (SPEC section 3.D): columns place, domain,
# domain_label, dimension, id, mean, median, q25, q75, west_median,
# diff_vs_west, n_cells, with one WRI_score row (domain = "wri").
# =============================================================================

#' Plot a place profile (report card) as a lollipop chart
#'
#' One row per domain, sorted by score: the dot is the place's mean score,
#' the gray tick is the West-wide median and the stem shows the gap between
#' them. The overall WRI score is the dark vertical line. Several dimensions
#' (status, resistance, resilience ...) become side-by-side panels on one
#' 0-100 axis (0-1 dimensions are multiplied by 100).
#'
#' @param profile A `wri_profile` from [wri_profile()] (or a data frame with
#'   at least `domain`, `dimension` and `mean` columns, such as
#'   `as.data.frame(profile)`; a numeric `scale` column, as in profile
#'   output, is divided out first).
#' @param show_west Logical; draw West-wide medians (gray ticks) and stems
#'   from them.
#' @param full_scale Logical; `TRUE` draws the full 0-100 axis with stems
#'   from 0 (classic lollipop); `FALSE` (default) zooms to the data so small
#'   differences are visible.
#' @param title,subtitle Title / subtitle (`NULL` = automatic, `NA` = none).
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   prof <- data.frame(
#'     place = "Example County",
#'     domain = c("wri", "air_quality", "communities", "water", "species"),
#'     dimension = "domain_score",
#'     id = c("WRI_score", "air_quality_domain_score",
#'            "communities_domain_score", "water_domain_score",
#'            "species_domain_score"),
#'     mean = c(71, 76, 58, 66, 80),
#'     west_median = c(73, 75, 62, 70, 77)
#'   )
#'   wri_plot_profile(prof)
#' }
#' \donttest{
#' if (interactive()) {
#'   plot(wri_profile("Butte County, CA"))
#' }
#' }
#' @family visualization
#' @export
wri_plot_profile <- function(profile, show_west = TRUE, full_scale = FALSE,
                             title = NULL, subtitle = NULL) {
  .wri_check_flag(show_west, "show_west")
  .wri_check_flag(full_scale, "full_scale")
  d <- .wri_profile_prep(profile)
  if (length(unique(d$place)) > 1L) {
    message("The profile holds ", length(unique(d$place)), " places; ",
            "drawing wri_plot_compare() instead.")
    return(wri_plot_compare(profile, show_west = show_west,
                            full_scale = full_scale, title = title,
                            subtitle = subtitle))
  }
  place <- d$place[1]
  w <- d[d$is_wri & !is.na(d$mean), , drop = FALSE]
  d <- d[!d$is_wri & !is.na(d$mean), , drop = FALSE]
  if (!nrow(d)) {
    stop("The profile has no domain rows with values to plot.",
         call. = FALSE)
  }
  d$dim_label <- droplevels(d$dim_label)

  # Row order: by the domain score (or the first dimension), lowest at the
  # bottom, so the chart reads as a ranking.
  key_dim <- if ("domain_score" %in% d$dimension) "domain_score" else
    as.character(d$dimension[order(d$dim_label)][1])
  k <- d[d$dimension == key_dim, , drop = FALSE]
  lev <- unique(c(k$row_label[order(k$mean)], d$row_label))
  d$row_label <- factor(d$row_label, levels = lev)

  has_west <- isTRUE(show_west) && any(!is.na(d$west))
  lims <- if (full_scale) c(0, 100) else
    .wri_nice_limits(c(d$mean, if (has_west) d$west, w$mean), bound = c(0, 100))
  span <- lims[2] - lims[1]
  nf <- nlevels(d$dim_label)
  # label offset in data units; panels are narrower when dimensions facet
  off <- 0.018 * span * max(1, 0.75 * nf)

  # stems: from the West median (gap), from 0 (full scale) or none
  if (has_west) {
    d$from <- ifelse(is.na(d$west), d$mean, d$west)
  } else if (full_scale) {
    d$from <- 0
  } else {
    d$from <- NA_real_
  }
  d$label <- .wri_num(d$mean, scale_max = 100)
  d <- cbind(d, .wri_lollipop_labels(d$mean, d$from, d$label, lims, nf, off))
  d$text_col <- .wri_ink$text

  p <- ggplot2::ggplot(d, ggplot2::aes(y = row_label))
  if (any(!is.na(d$from))) {
    p <- p + ggplot2::geom_segment(
      data = d[!is.na(d$from), , drop = FALSE],
      ggplot2::aes(x = from, xend = mean, yend = row_label, colour = colour),
      linewidth = 0.8, lineend = "round"
    )
  }
  if (has_west) {
    p <- p + ggplot2::geom_point(
      data = d[!is.na(d$west), , drop = FALSE],
      ggplot2::aes(x = west), shape = 124, size = 4.2,
      colour = .wri_ink$muted
    )
  }
  x_exp <- .wri_label_expansion(d$lab_x, d$hjust, d$lab_w, lims)
  if (nrow(w) && "domain_score" %in% d$dimension) {
    # The WRI label goes on the side of its line with more room, so it
    # always stays inside the panel.
    wx <- w$mean[1]
    wlab <- paste0("WRI score ", .wri_num(wx, scale_max = 100))
    lo <- lims[1] - x_exp[1] * span
    hi <- lims[2] + x_exp[2] * span
    w_right <- (hi - wx) >= (wx - lo)
    wl <- data.frame(
      xi = wx,
      x = if (w_right) wx + off * 0.6 else wx - off * 0.6,
      hjust = if (w_right) 0 else 1,
      dim_label = factor(.wri_dimension_labels[["domain_score"]],
                         levels = levels(d$dim_label)),
      y = length(lev) + 0.85,
      label = wlab
    )
    p <- p +
      ggplot2::geom_vline(data = wl, ggplot2::aes(xintercept = xi),
                          colour = .wri_ink$text, linewidth = 0.5) +
      ggplot2::geom_text(data = wl, ggplot2::aes(x = x, y = y, label = label,
                                                 hjust = hjust),
                         vjust = 0.5, size = 3.2,
                         fontface = "bold", colour = .wri_ink$text,
                         inherit.aes = FALSE)
  }
  # Every value label sits on a small surface-coloured chip, so a stem or
  # the WRI reference line passing behind it never cuts through the digits.
  chip <- d
  if (nrow(chip)) {
    chip$y0 <- as.numeric(chip$row_label)
    p <- p + ggplot2::geom_rect(
      data = chip,
      ggplot2::aes(xmin = ifelse(hjust == 0, lab_x, lab_x - lab_w),
                   xmax = ifelse(hjust == 0, lab_x + lab_w, lab_x),
                   ymin = y0 - 0.22, ymax = y0 + 0.22),
      fill = .wri_ink$surface, colour = NA, inherit.aes = FALSE
    )
  }
  p <- p +
    ggplot2::geom_point(ggplot2::aes(x = mean, fill = colour), shape = 21,
                        size = 3.6, colour = .wri_ink$surface, stroke = 0.9) +
    ggplot2::geom_text(ggplot2::aes(x = lab_x, label = label, hjust = hjust),
                       size = 3.1, colour = .wri_ink$text) +
    ggplot2::scale_fill_identity() +
    ggplot2::scale_colour_identity() +
    ggplot2::scale_x_continuous(
      breaks = .wri_breaks(lims),
      # room for value labels on either side of their dot
      expand = ggplot2::expansion(mult = x_exp)
    ) +
    ggplot2::scale_y_discrete(
      expand = ggplot2::expansion(add = c(0.6, if (nrow(w)) 1.2 else 0.6))
    ) +
    ggplot2::coord_cartesian(xlim = lims, clip = "off") +
    theme_wri() +
    ggplot2::theme(
      panel.grid.major.y = ggplot2::element_blank(),
      axis.text.y = ggplot2::element_text(colour = .wri_ink$text,
                                          size = ggplot2::rel(0.95))
    )
  if (nlevels(d$dim_label) > 1L) {
    p <- p + ggplot2::facet_wrap(ggplot2::vars(dim_label), nrow = 1)
  }

  # Titles say what to see: best and worst domain.
  if (is.null(title)) {
    title <- if (nrow(k) >= 2L) {
      paste0(place, ": highest in ", k$row_label[which.max(k$mean)],
             ", lowest in ", k$row_label[which.min(k$mean)])
    } else {
      paste0(place, ": wildfire resilience by domain")
    }
  }
  if (is.null(subtitle)) {
    wri_txt <- if (nrow(w)) {
      paste0("WRI score ", .wri_num(w$mean[1], scale_max = 100),
             if (!is.na(w$west[1])) paste0(" (West-wide median ",
                                           .wri_num(w$west[1], 100), ")"),
             ". ")
    } else ""
    subtitle <- paste0(
      wri_txt, "Dots: mean score of the place",
      if (has_west) "; gray ticks: West-wide median" else "", "."
    )
  }
  p + ggplot2::labs(
    title = .wri_na_null(title), subtitle = .wri_wrap(subtitle),
    x = .wri_score_axis(any(d$scaled)), y = NULL,
    caption = .wri_caption(NULL)
  )
}

#' Scorecard heatmap of a place profile
#'
#' A domains x dimensions grid of tiles coloured on the 0-100 WRI ramp, with
#' the score printed in each tile (white or near-black for contrast). The
#' small number under each score is the difference from the West-wide
#' median. Several places become side-by-side panels.
#'
#' @inheritParams wri_plot_profile
#' @param show_west Logical; print the difference from the West-wide median
#'   under each score.
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   prof <- expand.grid(
#'     domain = c("air_quality", "communities", "water"),
#'     dimension = c("status", "resistance", "resilience", "domain_score"),
#'     stringsAsFactors = FALSE
#'   )
#'   prof$place <- "Example County"
#'   prof$mean <- ifelse(prof$dimension == "domain_score",
#'                       seq(55, 80, length.out = nrow(prof)),
#'                       seq(0.4, 0.8, length.out = nrow(prof)))
#'   wri_plot_scorecard(prof)
#' }
#' @family visualization
#' @export
wri_plot_scorecard <- function(profile, show_west = TRUE, title = NULL,
                               subtitle = NULL) {
  .wri_check_flag(show_west, "show_west")
  d <- .wri_profile_prep(profile)
  d <- d[!is.na(d$dimension), , drop = FALSE]
  places <- unique(d$place)

  # Fixed WRI order top to bottom (WRI score first), complete grid so
  # missing combinations show as an empty tile rather than a hole.
  rows <- unique(d[, c("row_label", "order"), drop = FALSE])
  rows <- rows[order(rows$order, rows$row_label), , drop = FALSE]
  lev <- rev(unique(rows$row_label))
  dims <- levels(droplevels(d$dim_label))
  grid <- expand.grid(place = places, row_label = lev, dim_label = dims,
                      stringsAsFactors = FALSE)
  key <- function(z) paste(z$place, z$row_label, z$dim_label, sep = "\r")
  hit <- match(key(grid), key(d))
  grid$mean <- d$mean[hit]
  grid$west <- d$west[hit]
  grid$row_label <- factor(grid$row_label, levels = lev)
  grid$dim_label <- factor(grid$dim_label, levels = dims)
  grid$place <- factor(grid$place, levels = places)
  # the WRI score only exists as a score: drop its empty dimension tiles
  grid <- grid[!(grid$row_label == "WRI score" & is.na(grid$mean)), ,
               drop = FALSE]

  # Colours stretch over the values shown (at least a 30-point window) so
  # differences between tiles are visible; the printed numbers carry the
  # exact values.
  fill_lims <- .wri_nice_limits(grid$mean, bound = c(0, 100))
  if (diff(fill_lims) < 30) {
    mid <- mean(fill_lims)
    fill_lims <- pmin(pmax(mid + c(-15, 15), 0), 100)
    if (diff(fill_lims) < 30) {
      fill_lims <- if (fill_lims[1] == 0) c(0, 30) else c(70, 100)
    }
  }
  fill_hex <- .wri_value_colour(grid$mean, .wri_colors$wri, fill_lims)
  grid$text_col <- ifelse(is.na(grid$mean), .wri_ink$muted,
                          .wri_text_on(fill_hex))
  grid$label <- ifelse(is.na(grid$mean), "\u2013",
                       .wri_num(grid$mean, scale_max = 100))
  diff <- grid$mean - grid$west
  rd <- round(diff)
  grid$sub <- ifelse(is.na(rd), "",
                     paste0(ifelse(rd > 0, "+", ""), format(rd, trim = TRUE),
                            " vs West"))
  show_sub <- isTRUE(show_west) && any(nzchar(grid$sub))

  p <- ggplot2::ggplot(grid, ggplot2::aes(x = dim_label, y = row_label)) +
    ggplot2::geom_tile(ggplot2::aes(fill = mean), width = 0.95,
                       height = 0.92) +
    ggplot2::geom_text(
      ggplot2::aes(label = label, colour = text_col),
      size = 3.6, fontface = "bold",
      nudge_y = if (show_sub) 0.13 else 0
    )
  if (show_sub) {
    p <- p + ggplot2::geom_text(
      ggplot2::aes(label = sub, colour = text_col),
      size = 2.5, nudge_y = -0.2
    )
  }
  p <- p +
    scale_fill_wri_c(limits = fill_lims, na.value = .wri_ink$na,
                     oob = function(x, range = c(0, 1), ...) {
                       pmin(pmax(x, range[1]), range[2])
                     },
                     guide = "none") +
    ggplot2::scale_colour_identity() +
    ggplot2::scale_x_discrete(position = "top",
                              expand = ggplot2::expansion(add = 0.02)) +
    ggplot2::scale_y_discrete(expand = ggplot2::expansion(add = 0.02)) +
    theme_wri() +
    ggplot2::theme(
      panel.grid.major = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(colour = .wri_ink$text,
                                          size = ggplot2::rel(0.9)),
      axis.text.y = ggplot2::element_text(colour = .wri_ink$text,
                                          size = ggplot2::rel(0.95))
    )
  if (length(places) > 1L) {
    p <- p + ggplot2::facet_wrap(ggplot2::vars(place), nrow = 1)
  }
  if (is.null(title)) {
    title <- if (length(places) == 1L) paste0(places, " scorecard") else
      "Scorecards side by side"
  }
  if (is.null(subtitle)) {
    subtitle <- paste0(
      "Mean score by domain and dimension (0\u2013100; darker = more ",
      "resilient).",
      if (show_sub) "\nSmall print: difference from the West-wide median."
      else ""
    )
  }
  p + ggplot2::labs(
    title = .wri_na_null(title), subtitle = .wri_wrap(subtitle),
    x = NULL, y = NULL,
    caption = .wri_caption(NULL, extra = if (any(d$scaled))
      "Status, resistance, recovery and resilience (0\u20131) are shown \u00d7 100.")
  )
}

#' Compare places domain by domain
#'
#' A Cleveland dot plot: one row per domain, one dot per place, a gray
#' connector spanning the places and a gray tick at the West-wide median.
#' Up to three places share one panel (colours from the first three
#' categorical slots, which stay distinguishable for colour-blind readers);
#' more places become small multiples.
#'
#' @param comparison A `wri_comparison` from [wri_compare()] (or a profile
#'   data frame with several places).
#' @param dimension Which dimension to compare: `"domain_score"` (default),
#'   `"status"`, `"resistance"`, `"recovery"` or `"resilience"`.
#' @inheritParams wri_plot_profile
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   cmp <- expand.grid(place = c("County A", "County B"),
#'                      domain = c("wri", "air_quality", "water", "species"),
#'                      stringsAsFactors = FALSE)
#'   cmp$dimension <- "domain_score"
#'   cmp$mean <- c(70, 74, 76, 71, 60, 68, 82, 79)
#'   cmp$west_median <- rep(c(73, 75, 70, 77), each = 2)
#'   wri_plot_compare(cmp)
#' }
#' \donttest{
#' if (interactive()) {
#'   plot(wri_compare(c("Butte County, CA", "Boulder County, CO")))
#' }
#' }
#' @family visualization
#' @export
wri_plot_compare <- function(comparison, dimension = "domain_score",
                             show_west = TRUE, full_scale = FALSE,
                             title = NULL, subtitle = NULL) {
  .wri_check_flag(show_west, "show_west")
  .wri_check_flag(full_scale, "full_scale")
  d <- .wri_profile_prep(comparison, arg = "comparison")
  if (!is.character(dimension) || length(dimension) != 1L) {
    stop("`dimension` must be one dimension name, e.g. \"domain_score\".",
         call. = FALSE)
  }
  avail <- unique(as.character(d$dimension))
  if (!dimension %in% avail) {
    stop("Dimension \"", dimension, "\" is not in the comparison. ",
         "Available: ", paste(avail, collapse = ", "), ".", call. = FALSE)
  }
  d <- d[d$dimension == dimension & !is.na(d$mean), , drop = FALSE]
  if (!nrow(d)) stop("No values to compare.", call. = FALSE)
  places <- unique(d$place)
  k <- length(places)
  d$place <- factor(d$place, levels = places)

  # rows: domains by mean across places (lowest at the bottom); WRI on top
  avg <- tapply(d$mean, d$row_label, mean)
  is_w <- tapply(d$is_wri, d$row_label, any)
  lev <- c(names(sort(avg[!is_w])), names(avg[is_w]))
  d$row_label <- factor(d$row_label, levels = lev)

  has_west <- isTRUE(show_west) && any(!is.na(d$west))
  lims <- if (full_scale) c(0, 100) else
    .wri_nice_limits(c(d$mean, if (has_west) d$west), bound = c(0, 100))
  span <- lims[2] - lims[1]
  west <- unique(d[!is.na(d$west), c("row_label", "place", "west"),
                   drop = FALSE])
  if (k <= 3L) west <- unique(west[, c("row_label", "west"), drop = FALSE])

  p <- ggplot2::ggplot(d, ggplot2::aes(y = row_label))
  if (k <= 3L) {
    cols <- stats::setNames(.wri_colors$series[seq_len(k)], places)
    rng <- do.call(rbind, lapply(split(d, d$row_label, drop = TRUE),
                                 function(z) data.frame(
                                   row_label = z$row_label[1],
                                   lo = min(z$mean), hi = max(z$mean))))
    p <- p + ggplot2::geom_segment(
      data = rng, ggplot2::aes(x = lo, xend = hi, yend = row_label),
      colour = "#d4d4d4", linewidth = 1.4, lineend = "round"
    )
    if (has_west) {
      p <- p + ggplot2::geom_point(data = west, ggplot2::aes(x = west),
                                   shape = 124, size = 4.2,
                                   colour = .wri_ink$muted)
    }
    # Places are dodged vertically by a small fixed offset inside each row
    # (first place on top, as in the legend), so equal values never hide
    # one another; the range bar and West tick stay on the row's centre.
    dodge <- .wri_dodge_offsets(k)
    for (i in seq_len(k)) {
      p <- p + ggplot2::geom_point(
        data = d[d$place == places[i], , drop = FALSE],
        ggplot2::aes(x = mean, fill = place), shape = 21, size = 3.4,
        colour = .wri_ink$surface, stroke = 0.8,
        position = ggplot2::position_nudge(y = dodge[i])
      )
    }
    p <- p +
      ggplot2::scale_fill_manual(values = cols, breaks = places, name = NULL)
    # Direct labels on the top row, only when the dots are far enough apart
    # not to collide (the legend carries identity otherwise).
    top <- d[d$row_label == lev[length(lev)], , drop = FALSE]
    top <- top[order(top$mean), , drop = FALSE]
    if (k >= 2L && nrow(top) == k && all(diff(top$mean) >= 0.12 * span)) {
      p <- p + ggplot2::geom_text(
        data = top, ggplot2::aes(x = mean, label = place),
        nudge_y = 0.55, size = 3, colour = .wri_ink$text
      )
    }
  } else {
    d$from <- if (has_west) ifelse(is.na(d$west), d$mean, d$west) else NA
    if (has_west) {
      p <- p + ggplot2::geom_segment(
        data = d[!is.na(d$from), , drop = FALSE],
        ggplot2::aes(x = from, xend = mean, yend = row_label),
        colour = .wri_colors$series[1], linewidth = 0.7
      ) + ggplot2::geom_point(data = west, ggplot2::aes(x = west),
                              shape = 124, size = 3.6,
                              colour = .wri_ink$muted)
    }
    p <- p + ggplot2::geom_point(
      ggplot2::aes(x = mean), shape = 21, size = 3,
      fill = .wri_colors$series[1], colour = .wri_ink$surface, stroke = 0.8
    ) + ggplot2::facet_wrap(ggplot2::vars(place))
  }
  dim_lab <- .wri_dimension_labels[dimension]
  if (is.na(dim_lab)) dim_lab <- dimension
  p <- p +
    ggplot2::scale_x_continuous(
      breaks = .wri_breaks(lims), expand = ggplot2::expansion(mult = 0.04)
    ) +
    ggplot2::scale_y_discrete(expand = ggplot2::expansion(add = c(0.6, 0.9))) +
    ggplot2::coord_cartesian(xlim = lims, clip = "off") +
    theme_wri() +
    ggplot2::theme(
      panel.grid.major.y = ggplot2::element_blank(),
      axis.text.y = ggplot2::element_text(colour = .wri_ink$text,
                                          size = ggplot2::rel(0.95)),
      legend.position = "top",
      legend.justification = "left",
      legend.margin = ggplot2::margin(0, 0, 0, 0),
      legend.text = ggplot2::element_text(colour = .wri_ink$text,
                                          size = ggplot2::rel(0.9))
    )
  if (is.null(title)) {
    title <- if (k == 2L) {
      paste0(places[1], " vs ", places[2], ": ", tolower(dim_lab),
             "s compared")
    } else paste0(k, " places compared: ", tolower(dim_lab), "s by domain")
  }
  if (is.null(subtitle)) {
    subtitle <- paste0("Dots: mean ", tolower(dim_lab), " of each place",
                       if (has_west) "; gray ticks: West-wide median" else "",
                       ".")
  }
  p + ggplot2::labs(
    title = .wri_na_null(title), subtitle = .wri_wrap(subtitle),
    x = .wri_score_axis(any(d$scaled)), y = NULL,
    caption = .wri_caption(NULL)
  )
}

#' Distribution of WRI values (histogram)
#'
#' Shows how values are spread across an area: bars are the share of the
#' area in each value range, coloured on the WRI ramp; the dark line marks
#' the median of the area and the gray line the West-wide median. Several
#' layers (or several places via `by`) become small multiples.
#'
#' Cells of the WRI grid all have the same area (EPSG:5070 is an
#' equal-area projection), so the share of cells is the share of area.
#'
#' @param x A `SpatRaster` (one or more layers) or a numeric vector.
#' @param by Optional places to split by: a `SpatVector`/`sf` of polygons or
#'   place names (see [wri_place()]). One panel per place.
#' @param bins Approximate number of bars.
#' @param show_west Logical; mark the West-wide median of WRI layers.
#' @param max_cells Maximum cells read per layer (larger rasters are
#'   averaged or sampled first).
#' @param title,subtitle Title / subtitle (`NULL` = automatic, `NA` = none).
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   r <- terra::rast(nrows = 60, ncols = 80, xmin = -2.2e6,
#'                    xmax = -2.2e6 + 7200, ymin = 1.95e6,
#'                    ymax = 1.95e6 + 5400, crs = "EPSG:5070")
#'   terra::values(r) <- stats::rnorm(terra::ncell(r), 70, 6)
#'   names(r) <- "WRI_score"
#'   wri_plot_distribution(r, show_west = FALSE)
#' }
#' @family visualization
#' @export
wri_plot_distribution <- function(x, by = NULL, bins = 30, show_west = TRUE,
                                  max_cells = 5e5, title = NULL,
                                  subtitle = NULL) {
  .wri_check_flag(show_west, "show_west")
  .wri_check_max_cells(max_cells)
  if (!is.numeric(bins) || length(bins) != 1L || is.na(bins) || bins < 2) {
    stop("`bins` must be a single number >= 2.", call. = FALSE)
  }
  vals <- .wri_distribution_values(x, by = by, max_cells = max_cells)
  if (!nrow(vals)) stop("`x` has no finite values to plot.", call. = FALSE)
  ids <- unique(vals$layer)
  groups <- unique(vals$group)
  known <- .wri_viz_is_layer(ids)
  tops <- stats::setNames(ifelse(known, vapply(ids, function(i) {
    .wri_value_range(i)[[2]]
  }, numeric(1)), NA_real_), ids)
  labs <- stats::setNames(.wri_viz_label(ids, short = TRUE), ids)

  # Histogram bins per layer (shared by all groups of that layer), coloured
  # like a wri_map(): position within the layer's 2-98% range.
  bars <- list()
  marks <- list()
  for (id in ids) {
    v_all <- vals$value[vals$layer == id]
    if (known[id == ids]) v_all <- .wri_clamp(v_all, c(0, tops[[id]]))
    br <- pretty(range(v_all), n = bins)
    if (length(br) < 2L) br <- range(v_all) + c(-0.5, 0.5)
    q <- stats::quantile(v_all, c(0.02, 0.98), names = FALSE)
    if (q[2] <= q[1]) q <- range(br)
    west <- if (isTRUE(show_west) && known[id == ids]) {
      .wri_viz_west_median(id)
    } else NA_real_
    for (g in groups) {
      v <- vals$value[vals$layer == id & vals$group == g]
      if (!length(v)) next
      if (known[id == ids]) v <- .wri_clamp(v, c(0, tops[[id]]))
      h <- graphics::hist(v, breaks = br, plot = FALSE, right = FALSE,
                          include.lowest = TRUE)
      mids <- h$mids
      bars[[length(bars) + 1L]] <- data.frame(
        layer = id, group = g,
        xmin = br[-length(br)], xmax = br[-1],
        share = h$counts / length(v) * 100,
        fill = pmin(pmax((mids - q[1]) / (q[2] - q[1]), 0), 1)
      )
      marks[[length(marks) + 1L]] <- data.frame(
        layer = id, group = g, median = stats::median(v), west = west,
        top = max(h$counts / length(v) * 100), span = diff(range(br)),
        scale_max = if (is.na(tops[[id]])) NA_real_ else tops[[id]]
      )
    }
  }
  bars <- do.call(rbind, bars)
  marks <- do.call(rbind, marks)
  panel_lab <- function(z) {
    if (length(ids) > 1L && length(groups) > 1L) labs[z$layer] else
      if (length(ids) > 1L) labs[z$layer] else z$group
  }
  bars$panel <- factor(panel_lab(bars), levels = unique(panel_lab(bars)))
  marks$panel <- factor(panel_lab(marks), levels = levels(bars$panel))
  bars$group <- factor(bars$group, levels = groups)
  marks$group <- factor(marks$group, levels = groups)

  # Median / West labels: each goes on the side of its line with more room
  # in its panel (lines in the left half get labels on the right), at two
  # different heights above the bars, so they never run into the y-axis
  # text or into each other.
  fmt <- function(v, m) vapply(seq_along(v), function(i) {
    .wri_num(v[i], scale_max = if (is.na(m[i])) NULL else m[i])
  }, character(1))
  x_rng <- lapply(ids, function(id) {
    z <- marks[marks$layer == id, , drop = FALSE]
    range(c(bars$xmin[bars$layer == id], bars$xmax[bars$layer == id],
            z$median, z$west), na.rm = TRUE)
  })
  names(x_rng) <- ids
  pos_frac <- function(x, layer) {
    lo <- vapply(layer, function(l) x_rng[[l]][1], numeric(1))
    hi <- vapply(layer, function(l) x_rng[[l]][2], numeric(1))
    (x - lo) / pmax(hi - lo, 1e-12)
  }
  lab_m <- paste0("Median ", fmt(marks$median, marks$scale_max))
  lab_w <- paste0("West ", fmt(marks$west, marks$scale_max))
  # rough label width as a share of the panel width (panels get narrower
  # with more columns)
  n_col <- if (length(ids) > 1L && length(groups) > 1L) length(ids) else
    if (length(ids) > 1L) ceiling(sqrt(length(ids))) else 1
  side <- .wri_line_label_sides(
    pos_frac(marks$median, marks$layer), pos_frac(marks$west, marks$layer),
    nchar(lab_m) * 0.0095 * n_col, nchar(lab_w) * 0.0095 * n_col
  )
  lab_med <- data.frame(
    panel = marks$panel, group = marks$group,
    x = marks$median, y = marks$top * 1.2, label = lab_m,
    hjust = ifelse(side$median_right, -0.08, 1.08)
  )
  has_w <- !is.na(marks$west)
  lab_west <- data.frame(
    panel = marks$panel, group = marks$group,
    x = marks$west, y = marks$top * 1.07, label = lab_w,
    hjust = ifelse(side$west_right, -0.08, 1.08)
  )[has_w, , drop = FALSE]

  p <- ggplot2::ggplot(bars) +
    ggplot2::geom_rect(
      ggplot2::aes(xmin = xmin, xmax = xmax, ymin = 0, ymax = share,
                   fill = fill),
      colour = .wri_ink$surface, linewidth = 0.25
    ) +
    scale_fill_wri_c(limits = c(0, 1), guide = "none") +
    ggplot2::geom_vline(data = marks, ggplot2::aes(xintercept = median),
                        colour = .wri_ink$text, linewidth = 0.5)
  if (nrow(lab_west)) {
    p <- p + ggplot2::geom_vline(
      data = marks[!is.na(marks$west), , drop = FALSE],
      ggplot2::aes(xintercept = west), colour = .wri_ink$muted,
      linewidth = 0.5
    )
  }
  # Surface-coloured chips behind the labels: where a label has to cross
  # the other line, the line is interrupted instead of the digits.
  chips <- rbind(lab_med, lab_west)
  chips$w <- c(side$w_median, side$w_west[has_w]) *
    vapply(c(marks$layer, marks$layer[has_w]),
           function(l) diff(x_rng[[l]]), numeric(1))
  # (starting just clear of the label's own line, so that line stays whole)
  chips$xmin <- ifelse(chips$hjust < 0.5, chips$x + 0.06 * chips$w,
                       chips$x - 1.08 * chips$w)
  chips$xmax <- ifelse(chips$hjust < 0.5, chips$x + 1.08 * chips$w,
                       chips$x - 0.06 * chips$w)
  chips$top <- c(marks$top, marks$top[has_w])
  p <- p + ggplot2::geom_rect(
    data = chips,
    ggplot2::aes(xmin = xmin, xmax = xmax, ymin = y - 0.05 * top,
                 ymax = y + 0.05 * top),
    fill = .wri_ink$surface, colour = NA, inherit.aes = FALSE
  )
  if (nrow(lab_west)) {
    p <- p + ggplot2::geom_text(
      data = lab_west, ggplot2::aes(x = x, y = y, label = label,
                                    hjust = hjust),
      size = 2.9, colour = .wri_ink$muted
    )
  }
  p <- p + ggplot2::geom_text(
    data = lab_med, ggplot2::aes(x = x, y = y, label = label, hjust = hjust),
    size = 2.9, colour = .wri_ink$text, fontface = "bold"
  ) +
    ggplot2::scale_y_continuous(
      expand = ggplot2::expansion(mult = c(0, 0.3)),
      labels = function(b) paste0(format(b, trim = TRUE,
                                         drop0trailing = TRUE), "%")
    ) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = 0.02)) +
    ggplot2::coord_cartesian(clip = "off") +
    theme_wri() +
    ggplot2::theme(panel.grid.major.x = ggplot2::element_blank())

  multi <- length(ids) > 1L || length(groups) > 1L
  if (length(ids) > 1L && length(groups) > 1L) {
    p <- p + ggplot2::facet_grid(ggplot2::vars(group), ggplot2::vars(panel),
                                 scales = "free")
  } else if (length(ids) > 1L) {
    p <- p + ggplot2::facet_wrap(ggplot2::vars(panel), scales = "free")
  } else if (length(groups) > 1L) {
    p <- p + ggplot2::facet_wrap(ggplot2::vars(panel), ncol = 1,
                                 scales = "free_y")
  }
  x_title <- if (length(ids) == 1L) {
    if (known[1]) paste0(labs[[1]], " (", .wri_range_phrase(ids), ")") else
      labs[[1]]
  } else "Value"
  if (is.null(title)) {
    title <- if (!multi) {
      paste0(.wri_viz_label(ids), ": half of the area is below ",
             fmt(marks$median[1], marks$scale_max[1]))
    } else if (length(ids) > 1L) {
      paste0("How ", length(ids), " layers are distributed")
    } else {
      paste0(.wri_viz_label(ids), " across ", length(groups), " places")
    }
  }
  if (is.null(subtitle)) {
    subtitle <- paste0("Bars: share of the area in each value range; ",
                       "dark line: median",
                       if (nrow(lab_west)) "; gray line: West-wide median"
                       else "", ".")
  }
  p + ggplot2::labs(
    title = .wri_na_null(title), subtitle = .wri_wrap(subtitle),
    x = x_title, y = "Share of area",
    caption = .wri_caption(ids[known])
  )
}

#' Sides for the "Median" / "West" labels of a histogram panel
#'
#' Each label goes on the side of its line with more room (position `f*` as
#' a 0-1 share of the panel's x-range). If that would make it run across
#' the other line, it flips to the outer side when that side has room.
#' @param fm,fw Positions of the median and West lines (fw may be NA).
#' @param wm,ww Label widths as a share of the panel width.
#' @return list(median_right, west_right) of logical vectors.
#' @keywords internal
#' @noRd
.wri_line_label_sides <- function(fm, fw, wm, ww, gap = 0.03) {
  room_right <- function(f) 1 - f
  pick <- function(f, w, other) {
    right <- f < 0.5
    crosses <- !is.na(other) & ifelse(right, other > f & other - f < w + gap,
                                      other < f & f - other < w + gap)
    alt_room <- ifelse(right, f, room_right(f))
    flip <- crosses & alt_room >= w + gap
    ifelse(flip, !right, right)
  }
  list(median_right = pick(fm, wm, fw), west_right = pick(fw, ww, fm),
       w_median = wm, w_west = ww)
}

#' Long table (layer, group, value) of values for distribution plots
#' @keywords internal
#' @noRd
.wri_distribution_values <- function(x, by = NULL, max_cells = 5e5) {
  if (is.numeric(x) && !inherits(x, "SpatRaster")) {
    if (!is.null(by)) {
      stop("`by` needs `x` to be a SpatRaster.", call. = FALSE)
    }
    v <- as.numeric(x)
    v <- v[is.finite(v)]
    return(data.frame(layer = rep("Value", length(v)),
                      group = rep("All", length(v)), value = v,
                      stringsAsFactors = FALSE))
  }
  if (!inherits(x, "SpatRaster")) {
    stop("`x` must be a SpatRaster (e.g. from wri_get()) or a numeric ",
         "vector, not ", class(x)[1], ".", call. = FALSE)
  }
  if (is.null(by)) {
    # sample (not average) big rasters: averaging would narrow the histogram
    df <- .wri_raster_df(x, max_cells = max_cells * terra::nlyr(x),
                         shrink = "sample")
    df <- df[is.finite(df$value), , drop = FALSE] # drop NA grid anchors
    return(data.frame(layer = df$layer, group = rep("All", nrow(df)),
                      value = df$value, stringsAsFactors = FALSE))
  }
  v <- .wri_viz_aoi(by)
  if (!inherits(v, "SpatVector") || !nrow(v)) {
    stop("`by` must be polygons (SpatVector, sf) or place names.",
         call. = FALSE)
  }
  v <- terra::project(v, terra::crs(x))
  nms <- if ("name" %in% names(v)) as.character(v$name) else
    paste("Area", seq_len(nrow(v)))
  nms[is.na(nms)] <- paste("Area", which(is.na(nms)))
  nms <- make.unique(nms, sep = " ")
  ex <- terra::extract(.wri_shrink(x, max_cells, method = "sample"), v,
                       ID = TRUE)
  out <- lapply(names(x), function(id) {
    val <- ex[[id]]
    ok <- is.finite(val)
    data.frame(layer = rep(id, sum(ok)), group = nms[ex$ID[ok]],
               value = val[ok], stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, out)
  # keep place order as given
  out[order(match(out$group, nms)), , drop = FALSE]
}

#' Plot a correlation matrix as a lower-triangle heatmap
#'
#' Shows how strongly WRI layers move together: blue = high together, red =
#' one is high where the other is low, gray = unrelated. Coefficients are
#' printed in each tile (for up to 14 layers).
#'
#' @param x A `wri_correlation` from [wri_correlation()], a numeric
#'   correlation matrix, or a multi-layer `SpatRaster` (correlations are
#'   computed on a sample of cells).
#' @param method Correlation method when `x` is a raster: `"spearman"`
#'   (default), `"pearson"` or `"kendall"`.
#' @param sample Number of cells sampled when `x` is a raster.
#' @param title,subtitle Title / subtitle (`NULL` = automatic, `NA` = none).
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   m <- stats::cor(datasets::mtcars[, 1:5], method = "spearman")
#'   wri_plot_correlation(m, subtitle = NA)
#' }
#' @family visualization
#' @export
wri_plot_correlation <- function(x, method = c("spearman", "pearson",
                                               "kendall"),
                                 sample = 1e5, title = NULL,
                                 subtitle = NULL) {
  method <- match.arg(method)
  if (inherits(x, "SpatRaster")) {
    if (terra::nlyr(x) < 2L) {
      stop("Correlations need at least two layers.", call. = FALSE)
    }
    x <- .wri_viz_correlation(x, method = method, sample = sample)
  }
  if (is.data.frame(x)) x <- as.matrix(x)
  m_method <- attr(x, "method") %||% method
  m_n <- attr(x, "n")
  if (!is.matrix(x) || !is.numeric(x) || nrow(x) != ncol(x) ||
      nrow(x) < 2L) {
    stop("`x` must be a square correlation matrix with at least two ",
         "layers (e.g. from wri_correlation()), or a multi-layer ",
         "SpatRaster.", call. = FALSE)
  }
  m <- matrix(as.numeric(x), nrow(x), dimnames = dimnames(x))
  if (any(abs(m) > 1 + 1e-8, na.rm = TRUE)) {
    stop("`x` has values outside -1..1; it does not look like a ",
         "correlation matrix.", call. = FALSE)
  }
  ids <- rownames(m) %||% colnames(m) %||% paste0("V", seq_len(nrow(m)))
  labs <- make.unique(.wri_viz_label(ids, short = TRUE), sep = " ")
  n <- length(ids)
  ij <- which(lower.tri(m), arr.ind = TRUE)
  d <- data.frame(var1 = factor(labs[ij[, 1]], levels = rev(labs[-1])),
                  var2 = factor(labs[ij[, 2]], levels = labs[-n]),
                  value = m[ij])
  hex <- .wri_value_colour(d$value, .wri_colors$diverging, c(-1, 1))
  d$text_col <- .wri_text_on(hex)
  d$label <- ifelse(is.na(d$value), "",
                    sub("^(-?)0\\.", "\\1.", sprintf("%.2f", d$value)))
  txt <- if (n <= 8L) 3.2 else if (n <= 14L) 2.5 else 0

  p <- ggplot2::ggplot(d, ggplot2::aes(var2, var1)) +
    ggplot2::geom_tile(ggplot2::aes(fill = value), width = 0.95,
                       height = 0.95)
  if (txt > 0) {
    p <- p + ggplot2::geom_text(ggplot2::aes(label = label,
                                             colour = text_col), size = txt)
  }
  meth <- tools::toTitleCase(m_method)
  if (is.null(title)) title <- "How the layers move together"
  if (is.null(subtitle)) {
    subtitle <- paste0(
      meth, " correlation",
      if (!is.null(m_n)) paste0(" across ", format(m_n, big.mark = ",",
                                                   scientific = FALSE),
                                " cells"),
      ".\nBlue: high together; red: one is high where the other is low."
    )
  }
  p +
    scale_fill_wri_diverging(
      limits = c(-1, 1), breaks = c(-1, -0.5, 0, 0.5, 1),
      name = paste0(meth, " correlation"), guide = .wri_colourbar()
    ) +
    ggplot2::scale_colour_identity() +
    ggplot2::coord_equal() +
    theme_wri() +
    ggplot2::theme(
      panel.grid.major = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(angle = 40, hjust = 1, vjust = 1,
                                          colour = .wri_ink$text),
      axis.text.y = ggplot2::element_text(colour = .wri_ink$text),
      legend.position = "bottom",
      legend.justification = "left",
      legend.key.width = ggplot2::unit(36, "pt"),
      legend.key.height = ggplot2::unit(7, "pt")
    ) +
    ggplot2::labs(title = .wri_na_null(title),
                  subtitle = .wri_wrap(subtitle), x = NULL, y = NULL,
                  caption = .wri_caption(ids[.wri_viz_is_layer(ids)]))
}

#' Correlation matrix of raster layers (module D, with a local fallback)
#' @keywords internal
#' @noRd
.wri_viz_correlation <- function(x, method = "spearman", sample = 1e5) {
  fun <- get0("wri_correlation", envir = environment(.wri_viz_correlation),
              mode = "function")
  if (!is.null(fun)) return(fun(x, method = method, sample = sample))
  size <- min(sample, terra::ncell(x))
  s <- terra::spatSample(x, size = size, method = "regular", na.rm = FALSE)
  s <- as.matrix(s)
  m <- stats::cor(s, use = "pairwise.complete.obs", method = method)
  attr(m, "method") <- method
  attr(m, "n") <- sum(stats::complete.cases(s))
  m
}

#' The structure of the Wildfire Resilience Index (sunburst)
#'
#' A sunburst of the index: the inner ring holds the 8 domains (in their
#' identity colours), the middle ring their status / resistance / recovery
#' components, and the outer ring the individual indicators. Ring widths
#' are proportional to the number of indicators.
#'
#' @param layers Optional layer table to draw (e.g. `wri_layers(domain =
#'   c("water", "species"))`); default = the whole catalog. Needs columns
#'   `id`, `level`, `domain`, `dimension` (and optionally `subdomain`,
#'   `short_label`, `indicator`, `experimental`).
#' @param labels Which labels to draw: `"all"` (domains, components and
#'   indicators), `"domains"` or `"none"`.
#' @param title,subtitle Title / subtitle (`NULL` = automatic, `NA` = none).
#'
#' @return A ggplot object.
#'
#' @examples
#' \donttest{
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   wri_plot_structure()
#' }
#' }
#' @family visualization
#' @export
wri_plot_structure <- function(layers = NULL,
                               labels = c("all", "domains", "none"),
                               title = NULL, subtitle = NULL) {
  labels <- match.arg(labels)
  tab <- layers %||% .wri_catalog()
  s <- .wri_structure_data(tab)
  blocks <- s$blocks
  total <- s$total

  # Radii of the rings (polar y)
  r_dom <- c(1.1, 2.55)
  r_dim <- c(2.6, 3.15)
  r_ind <- c(3.2, 3.7)
  rect <- rbind(
    data.frame(xmin = s$dom$start, xmax = s$dom$end, ymin = r_dom[1],
               ymax = r_dom[2], fill = s$dom$fill),
    data.frame(xmin = blocks$start, xmax = blocks$end, ymin = r_dim[1],
               ymax = r_dim[2], fill = blocks$fill),
    if (nrow(s$ind)) data.frame(xmin = s$ind$start, xmax = s$ind$end,
                                ymin = r_ind[1], ymax = r_ind[2],
                                fill = s$ind$fill)
  )

  p <- ggplot2::ggplot() +
    ggplot2::geom_rect(
      data = rect,
      ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax,
                   fill = fill),
      colour = .wri_ink$surface, linewidth = 0.35
    ) +
    ggplot2::scale_fill_identity() +
    ggplot2::annotate("text", x = 0, y = 0, label = "WRI",
                      fontface = "bold", size = 6, colour = .wri_ink$text)

  radial <- function(mid, r, hjust_out) {
    # text angle for a radial label at fraction `mid` of the circle
    a <- 90 - 360 * (mid / total)
    flip <- a < -90
    data.frame(x = mid, y = r, angle = ifelse(flip, a + 180, a),
               hjust = ifelse(flip, 1 - hjust_out, hjust_out))
  }
  if (labels != "none") {
    dl <- radial((s$dom$start + s$dom$end) / 2, mean(r_dom), 0.5)
    dl$label <- s$dom$label
    dl$colour <- .wri_text_on(s$dom$fill)
    p <- p + ggplot2::geom_text(
      data = dl, ggplot2::aes(x = x, y = y, label = label, angle = angle,
                              colour = colour),
      size = 2.7, fontface = "bold", lineheight = 0.85
    )
  }
  if (labels == "all") {
    # Component labels run along the ring (tangential) and are drawn only
    # where the arc is long enough for the text.
    arc <- (blocks$end - blocks$start) / total * 2 * pi * mean(r_dim)
    wide <- arc >= 0.075 * nchar(blocks$short) + 0.1
    if (any(wide)) {
      bl <- radial(((blocks$start + blocks$end) / 2)[wide], mean(r_dim), 0.5)
      bl$angle <- .wri_tangential(((blocks$start + blocks$end) / 2)[wide],
                                  total)
      bl$label <- blocks$short[wide]
      p <- p + ggplot2::geom_text(
        data = bl, ggplot2::aes(x = x, y = y, label = label, angle = angle),
        size = 2, colour = .wri_ink$text
      )
    }
    if (nrow(s$ind)) {
      il <- radial((s$ind$start + s$ind$end) / 2, r_ind[2] + 0.08, 0)
      il$label <- s$ind$label
      p <- p + ggplot2::geom_text(
        data = il, ggplot2::aes(x = x, y = y, label = label, angle = angle,
                                hjust = hjust),
        size = 2.4, colour = .wri_ink$muted
      )
    }
  }
  n_dom <- nrow(s$dom)
  n_ind <- nrow(s$ind)
  if (is.null(title)) title <- "How the Wildfire Resilience Index is built"
  if (is.null(subtitle)) {
    subtitle <- paste0(
      n_dom, " domains, ", nrow(blocks), " status / resistance / recovery ",
      "components and ", n_ind, " indicators.\n",
      "Resilience combines resistance and recovery; a domain score is the ",
      "mean of status and resilience (\u00d7 100), or resilience alone ",
      "for communities, infrastructure and iconic places."
    )
  }
  p +
    ggplot2::scale_colour_identity() +
    ggplot2::coord_polar(theta = "x", clip = "off") +
    ggplot2::scale_x_continuous(limits = c(0, total), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, if (labels == "all") 5.2 else
      3.9), expand = c(0, 0)) +
    theme_wri(map = TRUE) +
    ggplot2::theme(legend.position = "none") +
    ggplot2::labs(title = .wri_na_null(title),
                  subtitle = .wri_na_null(subtitle),
                  caption = .wri_caption(NULL, extra = paste0(
                    "Inner ring: domains; middle: components (status, ",
                    "resistance, recovery); outer: indicators.")))
}

#' Build ring geometry for wri_plot_structure()
#'
#' Units along the circle = number of indicators per component (at least 1,
#' so components without indicator layers, e.g. natural habitats, still
#' show).
#' @keywords internal
#' @noRd
.wri_structure_data <- function(tab) {
  if (!is.data.frame(tab) || !all(c("id", "level", "domain", "dimension") %in%
                                  names(tab))) {
    stop("`layers` must be a layer table with columns id, level, domain ",
         "and dimension (e.g. from wri_layers()).", call. = FALSE)
  }
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  if ("experimental" %in% names(tab)) {
    tab <- tab[!(tab$experimental %in% TRUE), , drop = FALSE]
  }
  sub <- if ("subdomain" %in% names(tab)) as.character(tab$subdomain) else
    rep(NA_character_, nrow(tab))
  dom <- as.character(tab$domain)
  dim <- as.character(tab$dimension)
  comps <- c("status", "resistance", "recovery")
  lvl <- as.character(tab$level)
  keep <- !is.na(dom) & dom %in% .wri_domain_ids & dim %in% comps &
    lvl %in% c("indicator", "dimension")
  t2 <- data.frame(id = as.character(tab$id), level = lvl, domain = dom,
                   sub = ifelse(is.na(sub), "", sub), dimension = dim,
                   stringsAsFactors = FALSE)[keep, , drop = FALSE]
  if (!nrow(t2)) {
    stop("No domains with status / resistance / recovery layers to draw.",
         call. = FALSE)
  }

  # component blocks in WRI order
  t2$o_dom <- match(t2$domain, .wri_domain_ids)
  t2$o_sub <- match(t2$sub, c("", names(.wri_subdomain_labels)))
  t2$o_dim <- match(t2$dimension, comps)
  t2 <- t2[order(t2$o_dom, t2$o_sub, t2$o_dim, t2$id), , drop = FALSE]
  bkey <- paste(t2$domain, t2$sub, t2$dimension, sep = "|")
  ukeys <- unique(bkey)
  blocks <- do.call(rbind, lapply(ukeys, function(k) {
    z <- t2[bkey == k, , drop = FALSE]
    n_ind <- sum(z$level == "indicator")
    data.frame(key = k, domain = z$domain[1], sub = z$sub[1],
               dimension = z$dimension[1], units = max(1L, n_ind),
               stringsAsFactors = FALSE)
  }))
  blocks$end <- cumsum(blocks$units)
  blocks$start <- blocks$end - blocks$units
  tint <- c(status = 0.3, resistance = 0.45, recovery = 0.6)
  base <- .wri_domain_colour(blocks$domain)
  blocks$fill <- vapply(seq_len(nrow(blocks)), function(i) {
    .wri_mix(base[i], tint[[blocks$dimension[i]]])
  }, character(1))
  sub_tag <- ifelse(blocks$sub == "", "",
                    paste0(sub("^iconic_", "", blocks$sub), " "))
  blocks$short <- paste0(sub_tag, blocks$dimension)

  ind <- t2[t2$level == "indicator", , drop = FALSE]
  ikey <- paste(ind$domain, ind$sub, ind$dimension, sep = "|")
  if (nrow(ind)) {
    pos <- unlist(lapply(split(seq_len(nrow(ind)), factor(ikey,
                                                         levels = ukeys)),
                         function(ix) seq_along(ix)))
    ord <- unlist(split(seq_len(nrow(ind)), factor(ikey, levels = ukeys)))
    ind <- ind[ord, , drop = FALSE]
    ikey <- ikey[ord]
    b <- match(ikey, blocks$key)
    ind$start <- blocks$start[b] + pos - 1
    ind$end <- ind$start + 1
    ind$fill <- .wri_mix(.wri_domain_colour(ind$domain), 0.75)
    # concise names from the id (dictionary short labels repeat the domain)
    lab <- .wri_indicator_name(ind$id, ind$domain, ind$sub, ind$dimension)
    ind$label <- .wri_truncate(lab, 26)
  } else {
    ind <- data.frame(start = numeric(), end = numeric(), fill = character(),
                      label = character())
  }

  doms <- unique(blocks$domain)
  dom_df <- data.frame(
    domain = doms,
    start = vapply(doms, function(d) min(blocks$start[blocks$domain == d]),
                   numeric(1)),
    end = vapply(doms, function(d) max(blocks$end[blocks$domain == d]),
                 numeric(1)),
    fill = .wri_domain_colour(doms),
    label = vapply(unname(.wri_domain_labels[doms]), function(z) {
      paste(strwrap(z, width = 9), collapse = "\n")
    }, character(1), USE.NAMES = FALSE),
    stringsAsFactors = FALSE
  )
  list(blocks = blocks, ind = ind, dom = dom_df, total = max(blocks$end))
}

#' Text angle that follows a polar ring (readable, never upside down)
#' @keywords internal
#' @noRd
.wri_tangential <- function(mid, total) {
  a <- -360 * (mid / total) # 0 at 12 o'clock, clockwise
  a <- ((a + 180) %% 360) - 180
  ifelse(a < -90 | a > 90, a + 180, a)
}

#' Short indicator name from its id (strip domain/subdomain/dimension)
#' @keywords internal
#' @noRd
.wri_indicator_name <- function(id, domain, sub, dimension) {
  pre <- paste0(domain, "_", ifelse(nzchar(sub), paste0(sub, "_"), ""))
  rest <- substring(id, nchar(pre) + 1L)
  strip_dim <- function(r, d) {
    sub(paste0("_", d, "$"), "", sub(paste0("^", d, "_"), "", r))
  }
  rest <- mapply(strip_dim, rest, dimension, USE.NAMES = FALSE)
  rest <- sub("^sense_of_place_", "", rest)
  out <- gsub("_", " ", rest)
  out[!nzchar(out)] <- id[!nzchar(out)]
  out
}

#' Truncate labels with an ellipsis
#' @keywords internal
#' @noRd
.wri_truncate <- function(x, width) {
  long <- !is.na(x) & nchar(x) > width
  x[long] <- paste0(substr(x[long], 1, width - 3), "...")
  x
}

# -----------------------------------------------------------------------------
# Profile helpers
# -----------------------------------------------------------------------------

#' Normalise a profile / comparison data frame for plotting
#'
#' Adds: place, is_wri, row_label, dim_label (ordered factor), colour,
#' order (fixed WRI order), west; puts 0-1 dimensions on 0-100 (attribute
#' column "scaled" = TRUE on rows where that happened).
#' @keywords internal
#' @noRd
.wri_profile_prep <- function(p, arg = "profile") {
  if (!is.data.frame(p)) {
    stop("`", arg, "` must come from wri_profile() / wri_compare(), or be ",
         "a data frame with columns domain, dimension and mean.",
         call. = FALSE)
  }
  d <- p
  class(d) <- "data.frame"
  # wri_profile() / wri_compare() output stores every value on 0-100 already
  # (0-1 layers x `scale`), whether still classed or passed through
  # as.data.frame() / write.csv(). Bring it back to native units here so 0-1
  # rows are not scaled twice; the plot() methods hand over native units
  # with `scale` set to 1. A frame the user already divided by `scale` (as
  # the wri_profile() docs suggest) keeps scale = 100 on its 0-1 rows, so
  # only divide when those rows still hold 0-100 values: a 0-1 layer in
  # native units cannot exceed about 1, even with coarse-read overshoot.
  vcols <- intersect(c("mean", "median", "q25", "q75", "west_median"),
                     names(d))
  vcols <- vcols[vapply(d[vcols], is.numeric, logical(1))]
  if ("scale" %in% names(d) && is.numeric(d$scale) && length(vcols)) {
    s <- d$scale
    s[is.na(s) | s == 0] <- 1
    sc <- s != 1
    on_100 <- any(sc) &&
      any(abs(unlist(d[sc, vcols, drop = FALSE])) > 1.5, na.rm = TRUE)
    if (on_100) {
      for (col in vcols) d[[col]] <- d[[col]] / s
    }
  }
  miss <- setdiff(c("domain", "dimension", "mean"), names(d))
  if (length(miss)) {
    stop("`", arg, "` is missing column(s): ", paste(miss, collapse = ", "),
         ". Create it with wri_profile().", call. = FALSE)
  }
  if (!nrow(d)) stop("`", arg, "` has no rows.", call. = FALSE)
  # an all-NA column reads in as logical
  if (is.logical(d$mean) && all(is.na(d$mean))) d$mean <- as.numeric(d$mean)
  if (!is.numeric(d$mean)) {
    stop("Column `mean` of `", arg, "` must be numeric.", call. = FALSE)
  }
  d$domain <- as.character(d$domain)
  d$dimension <- as.character(d$dimension)
  d$place <- if ("place" %in% names(d)) as.character(d$place) else
    rep("This area", nrow(d))
  d$place[is.na(d$place) | !nzchar(d$place)] <- "This area"
  id <- if ("id" %in% names(d)) as.character(d$id) else
    rep(NA_character_, nrow(d))
  d$is_wri <- tolower(d$domain) %in% c("wri", "index", "wri_score") |
    (!is.na(id) & id == "WRI_score")
  d$dimension[d$is_wri & (is.na(d$dimension) | d$dimension %in%
                            c("index", "wri", ""))] <- "domain_score"
  d$west <- if ("west_median" %in% names(d)) as.numeric(d$west_median) else
    rep(NA_real_, nrow(d))

  # 0-1 rows -> 0-100 so every dimension shares one axis
  top <- rep(NA_real_, nrow(d))
  has_id <- !is.na(id)
  if (any(has_id)) {
    rr <- .wri_value_range(id[has_id])
    top[has_id] <- if (is.matrix(rr)) rr[, 2] else rr[[2]]
  }
  top[is.na(top)] <- ifelse(d$is_wri[is.na(top)] |
                              d$dimension[is.na(top)] == "domain_score",
                            100, 1)
  s1 <- top == 1
  for (col in intersect(c("mean", "median", "q25", "q75"), names(d))) {
    d[[col]][s1] <- d[[col]][s1] * 100
  }
  d$west[s1] <- d$west[s1] * 100
  d$scaled <- s1

  # Row labels: domain label (or sub-domain label when a domain has several
  # rows per dimension, e.g. iconic places / iconic species).
  lab <- if ("domain_label" %in% names(d)) as.character(d$domain_label) else
    rep(NA_character_, nrow(d))
  auto <- unname(c(.wri_domain_labels, .wri_subdomain_labels)[d$domain])
  lab[is.na(lab) | !nzchar(lab)] <- auto[is.na(lab) | !nzchar(lab)]
  lab[is.na(lab)] <- d$domain[is.na(lab)]
  lab[d$is_wri] <- "WRI score"
  dup <- duplicated(paste(d$place, d$dimension, lab)) |
    duplicated(paste(d$place, d$dimension, lab), fromLast = TRUE)
  if (any(dup & has_id)) {
    fix <- dup & has_id
    lab[fix] <- .wri_viz_label(id[fix], short = TRUE)
  }
  d$row_label <- lab

  dims <- names(.wri_dimension_labels)
  dl <- ifelse(d$dimension %in% dims, .wri_dimension_labels[d$dimension],
               d$dimension)
  extra <- setdiff(unique(dl), .wri_dimension_labels)
  d$dim_label <- factor(dl, levels = c(unname(.wri_dimension_labels), extra))
  d$colour <- .wri_domain_colour(d$domain)
  d$colour[is.na(d$colour)] <- .wri_ink$muted
  dom_key <- ifelse(d$domain %in% names(.wri_subdomain_labels),
                    "sense_of_place", d$domain)
  d$order <- ifelse(d$is_wri, 0L, match(dom_key, .wri_domain_ids))
  d$order[is.na(d$order)] <- 99L
  d
}

#' Vertical offsets (in rows) that dodge k places inside one row
#'
#' First place on top, matching the legend order; fixed spacing so a
#' reader can learn the order once.
#' @keywords internal
#' @noRd
.wri_dodge_offsets <- function(k, step = 0.25) {
  if (k <= 1L) return(0)
  rev(seq_len(k) - (k + 1) / 2) * step
}

#' Where to put the value label of each lollipop
#'
#' Labels go on the side of the dot away from the stem, unless that side
#' has no room inside the axis (values in the top or bottom ~15-20% of the
#' axis, depending on panel width); then they go to the other side - over
#' the stem when it is long enough to hold the label, otherwise past the
#' stem's far end. Widths are estimates in data units.
#' @param mean,from Dot position and stem start (NA = no stem).
#' @param label Label text.
#' @param lims Axis limits.
#' @param nf Number of side-by-side panels (narrower panels = wider text
#'   in data units).
#' @param off Gap unit in data units.
#' @return data.frame(lab_x, hjust, lab_w, over_stem).
#' @keywords internal
#' @noRd
.wri_lollipop_labels <- function(mean, from, label, lims, nf = 1, off = NULL) {
  span <- lims[2] - lims[1]
  if (is.null(off)) off <- 0.018 * span * max(1, 0.75 * nf)
  gap <- off * 1.4
  # one digit at size 3.1 is ~1.3% of a full-width panel
  lab_w <- nchar(label) * 0.013 * span * max(1, 0.8 * nf)
  slack <- 0.04 * span
  has_stem <- !is.na(from) & from != mean
  stem_right <- has_stem & from > mean
  stem_left <- has_stem & from < mean
  fits_right <- mean + gap + lab_w <= lims[2] + slack
  fits_left <- mean - gap - lab_w >= lims[1] - slack
  # preferred side: away from the stem (right when there is none)
  right <- ifelse(stem_right, !fits_left & fits_right,
                  fits_right | !fits_left)
  # if neither side fits, take the side with more room
  neither <- !fits_left & !fits_right
  right[neither] <- (lims[2] - mean[neither]) >= (mean[neither] - lims[1])
  crosses <- (right & stem_right) | (!right & stem_left)
  stem_len <- ifelse(has_stem, abs(from - mean), 0)
  # a stem too short to hold the label: put it past the stem's far end
  # (if that still fits), else over the stem
  short <- stem_len < gap * 1.5 + lab_w
  past <- crosses & short &
    ifelse(right, pmax(mean, from, na.rm = TRUE) + gap + lab_w <=
             lims[2] + slack,
           pmin(mean, from, na.rm = TRUE) - gap - lab_w >= lims[1] - slack)
  past[is.na(past)] <- FALSE
  anchor <- ifelse(past, ifelse(right, pmax(mean, from, na.rm = TRUE),
                                pmin(mean, from, na.rm = TRUE)), mean)
  data.frame(
    lab_x = ifelse(right, anchor + gap, anchor - gap),
    hjust = ifelse(right, 0, 1),
    lab_w = lab_w,
    over_stem = crosses & !past
  )
}

#' Axis expansion (mult, left/right) that keeps text labels inside a panel
#' @keywords internal
#' @noRd
.wri_label_expansion <- function(lab_x, hjust, lab_w, lims, base = 0.04,
                                 cap = 0.35) {
  span <- lims[2] - lims[1]
  lo <- ifelse(hjust == 1, lab_x - lab_w, lab_x)
  hi <- ifelse(hjust == 0, lab_x + lab_w, lab_x)
  left <- max(base, (lims[1] - min(lo, na.rm = TRUE)) / span + 0.01)
  right <- max(base, (max(hi, na.rm = TRUE) - lims[2]) / span + 0.01)
  c(min(left, cap), min(right, cap))
}

#' x-axis title for score charts
#' @keywords internal
#' @noRd
.wri_score_axis <- function(scaled) {
  if (isTRUE(scaled)) {
    "Score (0\u2013100; 0\u20131 dimensions shown \u00d7 100)"
  } else "Score (0\u2013100)"
}

#' NA -> NULL for optional titles
#' @keywords internal
#' @noRd
.wri_na_null <- function(x) {
  if (is.null(x) || (length(x) == 1L && is.na(x))) NULL else x
}
