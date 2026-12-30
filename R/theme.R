# =============================================================================
# ggplot2 theme and shared label/caption helpers for firex plots
# =============================================================================

#' The firex ggplot2 theme
#'
#' A quiet theme for WRI charts and maps: text in near-black and gray inks,
#' hairline recessive grid, no panel border, titles aligned with the plot's
#' left edge. With `map = TRUE` axes and grid are removed and the legend is a
#' horizontal bar under the map.
#'
#' @param base_size Base font size in points.
#' @param map Logical; `TRUE` for maps (no axes, no grid, legend at the
#'   bottom).
#' @param base_family Base font family (`""` = the device default sans).
#'
#' @return A ggplot2 theme object.
#'
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   ggplot2::ggplot(datasets::mtcars, ggplot2::aes(wt, mpg)) +
#'     ggplot2::geom_point(colour = wri_palette("domains")[[1]]) +
#'     ggplot2::labs(title = "Heavier cars use more fuel") +
#'     theme_wri()
#' }
#' @family visualization
#' @export
theme_wri <- function(base_size = 11, map = FALSE, base_family = "") {
  if (!is.numeric(base_size) || length(base_size) != 1L ||
      !is.finite(base_size) || base_size <= 0) {
    stop("`base_size` must be a single positive number of points.",
         call. = FALSE)
  }
  if (!is.logical(map) || length(map) != 1L || is.na(map)) {
    stop("`map` must be TRUE or FALSE.", call. = FALSE)
  }
  ink <- .wri_ink
  # A hairline in ggplot2 linewidth units (mm): ~0.3 pt at 300 dpi.
  hair <- 0.3

  th <- ggplot2::theme_minimal(base_size = base_size,
                               base_family = base_family) +
    ggplot2::theme(
      text = ggplot2::element_text(colour = ink$text),
      plot.title = ggplot2::element_text(
        size = ggplot2::rel(1.25), face = "bold", colour = ink$text,
        hjust = 0, margin = ggplot2::margin(b = base_size * 0.35)
      ),
      plot.subtitle = ggplot2::element_text(
        size = ggplot2::rel(0.95), colour = ink$muted, hjust = 0,
        lineheight = 1.15, margin = ggplot2::margin(b = base_size * 0.9)
      ),
      plot.caption = ggplot2::element_text(
        size = ggplot2::rel(0.75), colour = ink$muted, hjust = 0,
        lineheight = 1.15, margin = ggplot2::margin(t = base_size * 0.9)
      ),
      plot.title.position = "plot",
      plot.caption.position = "plot",
      plot.margin = ggplot2::margin(base_size, base_size, base_size * 0.7,
                                    base_size),
      plot.background = ggplot2::element_rect(fill = ink$surface,
                                              colour = NA),
      panel.background = ggplot2::element_rect(fill = ink$surface,
                                               colour = NA),
      panel.grid.major = ggplot2::element_line(colour = ink$grid,
                                               linewidth = hair),
      panel.grid.minor = ggplot2::element_blank(),
      axis.text = ggplot2::element_text(colour = ink$muted,
                                        size = ggplot2::rel(0.85)),
      axis.title = ggplot2::element_text(colour = ink$muted,
                                         size = ggplot2::rel(0.85)),
      axis.ticks = ggplot2::element_blank(),
      axis.line = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(
        colour = ink$text, face = "bold", hjust = 0,
        size = ggplot2::rel(0.9),
        margin = ggplot2::margin(b = base_size * 0.3, t = base_size * 0.3)
      ),
      strip.background = ggplot2::element_blank(),
      legend.title = ggplot2::element_text(colour = ink$muted,
                                           size = ggplot2::rel(0.85)),
      legend.text = ggplot2::element_text(colour = ink$muted,
                                          size = ggplot2::rel(0.8)),
      legend.key = ggplot2::element_blank(),
      legend.background = ggplot2::element_blank(),
      panel.spacing = ggplot2::unit(base_size * 0.9, "pt")
    )

  if (isTRUE(map)) {
    th <- th + ggplot2::theme(
      axis.text = ggplot2::element_blank(),
      axis.title = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_blank(),
      legend.position = "bottom",
      legend.direction = "horizontal",
      legend.title = ggplot2::element_text(
        colour = ink$muted, size = ggplot2::rel(0.85),
        margin = ggplot2::margin(b = base_size * 0.3)
      ),
      legend.justification = "left",
      legend.key.width = ggplot2::unit(base_size * 3.6, "pt"),
      legend.key.height = ggplot2::unit(base_size * 0.7, "pt"),
      legend.margin = ggplot2::margin(t = 0, l = 0)
    )
    # ggplot2 >= 3.5 positions legend titles through the theme; older
    # versions do it per guide (see .wri_colourbar()).
    if (.wri_gg_at_least("3.5.0")) {
      th <- th + ggplot2::theme(legend.title.position = "top")
    }
  }
  th
}

