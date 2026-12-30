# =============================================================================
# Static maps: wri_map(), wri_map_grid(), wri_map_domains(),
# wri_map_bivariate() and the raster/vector -> data.frame helpers they share.
#
# All maps are drawn in the data's own CRS (EPSG:5070 for WRI layers) with
# geom_raster + geom_path and coord_equal(expand = FALSE); no sf needed.
# =============================================================================

#' Map a WRI layer
#'
#' Draws a publication-ready map of one WRI layer in one call: the raster in
#' the sequential WRI blue ramp (light = low resilience, dark = high), state
#' (and, for small areas, county) lines, the outline of your area of
#' interest, a horizontal legend, and a source caption.
#'
#' **No data.** The area being mapped (your AOI polygon, or the WRI study
#' area when there is no AOI) is drawn in light gray beneath the raster, so
#' cells without data show as gray rather than as the lightest colour of the
#' scale; the caption then says "Gray = no data".
#'
#' `x` can be a layer id - the layer is then fetched at a resolution suited
#' to the area (`res = "auto"`) - or a `SpatRaster` you already have (for
#' example from [wri_get()]).
#'
#' **Colour limits.** By default (`limits = NULL`) the colours stretch over
#' the 2nd-98th percentile of the values shown (rounded to nice numbers), so
#' differences inside your area are visible; values beyond the limits get
#' the end colours. Use `limits = "full"` for the layer's whole valid range
#' (0-100 or 0-1), which keeps several maps comparable (`"fixed"` is a
#' synonym), or give two numbers.
#'
#' @param x A layer id (e.g. `"WRI_score"`) or a `SpatRaster` (first layer
#'   is mapped).
#' @param aoi Optional area of interest: a place name (see [wri_place()]),
#'   `SpatVector`, `sf` object, file path or numeric bounding box
#'   `c(xmin, ymin, xmax, ymax)`. Used to fetch `x` when it is an id and
#'   drawn as a dark outline. `NULL` maps the whole study area.
#' @param title,subtitle Plot title and subtitle. `NULL` builds them from
#'   the layer dictionary (title = layer label, subtitle = mean value and
#'   place). Use `NA` to omit.
#' @param palette `"wri"` (default), `"viridis"`, `"mako"`, `"inferno"` or
#'   `"diverging"` (gray at the layer's West-wide median when known, else at
#'   the middle of the colour range; red = below, blue = above).
#' @param boundaries Reference lines: `"auto"` (states, plus counties for
#'   areas under ~900 km across), `"state"`, `"county"` or `"none"`.
#' @param relative Logical; map the difference from the West-wide median of
#'   the layer (red = below, blue = above) instead of the value.
#' @param classify `FALSE` (continuous colours), `TRUE` or `"west"` (5
#'   classes relative to the whole WRI area: the lowest ... highest fifth of
#'   the layer's West-wide distribution), `"absolute"` (5 equal bands: 0-20,
#'   20-40, ... 80-100 on 0-100 layers, 0.2 bands on 0-1 layers) or a
#'   numeric vector of class breaks (values below the first or above the
#'   last break get "Below ..." / "Above ..." classes). The West-wide fifths come from
#'   [wri_benchmarks()]: its stored quantiles (min, q10, q25, median, q75,
#'   q90, max) are interpolated linearly to the 20th, 40th, 60th and 80th
#'   percentiles. Most places sit in a narrow band of the 0-100 scale (WRI
#'   scores are mostly 60-85), so absolute bands often paint a whole state
#'   one colour; West-relative fifths show where a place stands. Layers
#'   without a benchmark (e.g. your own rasters) fall back to `"absolute"`.
#' @param max_cells Maximum number of raster cells drawn (at least 10,000,
#'   so maps stay readable); larger rasters are averaged (in memory) or
#'   sampled on a regular grid (remote) first.
#' @param legend_title Legend title; `NULL` uses the layer label and units.
#' @param limits Colour limits: `NULL` (stretch to the data), `"full"`
#'   (valid range of the layer) or two numbers.
#' @param res Resolution used when `x` is an id; passed to [get_layer()].
#' @param aoi_crs CRS of a numeric `aoi` bounding box (default: EPSG:4326
#'   for longitude/latitude values).
#'
#' @return A ggplot object (print it to draw; add layers with `+`).
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   # any SpatRaster works: here a synthetic 0-100 surface in EPSG:5070
#'   r <- terra::rast(nrows = 60, ncols = 80, xmin = -2.2e6, xmax = -2.2e6 + 7200,
#'                    ymin = 1.95e6, ymax = 1.95e6 + 5400, crs = "EPSG:5070")
#'   terra::values(r) <- seq(20, 90, length.out = terra::ncell(r))
#'   names(r) <- "WRI_score"
#'   wri_map(r, boundaries = "none")
#'   wri_map(r, boundaries = "none", classify = "absolute")
#' }
#' \donttest{
#' if (interactive()) {
#'   wri_map("WRI_score")                         # the whole West
#'   wri_map("water_domain_score", aoi = "Colorado")
#'   wri_map("WRI_score", aoi = "Butte County, CA", relative = TRUE)
#'   wri_map("WRI_score", aoi = "Montana", classify = TRUE) # West fifths
#' }
#' }
#' @family visualization
#' @export
wri_map <- function(x, aoi = NULL, title = NULL, subtitle = NULL,
                    palette = "wri",
                    boundaries = c("auto", "state", "county", "none"),
                    relative = FALSE, classify = FALSE, max_cells = 1e6,
                    legend_title = NULL, limits = NULL, res = "auto",
                    aoi_crs = NULL) {
  boundaries <- match.arg(boundaries)
  .wri_check_flag(relative, "relative")
  .wri_check_max_cells(max_cells, min = 1e4)
  if (!(isFALSE(classify) || isTRUE(classify) || is.numeric(classify) ||
        (is.character(classify) && length(classify) == 1L &&
         classify %in% c("west", "absolute")))) {
    stop("`classify` must be FALSE, TRUE / \"west\", \"absolute\" or a ",
         "numeric vector of breaks.", call. = FALSE)
  }
  do_classify <- !isFALSE(classify)
  if (isTRUE(relative) && do_classify) {
    stop("Use either `relative = TRUE` or `classify`, not both.",
         call. = FALSE)
  }
  .wri_check_map_palette(palette)

  r <- .wri_viz_raster(x, aoi = aoi, aoi_crs = aoi_crs, res = res,
                       what = "wri_map", single = TRUE)
  id <- names(r)[1]
  known <- .wri_viz_is_layer(id)
  vr <- if (known) .wri_value_range(id) else NULL
  label <- .wri_viz_label(id)
  short <- .wri_viz_label(id, short = TRUE)

  df <- .wri_raster_df(r, max_cells = max_cells)
  if (!any(!is.na(df$value))) {
    stop("Layer '", id, "' has no data in this area (all cells are NA).\n",
         "Check the area of interest, or try a larger one.", call. = FALSE)
  }
  avg <- .wri_layer_mean(r, df$value)
  if (!is.null(vr)) df$value <- .wri_clamp(df$value, vr)

  # --- what is drawn and how it is coloured -------------------------------
  west <- NA_real_
  if (isTRUE(relative)) {
    if (!known) {
      stop("`relative = TRUE` needs a WRI layer (its West-wide median); ",
           "'", id, "' is not a WRI layer id.\n",
           "Name the raster layer by its WRI id, e.g. names(r) <- ",
           "\"WRI_score\".", call. = FALSE)
    }
    west <- .wri_viz_west_median(id)
    if (is.na(west)) {
      stop("No West-wide benchmark is available for '", id, "'.",
           call. = FALSE)
    }
    df$value <- df$value - west
    half <- stats::quantile(abs(df$value), 0.98, names = FALSE, na.rm = TRUE)
    # every cell at the median: give the legend a readable +/- 5% span
    if (!is.finite(half) || half <= 0) half <- 0.05 * vr[2]
    half <- max(.wri_nice_limits(c(0, half))[2], 1e-9)
    lims <- c(-half, half)
    df$value <- .wri_clamp(df$value, lims)
    scale <- scale_fill_wri_diverging(
      limits = lims, breaks = pretty(lims, 4),
      labels = function(b) .wri_signed(b, vr[2]),
      name = legend_title %||% paste0(
        "Difference from West-wide median (", .wri_num(west, vr[2]),
        "), ", if (vr[2] > 1) "points" else "index units"
      ),
      guide = .wri_colourbar()
    )
  } else if (do_classify) {
    cl <- .wri_classes(df$value, classify, vr,
                       west = if (known) .wri_viz_west_quintiles(id))
    df$value <- cl
    west_cls <- identical(attr(cl, "scheme"), "west")
    scale <- scale_fill_wri_d(
      palette = if (palette == "diverging") "diverging" else
        if (palette %in% c("viridis", "mako", "inferno")) palette else "wri",
      name = legend_title %||% if (west_cls) {
        paste0(short, " compared with the whole WRI area ",
               "(fifths of all its cells)")
      } else .wri_legend_title(id, short, vr),
      drop = FALSE, na.value = "transparent", breaks = levels(cl),
      guide = .wri_legend_guide(nrow = if (west_cls) 2 else 1,
                                byrow = TRUE,
                                override.aes = list(colour = NA))
    )
  } else {
    lims <- .wri_resolve_limits(limits, df$value, vr)
    df$value <- .wri_clamp(df$value, lims)
    lab_fun <- function(b) .wri_num(b, scale_max = lims[2] - lims[1])
    scale <- if (identical(palette, "diverging")) {
      # gray = the West-wide median when known, else the middle of the range
      if (known) west <- .wri_viz_west_median(id)
      mid <- if (is.finite(west)) west else mean(lims)
      scale_fill_wri_diverging(
        midpoint = mid, limits = lims, breaks = .wri_breaks(lims),
        labels = lab_fun,
        name = legend_title %||% .wri_legend_title(id, short, vr),
        guide = .wri_colourbar()
      )
    } else {
      scale_fill_wri_c(
        palette = palette, limits = lims, breaks = .wri_breaks(lims),
        labels = lab_fun,
        name = legend_title %||% .wri_legend_title(id, short, vr),
        guide = .wri_colourbar()
      )
    }
  }

  # --- titles -------------------------------------------------------------
  place <- .wri_place_name(aoi, fetched = is.character(x))
  if (is.null(title)) {
    title <- if (isTRUE(relative)) paste0(label, " compared with the West")
             else label
  }
  if (is.null(subtitle)) {
    subtitle <- if (isTRUE(relative)) {
      paste0("Red = below the West-wide median (", .wri_num(west, vr[2]),
             "), blue = above", if (!is.null(place)) paste0(" \u00b7 ", place))
    } else {
      paste0("Mean ", .wri_num(avg, vr[2] %||% NULL),
             if (!do_classify && identical(palette, "diverging")) {
               if (is.finite(west)) {
                 paste0("; red = below the West-wide median (",
                        .wri_num(west, vr[2]), "), blue = above")
               } else "; red = lower, blue = higher, gray = mid-range"
             },
             if (!is.null(place)) paste0(" \u00b7 ", place))
    }
  }

  p <- .wri_map_assemble(
    df = df, r = r, scale = scale, aoi = aoi, aoi_crs = aoi_crs,
    boundaries = boundaries,
    title = title, subtitle = subtitle,
    caption = .wri_caption(id),
    nodata = .wri_nodata_style(
      if (isTRUE(relative) || identical(palette, "diverging")) "diverging"
      else "wri"
    ),
    study_area = known
  )
  if (do_classify) {
    # class keys are small swatches, not the long colour-bar keys of maps
    p <- p + ggplot2::theme(legend.key.width = ggplot2::unit(14, "pt"),
                            legend.key.height = ggplot2::unit(10, "pt"))
  }
  p
}