#' Is the installed ggplot2 at least a given version?
#' @keywords internal
#' @noRd
.wri_gg_at_least <- function(version) {
  utils::packageVersion("ggplot2") >= version
}

#' A slim horizontal colour bar guide with the title on top
#' @keywords internal
#' @noRd
.wri_colourbar <- function(...) {
  if (.wri_gg_at_least("3.5.0")) {
    ggplot2::guide_colourbar(
      theme = ggplot2::theme(legend.title.position = "top"), ...
    )
  } else {
    ggplot2::guide_colourbar(title.position = "top", ...)
  }
}

#' A horizontal legend guide (discrete keys) with the title on top
#' @keywords internal
#' @noRd
.wri_legend_guide <- function(...) {
  if (.wri_gg_at_least("3.5.0")) {
    ggplot2::guide_legend(
      theme = ggplot2::theme(legend.title.position = "top"), ...
    )
  } else {
    ggplot2::guide_legend(title.position = "top", ...)
  }
}

# -----------------------------------------------------------------------------
# Label / caption / number helpers shared by map.R and plots.R
# -----------------------------------------------------------------------------

#' Human labels for layer ids, with graceful fallback
#'
#' Looks labels up in the catalog dictionary (module A). Synthetic ids like
#' "sense_of_place_domain_score" get domain labels; anything unknown (e.g. a
#' user raster named "lyr.1") is returned unchanged.
#'
#' @param ids Character vector of layer ids.
#' @param short Logical; prefer the short label (<= 28 chars, for facets).
#' @keywords internal
#' @noRd
.wri_viz_label <- function(ids, short = FALSE) {
  ids <- as.character(ids)
  out <- ids
  if (!length(ids)) return(out)
  cat_df <- tryCatch(.wri_catalog(), error = function(e) NULL)
  if (is.data.frame(cat_df) && "id" %in% names(cat_df)) {
    col <- if (short && "short_label" %in% names(cat_df)) "short_label" else
      "label"
    if (col %in% names(cat_df)) {
      hit <- match(ids, cat_df$id)
      lab <- as.character(cat_df[[col]][hit])
      use <- !is.na(hit) & !is.na(lab) & nzchar(lab)
      out[use] <- lab[use]
    }
  } else {
    lab <- vapply(ids, function(i) {
      tryCatch(as.character(.wri_layer_label(i))[1], error = function(e) i)
    }, character(1))
    use <- !is.na(lab) & nzchar(lab)
    out[use] <- lab[use]
  }
  # Domain scores read best as just the domain ("Water") in short labels
  if (short) {
    ds <- grepl("_domain_score$", ids)
    out[ds] <- vapply(ids[ds], .wri_guess_label, character(1), short = TRUE)
  }
  # Fallbacks for ids the catalog does not know
  todo <- out == ids
  if (any(todo)) {
    out[todo] <- vapply(ids[todo], .wri_guess_label, character(1),
                        short = short)
  }
  unname(out)
}

#' Build a readable label from an id pattern (no catalog needed)
#' @keywords internal
#' @noRd
.wri_guess_label <- function(id, short = FALSE) {
  if (identical(id, "WRI_score")) return("WRI score")
  doms <- c(.wri_domain_labels, .wri_subdomain_labels,
            sense_of_place_iconic_places = "Iconic places",
            sense_of_place_iconic_species = "Iconic species")
  # longest prefix first so sense_of_place_iconic_* wins over sense_of_place
  keys <- names(doms)[order(-nchar(names(doms)))]
  for (k in keys) {
    if (startsWith(id, paste0(k, "_"))) {
      rest <- substring(id, nchar(k) + 2L)
      dom <- doms[[k]]
      if (rest == "domain_score") {
        return(if (short) dom else paste0(dom, " domain score"))
      }
      dim <- .wri_dimension_labels[rest]
      if (!is.na(dim)) return(paste0(dom, " \u2014 ", tolower(dim)))
      return(paste0(dom, " \u2014 ", gsub("_", " ", rest)))
    }
  }
  id
}