#' Small-multiple maps of several WRI layers
#'
#' One panel per layer, laid out in a grid with one shared legend, so
#' layers can be compared at a glance. Each panel title gives the layer's
#' short label and, on a second line, its mean (two short lines fit narrow
#' panels). Cells without data inside the area show in light gray.
#'
#' With `shared_scale = TRUE` all panels use one colour scale (0-1 layers
#' are shown x 100 when mixed with 0-100 scores). With `shared_scale =
#' FALSE` each panel is stretched to its own range and the legend reads
#' "lower ... higher".
#'
#' @param x A multi-layer `SpatRaster` (e.g. from [wri_get()]) or a
#'   character vector of layer ids (fetched over `aoi`).
#' @param ncol Number of columns (`NULL` chooses a near-square grid).
#' @param shared_scale Logical; use one colour scale for all panels.
#' @param aoi Area of interest (see [wri_map()]); used to fetch ids and
#'   drawn as an outline.
#' @param title,subtitle Plot title / subtitle (`NULL` = automatic, `NA` =
#'   none).
#' @param palette `"wri"` (default), `"viridis"`, `"mako"`, `"inferno"` or
#'   `"diverging"` (see [wri_palette()]). On a shared scale the diverging
#'   gray sits at the West-wide median when all panels share one (e.g. a
#'   single layer), otherwise at the middle of the colour range.
#' @param boundaries `"auto"`/`"state"` (state lines), `"county"` or
#'   `"none"`.
#' @param labels Optional panel labels (one per layer); default = the short
#'   dictionary labels.
#' @param max_cells Maximum raster cells drawn in total, split across
#'   panels but never fewer than 10,000 per panel (so with many layers more
#'   than `max_cells` cells may be drawn). Must be at least 10,000.
#' @param limits Colour limits for a shared scale: `NULL` (stretch to the
#'   data), `"full"` or two numbers.
#' @param res Resolution used when fetching ids.
#' @param aoi_crs CRS of a numeric `aoi` bounding box.
#'
#' @param legend_title Title of the shared legend; `NULL` (default) builds
#'   one from the layers' units. Useful when mapping derived layers that are
#'   not catalog ids.
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   mk <- function(id, f) {
#'     r <- terra::rast(nrows = 40, ncols = 50, xmin = -2.2e6,
#'                      xmax = -2.2e6 + 4500, ymin = 1.95e6,
#'                      ymax = 1.95e6 + 3600, crs = "EPSG:5070")
#'     terra::values(r) <- f(seq_len(terra::ncell(r)))
#'     names(r) <- id
#'     r
#'   }
#'   r <- c(mk("water_domain_score", function(i) 40 + i %% 50),
#'          mk("species_domain_score", function(i) 90 - i %% 40))
#'   wri_map_grid(r, boundaries = "none")
#' }
#' \donttest{
#' if (interactive()) {
#'   wri_map_grid(c("water_status", "water_resistance", "water_resilience"),
#'                aoi = "Oregon")
#' }
#' }
#' @family visualization
#' @export
wri_map_grid <- function(x, ncol = NULL, shared_scale = TRUE, aoi = NULL,
                         title = NULL, subtitle = NULL, palette = "wri",
                         boundaries = c("auto", "state", "county", "none"),
                         labels = NULL, max_cells = 1e6, limits = NULL,
                         res = "auto", aoi_crs = NULL, legend_title = NULL) {
  boundaries <- match.arg(boundaries)
  .wri_check_flag(shared_scale, "shared_scale")
  if (!is.null(legend_title) &&
      !(is.character(legend_title) && length(legend_title) == 1L)) {
    stop("`legend_title` must be NULL or a single string.", call. = FALSE)
  }
  .wri_check_max_cells(max_cells, min = 1e4)
  if (!is.null(ncol) && (!is.numeric(ncol) || length(ncol) != 1L ||
                         is.na(ncol) || ncol < 1)) {
    stop("`ncol` must be NULL or a single positive number.", call. = FALSE)
  }
  .wri_check_map_palette(palette)

  r <- .wri_viz_raster(x, aoi = aoi, aoi_crs = aoi_crs, res = res,
                       what = "wri_map_grid", single = FALSE)
  ids <- names(r)
  n <- length(ids)
  if (anyDuplicated(ids)) {
    stop("Layer names must be unique; got duplicates: ",
         paste(unique(ids[duplicated(ids)]), collapse = ", "), ".",
         call. = FALSE)
  }
  if (!is.null(labels) && (!is.character(labels) || length(labels) != n)) {
    stop("`labels` must be a character vector with one label per layer (",
         n, ").", call. = FALSE)
  }
  labs <- labels %||% .wri_viz_label(ids, short = TRUE)
  # the merged sense-of-place score of wri_map_domains() is a 0-100 domain
  # score too, though not a catalog layer
  known <- .wri_viz_is_layer(ids) | ids == "sense_of_place_domain_score"
  tops <- vapply(seq_len(n), function(i) {
    if (known[i]) .wri_value_range(ids[i])[[2]] else NA_real_
  }, numeric(1))

  df <- .wri_raster_df(r, max_cells = max_cells)
  if (!nrow(df)) {
    stop("None of the layers has data in this area.", call. = FALSE)
  }
  means <- vapply(ids, function(i) mean(df$value[df$layer == i], na.rm = TRUE),
                  numeric(1))
  empty <- !is.finite(means)
  if (any(empty)) {
    message("No data in this area for ",
            paste0("'", ids[empty], "'", collapse = ", "),
            "; ", if (sum(empty) == 1L) "its panel is" else "their panels are",
            " left empty (gray).")
  }
  for (i in which(known)) {
    sel <- df$layer == ids[i]
    df$value[sel] <- .wri_clamp(df$value[sel], c(0, tops[i]))
  }

  caption_extra <- NULL
  div_west <- NA_real_ # West median the diverging scale is centred on
  if (isTRUE(shared_scale)) {
    mixed <- length(unique(tops[known])) > 1L
    if (mixed) {
      # Put 0-1 layers on the 0-100 scale so one legend can serve all.
      for (i in which(known & tops == 1)) {
        df$value[df$layer == ids[i]] <- df$value[df$layer == ids[i]] * 100
      }
      means[known & tops == 1] <- means[known & tops == 1] * 100
      caption_extra <- "0\u20131 layers are shown \u00d7 100 to share one scale."
      vr <- c(0, 100)
    } else if (any(known)) {
      vr <- c(0, unique(tops[known])[1])
    } else {
      vr <- NULL
    }
    lims <- .wri_resolve_limits(limits, df$value, if (all(known)) vr else NULL)
    df$value <- .wri_clamp(df$value, lims)
    scale_max <- lims[2] - lims[1]
    leg <- legend_title %||% .wri_grid_legend_title(tops, known)
    scale <- if (identical(palette, "diverging")) {
      # gray = the West-wide median when every layer shares one (e.g. a
      # single layer), else the middle of the colour range
      if (all(known)) {
        wm <- .wri_viz_west_median(ids)
        if (mixed) wm[tops == 1] <- wm[tops == 1] * 100
        wm <- unique(wm)
        if (length(wm) == 1L && is.finite(wm)) div_west <- wm
      }
      scale_fill_wri_diverging(
        midpoint = if (is.finite(div_west)) div_west else mean(lims),
        limits = lims, breaks = .wri_breaks(lims),
        labels = function(b) .wri_num(b, scale_max = scale_max),
        name = leg, guide = .wri_colourbar()
      )
    } else {
      scale_fill_wri_c(
        palette = palette, limits = lims, breaks = .wri_breaks(lims),
        labels = function(b) .wri_num(b, scale_max = scale_max),
        name = leg, guide = .wri_colourbar()
      )
    }
  } else {
    # Each panel stretched to its own 2-98% range, shown as 0 (low) .. 1.
    for (i in seq_len(n)) {
      sel <- df$layer == ids[i] & !is.na(df$value)
      if (!any(sel)) next # layer without data (only NA grid anchors)
      q <- stats::quantile(df$value[sel], c(0.02, 0.98), names = FALSE)
      if (q[2] <= q[1]) q <- q + c(-0.5, 0.5)
      df$value[sel] <- pmin(pmax((df$value[sel] - q[1]) / (q[2] - q[1]), 0),
                            1)
    }
    vr <- NULL
    scale <- scale_fill_wri_c(
      palette = palette, limits = c(0, 1), breaks = c(0, 1),
      labels = c("Lower", "Higher"),
      name = "Relative value within each panel (higher = more resilient)",
      guide = .wri_colourbar()
    )
  }

  # Panel strips: short label + mean, with precision suited to each layer
  # (or to the shared scale when values were put on 0-100).
  strip_max <- if (isTRUE(shared_scale) && !is.null(vr)) rep(vr[2], n) else
    tops
  strip <- paste0(labs, "\n",
                  vapply(seq_len(n), function(i) {
                    if (empty[i]) return("no data in this area")
                    paste0("mean ", .wri_num(
                      means[[i]],
                      scale_max = if (is.na(strip_max[i])) NULL else
                        strip_max[i]
                    ))
                  }, character(1)))
  strip <- make.unique(strip, sep = " ")
  df$panel <- factor(strip[match(df$layer, ids)], levels = strip)

  if (is.null(ncol)) ncol <- if (n <= 3) n else ceiling(sqrt(n))
  if (is.null(title)) {
    title <- if (n == 1L) .wri_viz_label(ids) else
      paste0(n, " WRI layers side by side")
  }
  if (is.null(subtitle)) {
    place <- .wri_place_name(aoi, fetched = is.character(x))
    direction <- if (identical(palette, "wri")) {
      "darker = more resilient"
    } else if (identical(palette, "diverging")) {
      if (isTRUE(shared_scale) && is.finite(div_west)) {
        paste0("red = below the West-wide median (",
               .wri_num(div_west, scale_max = vr[2] %||% NULL),
               "), blue = above")
      } else "red = lower, blue = higher"
    } else {
      "lighter = more resilient" # viridis, mako, inferno: dark = low
    }
    subtitle <- paste0(
      if (isTRUE(shared_scale)) "One colour scale for all panels; "
      else "Each panel coloured by its own range; ",
      direction,
      if (!is.null(place)) paste0(" \u00b7 ", place)
    )
  }

  p <- .wri_map_assemble(
    df = df, r = r, scale = scale, aoi = aoi, aoi_crs = aoi_crs,
    boundaries = if (boundaries == "auto") "state" else boundaries,
    title = title, subtitle = subtitle,
    caption = .wri_caption(ids, extra = caption_extra),
    nodata = .wri_nodata_style(if (identical(palette, "diverging"))
      "diverging" else "wri"),
    study_area = any(known)
  )
  # drop = FALSE keeps panels of layers without data (drawn as no data)
  p + ggplot2::facet_wrap(ggplot2::vars(panel), ncol = ncol, drop = FALSE)
}

#' Shared legend title for small-multiple maps
#'
#' "Score (0-100), higher = more resilient" when every layer is a 0-100
#' score; "Indicator value (0-1), ..." when every layer is 0-1; 0-1 layers
#' mixed with scores are shown x 100 (said in the title too); layers of
#' unknown units get "Value (each panel's own units)".
#' @param tops Top of each layer's valid range (NA = unknown).
#' @param known Logical: WRI layer with a known range.
#' @keywords internal
#' @noRd
.wri_grid_legend_title <- function(tops, known) {
  if (!length(tops) || !all(known) || anyNA(tops)) {
    return("Value (each panel's own units)")
  }
  if (all(tops == 100)) {
    return("Score (0\u2013100), higher = more resilient")
  }
  if (all(tops == 1)) {
    return("Indicator value (0\u20131), higher = more resilient")
  }
  "Score (0\u2013100; 0\u20131 layers \u00d7 100), higher = more resilient"
}

#' Map all WRI domain scores at once
#'
#' Fetches the domain scores and the overall WRI score for an area and maps
#' them as small multiples on one shared colour scale (fixed domain order,
#' WRI score last). The scale stretches to the values in view so differences
#' are visible; pass `limits = "full"` for the whole 0-100 range. Sense of place is the mean of its two sub-domain scores (iconic
#' places, iconic species), as in the WRI formula.
#'
#' @param aoi Area of interest (see [wri_map()]); `NULL` = the whole study
#'   area.
#' @param res Resolution passed to [wri_get()] (default `"auto"`).
#' @param ... Further arguments passed to [wri_map_grid()] (e.g. `title`,
#'   `limits`, `palette`, `boundaries`).
#' @param aoi_crs CRS of a numeric `aoi` bounding box.
#'
#' @return A ggplot object.
#'
#' @examples
#' \donttest{
#' if (interactive()) {
#'   wri_map_domains()
#'   wri_map_domains("Montana")
#' }
#' }
#' @family visualization
#' @export
wri_map_domains <- function(aoi = NULL, res = "auto", ..., aoi_crs = NULL) {
  sop <- paste0("sense_of_place_", names(.wri_subdomain_labels),
                "_domain_score")
  plain <- setdiff(.wri_domain_ids, "sense_of_place")
  ids <- c(paste0(plain, "_domain_score"), sop, "WRI_score")
  r <- .wri_viz_fetch(ids, aoi = aoi, aoi_crs = aoi_crs, res = res)
  r <- .wri_domain_stack(r)
  args <- list(...)
  if (is.null(args$title)) {
    args$title <- "Wildfire resilience by domain"
  }
  if (is.null(args$ncol)) args$ncol <- 3
  do.call(wri_map_grid, c(list(r, aoi = aoi, aoi_crs = aoi_crs), args))
}

#' Arrange fetched domain-score layers in WRI order (sense of place merged)
#' @keywords internal
#' @noRd
.wri_domain_stack <- function(r) {
  nm <- names(r)
  sop_ids <- paste0("sense_of_place_", names(.wri_subdomain_labels),
                    "_domain_score")
  out <- list()
  for (d in .wri_domain_ids) {
    if (d == "sense_of_place") {
      have <- intersect(sop_ids, nm)
      if (!length(have)) next
      s <- if (length(have) == 1L) r[[have]] else
        terra::app(r[[have]], fun = "mean", na.rm = TRUE)
      names(s) <- "sense_of_place_domain_score"
      out[[d]] <- s
    } else {
      id <- paste0(d, "_domain_score")
      if (id %in% nm) out[[d]] <- r[[id]]
    }
  }
  if ("WRI_score" %in% nm) out[["wri"]] <- r[["WRI_score"]]
  if (!length(out)) {
    stop("No domain-score layers were found in the fetched data.",
         call. = FALSE)
  }
  do.call(c, unname(out))
}

#' Bivariate map of two WRI layers
#'
#' Colours every cell by its class on two layers at once, e.g. where
#' communities score low but natural habitats score high. Each layer is cut
#' into `n` quantile classes (terciles for `n = 3`) within the mapped area,
#' and the 3 x 3 colour key is drawn beside the map.
#'
#' The default palette `"BlueOr"` is the published blue x orange scheme
#' from the biscale R package (built with Joshua Stevens' blending method;
#' it had the best colour-vision-deficiency separation of the published
#' 3 x 3 schemes we tested). `"DkBlue"` is Joshua Stevens' original pink x
#' blue scheme (<https://www.joshuastevens.net/cartography/make-a-bivariate-choropleth-map/>).
#'
#' @param x,y Layer ids or single-layer `SpatRaster`s. `y` is resampled to
#'   the grid of `x` when they differ.
#' @param n Number of classes per layer: 2, 3 (default) or 4 (4 only with
#'   `"BlueOr"`).
#' @param labels Optional character vector of length 2: short names for `x`
#'   and `y` used in the key and title.
#' @param aoi Area of interest (see [wri_map()]).
#' @param palette `"BlueOr"` (default) or `"DkBlue"`.
#' @param title,subtitle Plot title / subtitle (`NULL` = automatic).
#' @param boundaries `"auto"`, `"state"`, `"county"` or `"none"`.
#' @param max_cells Maximum raster cells drawn (at least 10,000).
#' @param res Resolution used when fetching ids.
#' @param aoi_crs CRS of a numeric `aoi` bounding box.
#'
#' @return A ggplot object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   mk <- function(id, f) {
#'     r <- terra::rast(nrows = 40, ncols = 50, xmin = -2.2e6,
#'                      xmax = -2.2e6 + 4500, ymin = 1.95e6,
#'                      ymax = 1.95e6 + 3600, crs = "EPSG:5070")
#'     terra::values(r) <- f(seq_len(terra::ncell(r)))
#'     names(r) <- id
#'     r
#'   }
#'   a <- mk("communities_domain_score", function(i) (i %% 50) * 2)
#'   b <- mk("natural_habitats_domain_score", function(i) (i %/% 50) * 2.5)
#'   wri_map_bivariate(a, b, boundaries = "none")
#' }
#' \donttest{
#' if (interactive()) {
#'   wri_map_bivariate("communities_domain_score", "natural_habitats_domain_score",
#'                     aoi = "California")
#' }
#' }
#' @family visualization
#' @export
wri_map_bivariate <- function(x, y, n = 3, labels = NULL, aoi = NULL,
                              palette = c("BlueOr", "DkBlue"),
                              title = NULL, subtitle = NULL,
                              boundaries = c("auto", "state", "county", "none"),
                              max_cells = 1e6, res = "auto", aoi_crs = NULL) {
  palette <- match.arg(palette)
  boundaries <- match.arg(boundaries)
  .wri_check_max_cells(max_cells, min = 1e4)
  if (!is.numeric(n) || length(n) != 1L || !n %in% c(2, 3, 4)) {
    stop("`n` must be 2, 3 or 4 classes per layer.", call. = FALSE)
  }
  n <- as.integer(n)
  pal <- .wri_colors$bivariate[[palette]][[paste0("d", n)]]
  if (is.null(pal)) {
    stop("Palette \"", palette, "\" has no ", n, " x ", n, " version; ",
         "use palette = \"BlueOr\" or n = 3.", call. = FALSE)
  }
  if (!is.null(labels) && (!is.character(labels) || length(labels) != 2L ||
                           anyNA(labels))) {
    stop("`labels` must be a character vector of length 2 (x, y).",
         call. = FALSE)
  }

  rx <- .wri_viz_raster(x, aoi = aoi, aoi_crs = aoi_crs, res = res,
                        what = "wri_map_bivariate", single = TRUE)
  ry <- .wri_viz_raster(y, aoi = aoi, aoi_crs = aoi_crs, res = res,
                        what = "wri_map_bivariate", single = TRUE)
  idx <- names(rx)
  idy <- names(ry)
  if (!isTRUE(terra::compareGeom(rx, ry, stopOnError = FALSE))) {
    message("Resampling '", idy, "' to the grid of '", idx, "'.")
    if (!terra::same.crs(rx, ry)) ry <- terra::project(ry, rx) else
      ry <- terra::resample(ry, rx, method = "average")
  }
  if (identical(idx, idy)) idy <- paste0(idy, ".y")
  names(rx) <- idx
  names(ry) <- idy
  both <- c(rx, ry)

  df <- .wri_raster_df(both, max_cells = max_cells, long = FALSE)
  df <- df[stats::complete.cases(df), , drop = FALSE]
  if (nrow(df) < n) {
    stop("Too few cells have data on both layers to classify (", nrow(df),
         ").", call. = FALSE)
  }
  cx <- .wri_quantile_class(df[[3]], n)
  cy <- .wri_quantile_class(df[[4]], n)
  df <- data.frame(x = df$x, y = df$y,
                   value = factor(paste0(cx, "-", cy), levels = names(pal)))
  df <- .wri_grid_anchors(df, .wri_df_cellsize(df))

  ids2 <- c(idx, sub("\\.y$", "", idy))
  labs <- labels %||% .wri_viz_label(ids2, short = TRUE)
  # Two layers of one domain ("Natural habitats status" / "... resilience"):
  # name the domain once in the title, use the distinguishing words in the
  # subtitle and key.
  parts <- .wri_shared_prefix(labs)
  hues <- switch(palette,
                 BlueOr = c(x = "orange", y = "blue", both = "dark green"),
                 DkBlue = c(x = "teal", y = "pink", both = "dark blue"))
  cls_word <- c("2" = "halves", "3" = "thirds", "4" = "quarters")[[
    as.character(n)]]
  if (is.null(title)) {
    title <- if (nzchar(parts$prefix)) {
      paste0(parts$prefix, ": ", parts$rest[1], " and ", parts$rest[2])
    } else paste0(labs[1], " and ", labs[2])
  }
  if (is.null(subtitle)) {
    cap1 <- function(z) paste0(toupper(substring(z, 1, 1)), substring(z, 2))
    subtitle <- paste0(
      cap1(hues[["x"]]), " = high ", parts$rest[1], " only; ",
      hues[["y"]], " = high ", parts$rest[2], " only.\n",
      cap1(hues[["both"]]), " = both high; gray = both low; ",
      "classes are ", cls_word, " of each layer within this map."
    )
  }
  key_labs <- if (nzchar(parts$prefix)) {
    paste0(toupper(substring(parts$rest, 1, 1)), substring(parts$rest, 2))
  } else labs

  scale <- ggplot2::scale_fill_manual(values = pal, guide = "none",
                                      drop = FALSE, na.value = "transparent")
  built <- .wri_map_assemble(
    df = df, r = rx, scale = scale, aoi = aoi, aoi_crs = aoi_crs,
    boundaries = boundaries, title = title, subtitle = subtitle,
    caption = .wri_caption(ids2),
    legend_space = 0.45, return_view = TRUE,
    nodata = .wri_nodata_style(palette),
    study_area = any(.wri_viz_is_layer(ids2))
  )
  p <- built$plot
  # Colour key beside the map, inside the extra space reserved on the right.
  v <- built$view
  w <- v[2] - v[1]
  h <- v[4] - v[3]
  side <- min(0.28 * w, 0.55 * h)
  key <- .wri_grob(.wri_bivariate_key(pal, n, key_labs))
  p <- p + ggplot2::annotation_custom(
    key,
    xmin = v[2] + 0.06 * w, xmax = v[2] + 0.06 * w + side * 1.25,
    ymin = v[3] + 0.5 * h - side * 0.6, ymax = v[3] + 0.5 * h + side * 0.65
  )
  p
}

#' Split two labels into a shared leading phrase and the rest
#'
#' `c("Natural habitats status", "Natural habitats resilience")` ->
#' prefix "Natural habitats", rest c("status", "resilience"). Whole words
#' only; no prefix when the labels share none or one would become empty.
#' @keywords internal
#' @noRd
.wri_shared_prefix <- function(labs) {
  w1 <- strsplit(labs[1], " ", fixed = TRUE)[[1]]
  w2 <- strsplit(labs[2], " ", fixed = TRUE)[[1]]
  k <- 0L
  while (k < min(length(w1), length(w2)) - 1L &&
         identical(w1[k + 1L], w2[k + 1L])) {
    k <- k + 1L
  }
  if (k == 0L) return(list(prefix = "", rest = labs))
  list(prefix = paste(w1[seq_len(k)], collapse = " "),
       rest = c(paste(w1[-seq_len(k)], collapse = " "),
                paste(w2[-seq_len(k)], collapse = " ")))
}

#' The square colour key for bivariate maps
#' @keywords internal
#' @noRd
.wri_bivariate_key <- function(pal, n, labs) {
  cls <- do.call(rbind, strsplit(names(pal), "-", fixed = TRUE))
  kd <- data.frame(x = as.integer(cls[, 1]), y = as.integer(cls[, 2]),
                   fill = unname(pal))
  wrap <- function(s) paste(strwrap(s, width = 16), collapse = "\n")
  ggplot2::ggplot(kd, ggplot2::aes(x, y, fill = fill)) +
    ggplot2::geom_tile(width = 0.94, height = 0.94) +
    ggplot2::scale_fill_identity() +
    ggplot2::coord_equal(expand = FALSE) +
    ggplot2::labs(x = paste0(wrap(labs[1]), " \u2192"),
                  y = paste0(wrap(labs[2]), " \u2192")) +
    theme_wri(base_size = 8) +
    ggplot2::theme(
      axis.text = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_blank(),
      axis.title = ggplot2::element_text(colour = .wri_ink$text,
                                         size = ggplot2::rel(0.95),
                                         lineheight = 1),
      plot.background = ggplot2::element_blank(),
      panel.background = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(2, 2, 2, 2)
    )
}

#' Rank-based quantile classes 1..n (ties stay together)
#' @keywords internal
#' @noRd
.wri_quantile_class <- function(v, n) {
  rk <- rank(v, ties.method = "average", na.last = "keep")
  cls <- floor((rk - 0.5) / sum(!is.na(v)) * n) + 1L
  as.integer(pmin(pmax(cls, 1L), n))
}

# -----------------------------------------------------------------------------
# Shared map assembly
# -----------------------------------------------------------------------------

#' Put raster data, boundary lines, AOI outline, scale and labels together
#'
#' @param df data.frame with x, y, value (and optionally layer/panel).
#' @param r The SpatRaster the data came from (for CRS and cell size).
#' @param legend_space Fraction of the map width added on the right (used by
#'   the bivariate key).
#' @param return_view If TRUE return list(plot, view) where view =
#'   c(xmin, xmax, ymin, ymax) of the mapped data (before legend space).
#' @return A ggplot (or the list above).
#' @keywords internal
#' @noRd
.wri_map_assemble <- function(df, r, scale, aoi = NULL, aoi_crs = NULL,
                              boundaries = "auto", title = NULL,
                              subtitle = NULL, caption = NULL,
                              legend_space = 0, return_view = FALSE,
                              nodata = .wri_nodata_style("wri"),
                              study_area = FALSE) {
  crs <- terra::crs(r)
  # cell size of the drawn grid (df may be coarser than r)
  half <- .wri_df_cellsize(df) / 2
  view <- c(min(df$x) - half[1], max(df$x) + half[1],
            min(df$y) - half[2], max(df$y) + half[2])

  aoi_v <- .wri_viz_aoi(aoi, aoi_crs = aoi_crs)
  aoi_df <- NULL
  if (!is.null(aoi_v)) {
    # a CRS-less outline is taken to be in the map's CRS
    if (!nzchar(terra::crs(aoi_v))) terra::crs(aoi_v) <- crs
    aoi_v <- terra::project(aoi_v, crs)
    aoi_df <- .wri_vect_df(aoi_v)
    if (!is.null(aoi_df) && nrow(aoi_df)) {
      view <- c(min(view[1], min(aoi_df$x)), max(view[2], max(aoi_df$x)),
                min(view[3], min(aoi_df$y)), max(view[4], max(aoi_df$y)))
    }
  }
  # breathing room around the data
  pad <- 0.02 * max(view[2] - view[1], view[4] - view[3])
  view <- view + c(-pad, pad, -pad, pad)

  # The area being mapped (AOI polygon, else the WRI study area) is drawn
  # in a light neutral beneath the raster, so cells without data read as
  # "no data" instead of as the lightest colour of the scale.
  area <- NULL
  if (!is.null(nodata)) {
    if (!is.null(aoi_v) && terra::geomtype(aoi_v) == "polygons") {
      area <- aoi_v
    } else if (is.null(aoi_v) && isTRUE(study_area)) {
      area <- .wri_viz_study_area(crs)
    }
    if (!is.null(area)) {
      area <- tryCatch(
        suppressWarnings(terra::crop(area, terra::ext(view))),
        error = function(e) NULL
      )
      if (!is.null(area) && !nrow(area)) area <- NULL
    }
  }
  area_df <- if (is.null(area)) NULL else .wri_vect_df(area)
  if (!is.null(area_df) && nrow(area_df)) {
    area_df$poly <- paste(area_df$feature, area_df$part)
    if (isTRUE(.wri_nodata_inside(df, area))) {
      caption <- paste(c(nodata$note, caption), collapse = "\n")
    }
  }

  # view size in metres (degrees for lon/lat rasters ~ 111 km)
  view_m <- max(view[2] - view[1], view[4] - view[3]) *
    if (isTRUE(terra::is.lonlat(r))) 111e3 else 1
  levels <- switch(
    boundaries,
    none = character(),
    state = "state",
    county = c("county", "state"),
    auto = if (view_m <= 9e5) c("county", "state") else "state"
  )
  lines <- lapply(levels, function(l) .wri_boundary_lines(l, crs, view))
  names(lines) <- levels

  p <- ggplot2::ggplot()
  if (!is.null(area_df) && nrow(area_df)) {
    p <- p + ggplot2::geom_polygon(
      data = area_df, ggplot2::aes(x, y, group = poly, subgroup = group),
      fill = nodata$fill, colour = NA
    )
  }
  # gray state lines under the data, visible where the raster has no data
  if (!is.null(lines$state)) {
    p <- p + ggplot2::geom_path(
      data = lines$state, ggplot2::aes(x, y, group = group),
      colour = .wri_ink$axis, linewidth = 0.25
    )
  }
  # show.legend = TRUE: classified maps list every class, even absent ones
  p <- p + ggplot2::geom_raster(data = df, ggplot2::aes(x, y, fill = value),
                                show.legend = TRUE)
  # thin white lines over the data: present but recessive
  if (!is.null(lines$county)) {
    p <- p + ggplot2::geom_path(
      data = lines$county, ggplot2::aes(x, y, group = group),
      colour = "#ffffff", linewidth = 0.12, alpha = 0.8
    )
  }
  if (!is.null(lines$state)) {
    p <- p + ggplot2::geom_path(
      data = lines$state, ggplot2::aes(x, y, group = group),
      colour = "#ffffff", linewidth = 0.25
    )
  }
  if (!is.null(aoi_df) && nrow(aoi_df)) {
    if (terra::geomtype(aoi_v) == "points") {
      # zero-area AOI: mark the point(s) instead of drawing an outline
      p <- p + ggplot2::geom_point(
        data = aoi_df, ggplot2::aes(x, y), shape = 21, size = 2.6,
        stroke = 0.8, colour = .wri_ink$surface, fill = .wri_ink$text
      )
    } else {
      p <- p + ggplot2::geom_path(
        data = aoi_df, ggplot2::aes(x, y, group = group),
        colour = .wri_ink$text, linewidth = 0.6, lineend = "round",
        linejoin = "round"
      )
    }
  }
  xlim <- c(view[1], view[2] + legend_space * (view[2] - view[1]))
  p <- p + scale +
    ggplot2::coord_equal(xlim = xlim, ylim = view[3:4], expand = FALSE,
                         clip = "on") +
    ggplot2::labs(
      title = if (identical(title, NA)) NULL else title,
      subtitle = .wri_wrap(subtitle),
      caption = caption
    ) +
    theme_wri(map = TRUE)
  if (isTRUE(return_view)) return(list(plot = p, view = view))
  p
}

#' Fill colour and caption note for "no data" areas of a map
#'
#' A light neutral (#ececec) is clearly darker than white and than the light
#' end of the WRI ramp (#cce3fd), and lighter than the gray low-low class of
#' the blue x orange bivariate scheme. Diverging maps already use a
#' near-white gray (#efefef) for "at the West median" and the DkBlue
#' bivariate scheme a light gray (#e8e8e8) for low-low, so those get a
#' mid gray instead.
#' @param kind "wri" (sequential palettes), "diverging", "BlueOr" or
#'   "DkBlue".
#' @return list(fill, note).
#' @keywords internal
#' @noRd
.wri_nodata_style <- function(kind = "wri") {
  switch(
    kind,
    diverging = list(fill = "#bdbdbd", note = "Gray = no data."),
    BlueOr = list(fill = "#ececec",
                  note = "Palest gray = no data on one or both layers."),
    DkBlue = list(fill = "#bdbdbd",
                  note = "Mid gray = no data on one or both layers."),
    list(fill = "#ececec", note = "Gray = no data.")
  )
}

#' Does the map have cells without data inside the mapped area?
#'
#' Counts cells of the drawn grid whose centre lies inside `area` (at least
#' 3 cells from its outline) but that have no value (per layer for small
#' multiples). A tiny share (< 0.1%, or fewer than 3 cells) is ignored.
#' @param df Map data (x, y, value[, layer]) on a regular grid.
#' @param area SpatVector polygons in the map CRS.
#' @return TRUE / FALSE.
#' @keywords internal
#' @noRd
.wri_nodata_inside <- function(df, area, min_share = 0.001) {
  if (is.null(area) || !nrow(area) || !nrow(df)) return(FALSE)
  ok <- !is.na(df$value)
  if (!any(ok)) return(TRUE)
  s <- .wri_df_cellsize(df)
  x0 <- min(df$x[ok]) - s[1] / 2
  y0 <- min(df$y[ok]) - s[2] / 2
  e <- as.vector(terra::ext(area))
  # grid aligned with the drawn cells, padded so the outline is inside it
  xmin <- x0 + (floor((e[1] - x0) / s[1]) - 3) * s[1]
  xmax <- x0 + (ceiling((e[2] - x0) / s[1]) + 3) * s[1]
  ymin <- y0 + (floor((e[3] - y0) / s[2]) - 3) * s[2]
  ymax <- y0 + (ceiling((e[4] - y0) / s[2]) + 3) * s[2]
  nc <- max(1L, round((xmax - xmin) / s[1]))
  nr <- max(1L, round((ymax - ymin) / s[2]))
  if (as.numeric(nc) * nr > 2e7) return(FALSE) # far bigger than any map
  tmpl <- terra::rast(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax,
                      ncols = nc, nrows = nr, crs = terra::crs(area))
  inside <- !is.na(terra::values(terra::rasterize(area, tmpl), mat = FALSE))
  # Ignore a 3-cell band along the outline: masking at a coarser level and
  # this centre test disagree there, and the dark outline covers it.
  edge <- tryCatch({
    b <- terra::rasterize(terra::as.lines(area), tmpl, touches = TRUE)
    b <- terra::focal(b, w = 7, fun = "max", na.rm = TRUE)
    !is.na(terra::values(b, mat = FALSE))
  }, error = function(e) rep(FALSE, length(inside)))
  inside <- which(inside & !edge)
  if (!length(inside)) return(FALSE)
  lay <- if ("layer" %in% names(df)) as.character(df$layer) else
    rep("1", nrow(df))
  for (l in unique(lay)) {
    sel <- ok & lay == l
    have <- terra::cellFromXY(tmpl, cbind(df$x[sel], df$y[sel]))
    miss <- sum(!inside %in% have)
    if (miss >= max(3, min_share * length(inside))) return(TRUE)
  }
  FALSE
}

#' State/county boundary lines cropped to a view, in the map CRS
#'
#' Polygons are converted to lines *before* cropping so the crop does not
#' invent edges along the map frame.
#' @keywords internal
#' @noRd
.wri_boundary_lines <- function(level, crs, view) {
  v <- .wri_viz_boundaries(level)
  if (is.null(v) || !nrow(v)) return(NULL)
  lines <- terra::as.lines(v)
  # Pre-crop in the boundaries' own CRS to project less. Only for regional
  # views: the frame of a West-wide EPSG:5070 view reaches outside the
  # inverse projection's domain, so there everything is projected.
  small <- max(view[2] - view[1], view[4] - view[3]) <= 2e6
  frame_ll <- if (!small) NULL else tryCatch(
    suppressWarnings({
      frame <- terra::densify(
        terra::as.polygons(terra::ext(view), crs = crs),
        interval = max(view[2] - view[1], view[4] - view[3]) / 20
      )
      terra::ext(terra::project(frame, terra::crs(lines))) + 1
    }),
    error = function(e) NULL
  )
  if (!is.null(frame_ll)) {
    lines <- terra::crop(lines, frame_ll)
    if (!nrow(lines)) return(NULL)
  }
  lines <- terra::project(lines, crs)
  lines <- terra::crop(lines, terra::ext(view))
  if (!nrow(lines)) return(NULL)
  .wri_vect_df(lines)
}

# -----------------------------------------------------------------------------
# Raster / vector -> data.frame
# -----------------------------------------------------------------------------

#' SpatRaster -> data.frame of cell centres for geom_raster
#'
#' Reduces big rasters to at most `max_cells` cells first: in-memory rasters
#' are averaged (`terra::aggregate(fun = "mean", na.rm = TRUE)`, which looks
#' better than sampling), file/remote-backed rasters are read on a regular
#' sample grid (cheap: GDAL reads overviews/decimated blocks).
#'
#' @param x SpatRaster.
#' @param max_cells Max cells per layer (never fewer than 1e4 per layer).
#' @param long `TRUE`: columns x, y, layer, value with NA cells dropped per
#'   layer. `FALSE`: wide (x, y, one column per layer), rows where all layers
#'   are NA dropped.
#' @keywords internal
#' @noRd
.wri_raster_df <- function(x, max_cells = 1e6, long = TRUE,
                           shrink = "mean") {
  if (!inherits(x, "SpatRaster")) {
    stop("Expected a SpatRaster.", call. = FALSE)
  }
  nms <- names(x)
  per_layer <- max(1e4, max_cells / if (long) terra::nlyr(x) else 1)
  x <- .wri_shrink(x, per_layer, method = shrink)
  wide <- .wri_cells_df(x)
  # snap centres to the grid: removes floating-point noise that geom_raster
  # would read as uneven spacing
  rs <- terra::res(x)
  e <- terra::ext(x)
  wide$x <- e[1] + (round((wide$x - e[1]) / rs[1] - 0.5) + 0.5) * rs[1]
  wide$y <- e[3] + (round((wide$y - e[3]) / rs[2] - 0.5) + 0.5) * rs[2]
  vals <- as.matrix(wide[, -(1:2), drop = FALSE])
  vals[!is.finite(vals)] <- NA
  if (!long) {
    keep <- rowSums(!is.na(vals)) > 0
    out <- data.frame(x = wide$x[keep], y = wide$y[keep])
    for (i in seq_along(nms)) out[[nms[i]]] <- vals[keep, i]
    return(out)
  }
  parts <- lapply(seq_along(nms), function(i) {
    ok <- !is.na(vals[, i])
    d <- data.frame(x = wide$x[ok], y = wide$y[ok],
                    layer = rep(nms[i], sum(ok)), value = vals[ok, i],
                    stringsAsFactors = FALSE)
    .wri_grid_anchors(d, rs)
  })
  out <- do.call(rbind, parts)
  if (is.null(out)) {
    out <- data.frame(x = numeric(), y = numeric(), layer = character(),
                      value = numeric())
  }
  out
}

#' Reduce a raster to at most `max_cells` cells per layer
#'
#' In-memory rasters are averaged (NA-aware), file/remote-backed ones are
#' read on a regular sample grid so only the needed blocks are fetched.
#' @keywords internal
#' @noRd
.wri_shrink <- function(x, max_cells, method = c("mean", "sample")) {
  method <- match.arg(method)
  if (terra::ncell(x) <= max_cells) return(x)
  nms <- names(x)
  fact <- ceiling(sqrt(terra::ncell(x) / max_cells))
  # "sample" keeps the value distribution intact (averaging blocks narrows
  # it), which matters for histograms; "mean" looks better on maps.
  x <- if (method == "mean" && all(terra::inMemory(x))) {
    terra::aggregate(x, fact = fact, fun = "mean", na.rm = TRUE)
  } else {
    terra::spatSample(x, size = max_cells, method = "regular",
                      as.raster = TRUE)
  }
  names(x) <- nms
  x
}

#' Add transparent NA "anchor" cells for empty grid columns / rows
#'
#' geom_raster needs evenly spaced x and y; after NA cells are dropped a
#' column or row with no data leaves a gap that it reports as uneven
#' spacing. One NA cell per missing column/row restores the regular grid
#' (NA cells are drawn transparent).
#' @keywords internal
#' @noRd
.wri_grid_anchors <- function(d, rs) {
  if (nrow(d) < 2L) return(d)
  fill_gaps <- function(v, step) {
    u <- sort(unique(v))
    full <- u[1] + seq(0, round((u[length(u)] - u[1]) / step)) * step
    full[!.wri_near_any(full, u, step / 10)]
  }
  mx <- fill_gaps(d$x, rs[1])
  my <- fill_gaps(d$y, rs[2])
  if (!length(mx) && !length(my)) return(d)
  # copy the first row (keeps column types, e.g. factor values), then blank it
  add <- d[rep(1L, length(mx) + length(my)), , drop = FALSE]
  add$x <- c(mx, rep(d$x[1], length(my)))
  add$y <- c(rep(d$y[1], length(mx)), my)
  add$value <- NA
  out <- rbind(d, add)
  rownames(out) <- NULL
  out
}

#' Which of `a` lie within `tol` of some element of sorted `b`
#' @keywords internal
#' @noRd
.wri_near_any <- function(a, b, tol) {
  i <- findInterval(a, b)
  lo <- abs(a - b[pmax(i, 1L)]) <= tol
  hi <- abs(a - b[pmin(i + 1L, length(b))]) <= tol
  lo | hi
}

#' Wide cell table (x, y, layers...) - via wri_as_df() when available
#' @keywords internal
#' @noRd
.wri_cells_df <- function(x) {
  as_df <- get0("wri_as_df", envir = environment(.wri_cells_df),
                mode = "function")
  out <- NULL
  if (!is.null(as_df)) {
    out <- tryCatch(
      as_df(x, xy = TRUE, na.rm = FALSE, max_cells = Inf),
      error = function(e) NULL
    )
    ok <- is.data.frame(out) && ncol(out) == terra::nlyr(x) + 2L &&
      identical(names(out)[1:2], c("x", "y")) &&
      nrow(out) == terra::ncell(x)
    if (!ok) out <- NULL
  }
  if (is.null(out)) {
    out <- terra::as.data.frame(x, xy = TRUE, na.rm = FALSE)
  }
  out
}

#' Cell size (dx, dy) of a regular grid stored as cell centres
#' @keywords internal
#' @noRd
.wri_df_cellsize <- function(df) {
  step <- function(v) {
    u <- sort(unique(v))
    if (length(u) < 2L) return(NA_real_)
    min(diff(u))
  }
  s <- c(step(df$x), step(df$y))
  if (is.na(s[1])) s[1] <- s[2]
  if (is.na(s[2])) s[2] <- s[1]
  s[is.na(s)] <- 90
  s
}

#' SpatVector -> data.frame of paths for geom_path / geom_polygon
#'
#' One `group` per ring (polygons, incl. holes) or line part; polygon rings
#' are closed. Points come back with group = feature.
#' @param v SpatVector (or NULL).
#' @return data.frame: x, y, feature, part, hole, group (NULL for NULL).
#' @keywords internal
#' @noRd
.wri_vect_df <- function(v) {
  if (is.null(v)) return(NULL)
  if (!inherits(v, "SpatVector")) {
    stop("Expected a SpatVector.", call. = FALSE)
  }
  empty <- data.frame(x = numeric(), y = numeric(), feature = integer(),
                      part = integer(), hole = integer(), group = integer())
  if (!nrow(v)) return(empty)
  g <- terra::geom(v)
  if (!nrow(g)) return(empty)
  hole <- if ("hole" %in% colnames(g)) g[, "hole"] else rep(0, nrow(g))
  key <- paste(g[, "geom"], g[, "part"], hole, sep = "_")
  out <- data.frame(x = g[, "x"], y = g[, "y"],
                    feature = as.integer(g[, "geom"]),
                    part = as.integer(g[, "part"]),
                    hole = as.integer(hole),
                    group = match(key, unique(key)))
  if (terra::geomtype(v) == "polygons") {
    # close every ring (terra may or may not repeat the first vertex)
    rings <- split(out, out$group)
    rings <- lapply(rings, function(d) {
      k <- nrow(d)
      if (k > 1L && (d$x[1] != d$x[k] || d$y[1] != d$y[k])) {
        d <- d[c(seq_len(k), 1L), , drop = FALSE]
      }
      d
    })
    out <- do.call(rbind, rings)
  }
  rownames(out) <- NULL
  out
}

# -----------------------------------------------------------------------------
# Cross-module adapters (thin wrappers so tests can mock one place)
# -----------------------------------------------------------------------------

#' Turn the `x` argument of a map function into a SpatRaster
#' @keywords internal
#' @noRd
.wri_viz_raster <- function(x, aoi = NULL, aoi_crs = NULL, res = "auto",
                            what = "wri_map", single = TRUE) {
  if (inherits(x, "SpatRaster")) {
    if (terra::nlyr(x) < 1L) stop("`x` has no layers.", call. = FALSE)
    if (single && terra::nlyr(x) > 1L) {
      warning(what, "() maps one layer; using the first ('", names(x)[1],
              "') of ", terra::nlyr(x), ". Use wri_map_grid() to map all.",
              call. = FALSE)
      x <- x[[1]]
    }
    return(x)
  }
  if (is.data.frame(x) && "id" %in% names(x)) x <- as.character(x$id)
  if (is.character(x) && length(x) >= 1L && !anyNA(x) && all(nzchar(x))) {
    if (single && length(x) > 1L) {
      stop(what, "() maps one layer but got ", length(x), " ids.\n",
           "Use wri_map_grid() for several layers.", call. = FALSE)
    }
    # Canonical ids ("wri_score" -> "WRI_score"): value ranges, labels and
    # benchmarks are all keyed by the exact catalog id. Unknown ids get the
    # catalog's "Did you mean" error before anything is downloaded.
    resolve <- get0(".wri_resolve_ids", envir = environment(.wri_viz_raster),
                    mode = "function")
    if (!is.null(resolve)) x <- resolve(x, arg = "x")
    x <- unique(x) # wri_get() drops duplicates too; keep names aligned
    r <- .wri_viz_fetch(x, aoi = aoi, aoi_crs = aoi_crs, res = res)
    names(r) <- x
    return(r)
  }
  stop("`x` must be a WRI layer id (see wri_layers()) or a terra ",
       "SpatRaster, not ", class(x)[1], ".", call. = FALSE)
}

#' Fetch one or more layers for plotting (module C)
#' @keywords internal
#' @noRd
.wri_viz_fetch <- function(ids, aoi = NULL, aoi_crs = NULL, res = "auto") {
  if (length(ids) == 1L) {
    get_layer(ids, aoi = aoi, aoi_crs = aoi_crs, res = res)
  } else {
    wri_get(ids, aoi = aoi, aoi_crs = aoi_crs, res = res, quiet = TRUE)
  }
}

#' AOI as a SpatVector for drawing (NULL passes through)
#' @keywords internal
#' @noRd
.wri_viz_aoi <- function(aoi, aoi_crs = NULL) {
  if (is.null(aoi)) return(NULL)
  if (inherits(aoi, "SpatVector")) return(aoi)
  if (inherits(aoi, "SpatRaster")) {
    return(terra::as.polygons(terra::ext(aoi), crs = terra::crs(aoi)))
  }
  if (is.numeric(aoi)) {
    if (length(aoi) != 4L || anyNA(aoi) || aoi[1] >= aoi[3] ||
        aoi[2] >= aoi[4]) {
      stop("A numeric `aoi` must be c(xmin, ymin, xmax, ymax).",
           call. = FALSE)
    }
    crs <- aoi_crs %||% if (all(abs(aoi) <= 180)) "EPSG:4326" else
      .wri_grid$crs
    if (is.numeric(crs)) crs <- paste0("EPSG:", crs)
    return(terra::as.polygons(terra::ext(aoi[c(1, 3, 2, 4)]), crs = crs))
  }
  if (inherits(aoi, "SpatExtent")) {
    return(terra::as.polygons(aoi, crs = aoi_crs %||% .wri_grid$crs))
  }
  .wri_as_spatvector(aoi, aoi_crs = aoi_crs)
}

#' Bundled boundaries (module B) or NULL with a warning
#' @keywords internal
#' @noRd
.wri_viz_boundaries <- function(level) {
  tryCatch(
    wri_boundaries(level = level),
    error = function(e) {
      warning("Could not draw ", level, " boundaries: ", conditionMessage(e),
              call. = FALSE)
      NULL
    }
  )
}

#' The WRI study area outline in the map CRS (module B), or NULL
#' @keywords internal
#' @noRd
.wri_viz_study_area <- function(crs) {
  tryCatch(
    terra::project(wri_study_area(), crs),
    error = function(e) NULL
  )
}

#' West-wide median of layer ids (NA when unknown)
#' @keywords internal
#' @noRd
.wri_viz_west_median <- function(ids) {
  b <- tryCatch(wri_benchmarks(), error = function(e) NULL)
  if (!is.data.frame(b)) {
    b <- tryCatch(
      utils::read.csv(.wri_extdata("wri_benchmarks.csv"),
                      stringsAsFactors = FALSE),
      error = function(e) NULL
    )
  }
  if (!is.data.frame(b) || !all(c("id", "median") %in% names(b))) {
    return(rep(NA_real_, length(ids)))
  }
  as.numeric(b$median[match(ids, b$id)])
}

# -----------------------------------------------------------------------------
# Small helpers
# -----------------------------------------------------------------------------

#' Place name(s) for subtitles
#' @keywords internal
#' @noRd
.wri_place_name <- function(aoi, fetched = FALSE) {
  if (is.null(aoi)) {
    return(if (fetched) "Western US, British Columbia and Yukon" else NULL)
  }
  if (is.character(aoi) && !any(file.exists(aoi))) {
    return(paste(aoi, collapse = ", "))
  }
  if (inherits(aoi, "SpatVector") && "name" %in% names(aoi)) {
    nm <- unique(as.character(aoi$name))
    nm <- nm[!is.na(nm)]
    if (length(nm) > 3L) nm <- c(nm[1:3], "...")
    if (length(nm)) return(paste(nm, collapse = ", "))
  }
  NULL
}

#' Mean of a layer: exact for in-memory rasters, else from drawn cells
#' @keywords internal
#' @noRd
.wri_layer_mean <- function(r, drawn) {
  if (all(terra::inMemory(r))) {
    m <- terra::global(r[[1]], "mean", na.rm = TRUE)[1, 1]
    if (is.finite(m)) return(m)
  }
  mean(drawn, na.rm = TRUE)
}

#' Colour limits from a `limits` argument
#' @keywords internal
#' @noRd
.wri_resolve_limits <- function(limits, values, vr = NULL) {
  if (is.character(limits)) {
    if (!(identical(limits, "full") || identical(limits, "fixed"))) {
      stop("`limits` must be NULL, \"full\" or two numbers.", call. = FALSE)
    }
    if (is.null(vr)) {
      return(.wri_nice_limits(values))
    }
    return(vr)
  }
  if (!is.null(limits)) {
    .wri_check_limits(limits)
    return(limits)
  }
  q <- stats::quantile(values, c(0.02, 0.98), na.rm = TRUE, names = FALSE)
  .wri_nice_limits(q, bound = vr)
}

#' Legend breaks: 5ish pretty values inside the limits
#' @keywords internal
#' @noRd
.wri_breaks <- function(lims) {
  b <- pretty(lims, n = 4)
  b[b >= lims[1] - 1e-9 & b <= lims[2] + 1e-9]
}

#' Legend title "<short label> (0-100), higher = more resilient"
#' @keywords internal
#' @noRd
.wri_legend_title <- function(id, short, vr) {
  if (is.null(vr)) return(short)
  paste0(short, " (", .wri_num(vr[1], scale_max = vr[2]), "\u2013",
             .wri_num(vr[2], scale_max = vr[2]),
         "), higher = more resilient")
}

#' Signed labels for difference legends ("+5", "0", "-5")
#' @keywords internal
#' @noRd
.wri_signed <- function(b, scale_max = NULL) {
  big <- is.null(scale_max) || is.na(scale_max) || scale_max > 1.5
  # ggplot2 can pass NA for breaks outside the limits: keep them NA
  top <- if (any(is.finite(b))) max(abs(b[is.finite(b)])) else 0
  s <- if (big) .wri_num(b, digits = if (top < 5) 1L else 0L) else
    .wri_num(b, digits = 2L)
  s <- ifelse(!is.na(b) & b > 0, paste0("+", s), s)
  s[is.na(b)] <- NA_character_
  s
}

#' Cut values into classes for classified maps
#'
#' * `classify = TRUE` / `"west"`: West-relative fifths. Breaks are the
#'   layer's West-wide 20th, 40th, 60th and 80th percentiles, interpolated
#'   linearly between the stored benchmark quantiles (min, q10, q25,
#'   median, q75, q90, max) - see [.wri_viz_west_quintiles()]. Falls back to
#'   `"absolute"` (with a message) when the layer has no benchmark.
#' * `"absolute"`: five equal bands of the valid range (0-20-...-100 or
#'   0-0.2-...-1); equal bands of the data range for non-WRI layers.
#' * numeric: user breaks; values below the first or above the last break
#'   get open end classes ("Below b1", "Above bn") rather than NA.
#' The factor carries attribute "scheme" ("west", "absolute", "breaks").
#' @keywords internal
#' @noRd
.wri_classes <- function(v, classify, vr, west = NULL) {
  top <- if (is.null(vr)) NULL else vr[2]
  scheme <- if (is.numeric(classify)) "breaks" else
    if (identical(classify, "absolute")) "absolute" else "west"
  if (scheme == "west" && (is.null(west) || length(west) != 4L ||
                           anyNA(west) || any(diff(west) <= 0))) {
    if (!is.null(top)) {
      message("No West-wide benchmark for this layer; classifying on the ",
              "absolute 0\u2013", .wri_num(top, scale_max = top),
              " scale instead.")
    }
    scheme <- "absolute"
  }
  if (scheme == "west") {
    br <- c(-Inf, west, Inf)
    # enough decimals that neighbouring edges print differently
    digits <- if (is.null(top) || top > 1.5) 0:2 else 2:4
    for (dg in digits) {
      e <- .wri_num(west, digits = dg)
      if (!anyDuplicated(e)) break
    }
    labs <- c(
      paste0("Lowest fifth of the West (below ", e[1], ")"),
      paste0("Second fifth (", e[1], "\u2013", e[2], ")"),
      paste0("Middle fifth (", e[2], "\u2013", e[3], ")"),
      paste0("Fourth fifth (", e[3], "\u2013", e[4], ")"),
      paste0("Highest fifth of the West (above ", e[4], ")")
    )
  } else if (scheme == "absolute") {
    if (is.null(top)) {
      rng <- range(v, na.rm = TRUE)
      if (!all(is.finite(rng))) rng <- c(0, 1)
      if (rng[1] == rng[2]) rng <- rng + c(-0.5, 0.5) # constant layer
      br <- seq(rng[1], rng[2], length.out = 6)
    } else {
      br <- seq(0, top, length.out = 6)
    }
    labs <- c("Very low", "Low", "Moderate", "High", "Very high")
    if (!is.null(top)) {
      edges <- .wri_num(br, scale_max = top)
      labs <- paste0(labs, " (", edges[-6], "\u2013", edges[-1], ")")
    }
  } else {
    br <- sort(unique(as.numeric(classify)))
    if (length(br) < 2L || anyNA(br)) {
      stop("`classify` breaks need at least two distinct numbers.",
           call. = FALSE)
    }
    e <- .wri_num(br, scale_max = top %||% max(abs(br)))
    labs <- paste0(e[-length(e)], "\u2013", e[-1])
    # Values outside the user's breaks get open end classes ("Below 40",
    # "Above 80") so they are not drawn as no data.
    k <- as.integer(cut(v, breaks = br, include.lowest = TRUE))
    lo <- !is.na(v) & v < br[1]
    hi <- !is.na(v) & v > br[length(br)]
    if (any(lo)) {
      labs <- c(paste0("Below ", e[1]), labs)
      k <- k + 1L
      k[lo] <- 1L
    }
    if (any(hi)) {
      labs <- c(labs, paste0("Above ", e[length(e)]))
      k[hi] <- length(labs)
    }
    out <- factor(labs[k], levels = labs)
    attr(out, "scheme") <- scheme
    return(out)
  }
  out <- cut(v, breaks = br, labels = labs, include.lowest = TRUE)
  attr(out, "scheme") <- scheme
  out
}

#' West-wide quintile breaks (20/40/60/80th percentiles) of a layer
#'
#' The benchmark table stores min, q10, q25, median, q75, q90 and max of
#' each layer's West-wide distribution. The 20th-80th percentiles are
#' interpolated linearly between those (e.g. q20 = q10 + (q25 - q10) x
#' 10/15). NULL when the layer has no benchmark.
#' @keywords internal
#' @noRd
.wri_viz_west_quintiles <- function(id) {
  b <- tryCatch(wri_benchmarks(), error = function(e) NULL)
  if (!is.data.frame(b)) {
    b <- tryCatch(
      utils::read.csv(.wri_extdata("wri_benchmarks.csv"),
                      stringsAsFactors = FALSE),
      error = function(e) NULL
    )
  }
  cols <- c("min", "q10", "q25", "median", "q75", "q90", "max")
  if (!is.data.frame(b) || !all(c("id", cols) %in% names(b))) return(NULL)
  i <- match(id, b$id)
  if (is.na(i)) return(NULL)
  q <- as.numeric(unlist(b[i, cols]))
  p <- c(0, 0.10, 0.25, 0.50, 0.75, 0.90, 1)
  ok <- is.finite(q)
  if (sum(ok) < 2L || any(diff(q[ok]) < 0)) return(NULL)
  stats::approx(p[ok], q[ok], xout = c(0.2, 0.4, 0.6, 0.8), ties = mean)$y
}

#' @keywords internal
#' @noRd
.wri_check_flag <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop("`", arg, "` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Maps take continuous palettes only
#' @keywords internal
#' @noRd
.wri_check_map_palette <- function(palette) {
  ok <- c("wri", "viridis", "mako", "inferno", "diverging")
  if (!is.character(palette) || length(palette) != 1L ||
      !palette %in% ok) {
    stop("`palette` must be one of: ", paste0("\"", ok, "\"",
                                              collapse = ", "), ".",
         call. = FALSE)
  }
  invisible(TRUE)
}

#' @keywords internal
#' @noRd
.wri_check_max_cells <- function(max_cells, min = 100) {
  # The map functions pass min = 1e4: .wri_raster_df() draws at least 1e4
  # cells per layer (coarser maps are unreadable), so smaller values could
  # not be honoured there. Other callers keep the default floor of 100.
  if (!is.numeric(max_cells) || length(max_cells) != 1L ||
      is.na(max_cells) || max_cells < min) {
    stop("`max_cells` must be a single number >= ",
         format(min, scientific = FALSE), ".", call. = FALSE)
  }
  invisible(TRUE)
}

#' Convert a ggplot to a grob without leaving a graphics device behind
#'
#' `ggplot2::ggplotGrob()` needs an open device to measure text. When none is
#' open it silently starts the default one, which in a non-interactive session
#' writes `Rplots.pdf` into the working directory. Measure on a throw-away null
#' PDF device instead and close it again.
#' @param p A ggplot.
#' @keywords internal
#' @noRd
.wri_grob <- function(p) {
  if (grDevices::dev.cur() == 1L) {
    grDevices::pdf(NULL)
    dev <- grDevices::dev.cur()
    on.exit(grDevices::dev.off(dev), add = TRUE)
  }
  ggplot2::ggplotGrob(p)
}