#' Catalog row fields for ids (units/short label), NULL-safe
#' @keywords internal
#' @noRd
.wri_viz_is_layer <- function(ids) {
  cat_df <- tryCatch(.wri_catalog(), error = function(e) NULL)
  if (is.data.frame(cat_df) && "id" %in% names(cat_df)) {
    return(ids %in% cat_df$id)
  }
  # Without a catalog, recognise ids by their naming convention.
  ids == "WRI_score" |
    grepl(paste0("^(", paste(.wri_domain_ids, collapse = "|"), ")_"), ids)
}

#' Units phrase for a layer id ("0-100" or "0-1")
#' @keywords internal
#' @noRd
.wri_range_phrase <- function(id) {
  r <- .wri_value_range(id)
  if (is.matrix(r)) r <- r[1, ]
  paste0(.wri_num(r[1], scale_max = r[2]), "\u2013",
         .wri_num(r[2], scale_max = r[2]))
}

#' Source caption for one or more layer ids
#' @keywords internal
#' @noRd
.wri_caption <- function(ids = NULL, extra = NULL) {
  ids <- unique(ids[!is.na(ids) & nzchar(ids)])
  src <- "Data: Wildfire Resilience Index (NCEAS)"
  if (length(ids) == 1L) {
    src <- paste0(src, ", layer ", ids)
  } else if (length(ids) > 1L && length(ids) <= 3L) {
    src <- paste0(src, ", layers ", paste(ids, collapse = ", "))
  } else if (length(ids) > 3L) {
    src <- paste0(src, ", ", length(ids), " layers")
  }
  paste(c(extra, src), collapse = "\n")
}

#' Format numbers for labels: whole numbers on 0-100, 2 decimals on 0-1
#' @keywords internal
#' @noRd
.wri_num <- function(v, scale_max = NULL, digits = NULL) {
  if (is.null(digits)) {
    big <- if (is.null(scale_max)) {
      any(!is.na(v)) && max(abs(v), na.rm = TRUE) > 1.5
    } else scale_max > 1.5
    if (!is.finite(big) || is.na(big)) big <- FALSE
    digits <- if (big) 0L else 2L
  }
  out <- formatC(round(v, digits), format = "f", digits = digits,
                 big.mark = ",")
  out <- sub("^-(0(\\.0+)?)$", "\\1", out) # no "-0"
  out[is.na(v)] <- "NA"
  out
}

#' Nice, round limits around a range of values
#'
#' A constant range is widened on the layer's own scale (5% of `bound`, e.g.
#' 5 points on 0-100 or 0.05 on 0-1) so legend labels stay distinct.
#' @keywords internal
#' @noRd
.wri_nice_limits <- function(r, bound = NULL) {
  r <- r[is.finite(r)]
  if (!length(r)) return(bound %||% c(0, 1))
  r <- range(r)
  if (r[1] == r[2]) {
    pad <- if (!is.null(bound)) 0.05 * diff(bound) else
      max(abs(r[1]) * 0.1, 0.05)
    r <- r + c(-0.5, 0.5) * pad
  }
  p <- pretty(r, n = 5)
  step <- p[2] - p[1]
  lim <- c(floor(r[1] / step) * step, ceiling(r[2] / step) * step)
  if (!is.null(bound)) lim <- c(max(lim[1], bound[1]), min(lim[2], bound[2]))
  lim
}

#' Wrap long subtitles (each paragraph separately); NA -> NULL
#' @keywords internal
#' @noRd
.wri_wrap <- function(x, width = 95) {
  if (is.null(x) || (length(x) == 1L && is.na(x))) return(NULL)
  paras <- strsplit(paste(x, collapse = " "), "\n", fixed = TRUE)[[1]]
  paste(vapply(paras, function(p) paste(strwrap(p, width = width),
                                        collapse = "\n"), character(1)),
        collapse = "\n")
}
