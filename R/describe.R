# =============================================================================
# Describe & navigate the index hierarchy (module A)
#
# The hierarchy follows the WRI formulas (wri-public templates_and_functions/
# score_calculation_template.R):
#   WRI_score       = mean of the domain scores
#   domain_score    = 100 x mean(status, resilience)
#   resilience      = 1 - (1 - resistance) x (1 - recovery)
#   status/resist./recovery = mean of their indicators
# so a layer's parent is the layer its values feed into. Recovery aggregates
# are not published, so recovery indicators hang directly off resilience.
# =============================================================================

#' Parent id of every catalog row (NA for the index)
#' @keywords internal
#' @noRd
.wri_parent_ids <- function(catalog) {
  grp <- paste(catalog$domain, catalog$subdomain)
  index_id <- catalog$id[catalog$level %in% "index"][1]
  find <- function(g, dim) {
    hit <- catalog$id[grp == g & catalog$level %in% c("domain", "dimension") &
                    catalog$dimension %in% dim]
    if (length(hit)) hit[1] else NA_character_
  }
  vapply(seq_len(nrow(catalog)), function(i) {
    lv <- catalog$level[i]
    d <- catalog$dimension[i]
    g <- grp[i]
    if (is.na(lv) || lv == "index") return(NA_character_)
    if (lv == "domain") return(index_id)
    ds <- find(g, "domain_score")
    if (lv == "dimension") {
      if (d %in% c("resistance", "recovery")) {
        r <- find(g, "resilience")
        return(if (is.na(r)) ds else r)
      }
      return(ds)
    }
    # Indicators: their own dimension aggregate when published, otherwise the
    # aggregate their dimension feeds (resilience for resistance/recovery).
    agg <- find(g, d)
    if (!is.na(agg)) return(agg)
    if (d %in% c("resistance", "recovery")) {
      r <- find(g, "resilience")
      if (!is.na(r)) return(r)
    }
    ds
  }, character(1))
}

#' Hierarchy edges (parent, child, level of the child)
#' @keywords internal
#' @noRd
.wri_edges <- function(catalog = .wri_catalog(), include_experimental = FALSE) {
  if (!include_experimental) catalog <- catalog[!catalog$experimental, , drop = FALSE]
  parent <- .wri_parent_ids(catalog)
  keep <- !is.na(parent)
  data.frame(parent = parent[keep], child = catalog$id[keep], level = catalog$level[keep],
             stringsAsFactors = FALSE)
}

#' Navigate the WRI hierarchy
#'
#' `wri_parent()` gives the layer each layer feeds into (an indicator's
#' dimension aggregate, a dimension's domain score, a domain score's WRI
#' score). `wri_children()` gives the layers one level down, or every
#' descendant with `recursive = TRUE` - handy for fetching a whole domain.
#'
#' The hierarchy follows the WRI formulas: a domain score is the mean of
#' status and resilience; resilience combines resistance and recovery;
#' status, resistance and recovery average their indicators. Recovery
#' aggregates are not published, so recovery indicators are children of
#' resilience. The two sense-of-place sub-domain scores are both children of
#' `WRI_score`.
#'
#' @param id Layer id(s). Case-insensitive; unknown ids error with
#'   suggestions.
#' @param recursive Logical. Return all descendants, not just direct
#'   children.
#' @param include_experimental Logical. Include experimental layers.
#'
#' @return `wri_parent()`: a character vector the same length as `id`
#'   (`NA` for `WRI_score`). `wri_children()`: a character vector of child ids
#'   in catalog order (empty for indicators).
#'
#' @examples
#' wri_children("water_domain_score")
#' wri_children("water_domain_score", recursive = TRUE)
#' wri_parent("water_resistance_drought_plans")
#' wri_parent(c("WRI_score", "species_status"))
#'
#' @family discover
#' @export
wri_children <- function(id, recursive = FALSE, include_experimental = FALSE) {
  catalog <- .wri_catalog()
  id <- .wri_resolve_ids(id, catalog = catalog)
  edges <- .wri_edges(catalog, include_experimental = include_experimental)
  out <- character()
  frontier <- id
  repeat {
    kids <- edges$child[edges$parent %in% frontier]
    kids <- setdiff(kids, out)
    if (!length(kids)) break
    out <- c(out, kids)
    if (!isTRUE(recursive)) break
    frontier <- kids
  }
  catalog$id[catalog$id %in% out]
}

#' @rdname wri_children
#' @export
wri_parent <- function(id) {
  catalog <- .wri_catalog()
  id <- .wri_resolve_ids(id, catalog = catalog)
  parents <- .wri_parent_ids(catalog)
  unname(parents[match(id, catalog$id)])
}

#' Ancestor chain of a layer, from the index down to the layer itself
#' @keywords internal
#' @noRd
.wri_lineage <- function(id, catalog = .wri_catalog()) {
  parents <- .wri_parent_ids(catalog)
  chain <- id
  cur <- id
  for (i in seq_len(10L)) {
    p <- parents[match(cur, catalog$id)]
    if (is.na(p)) break
    chain <- c(p, chain)
    cur <- p
  }
  chain
}

#' Node name used in paths and trees
#' @keywords internal
#' @noRd
.wri_node_name <- function(row) {
  switch(
    row$level,
    index = "WRI score",
    domain = if (!is.na(row$subdomain)) {
      paste0("Sense of place: ", tolower(.wri_subdomain_labels[[row$subdomain]]))
    } else {
      .wri_domain_labels[[row$domain]]
    },
    dimension = .wri_dimension_labels[[row$dimension]],
    indicator = row$short_label %||% row$id,
    row$id
  )
}

#' Plain-language formula for a layer
#' @keywords internal
#' @noRd
.wri_formula <- function(row, catalog = .wri_catalog()) {
  kids <- function(dim = NULL) {
    edges <- .wri_edges(catalog)
    k <- edges$child[edges$parent == row$id]
    if (!is.null(dim)) k <- k[catalog$dimension[match(k, catalog$id)] %in% dim &
                                catalog$level[match(k, catalog$id)] == "indicator"]
    k
  }
  list_ids <- function(k) paste(k, collapse = ", ")
  key <- if (!is.na(row$subdomain)) row$subdomain else row$domain
  if (isTRUE(row$experimental)) {
    return("Not part of the index (experimental layer); not used in any score.")
  }
  switch(
    row$level,
    index = paste(
      "WRI = mean of the 8 domain scores (0\u2013100). Sense of place enters as the",
      "mean of its iconic places and iconic species scores."
    ),
    domain = if (key %in% c("communities", "infrastructure")) {
      paste("Domain score = 100 \u00d7 resilience, inside settled areas (the status",
            "layer is only a settlement mask, so it is not averaged in).")
    } else if (key == "iconic_places") {
      # wri-public 06_score_calculation_iconic_places.R: domain_score <- resilience
      paste("Domain score = 100 \u00d7 resilience (the status layer only marks where",
            "iconic places are, so it is not averaged in).")
    } else {
      "Domain score = 100 \u00d7 mean(status, resilience), ignoring a missing part."
    },
    dimension = {
      d <- row$dimension
      if (d == "resilience") {
        rec <- kids("recovery")
        if (key %in% c("air_quality", "water")) {
          "Resilience = resistance (this domain has no recovery dimension)."
        } else {
          paste0(
            "Resilience = 1 \u2212 (1 \u2212 resistance) \u00d7 (1 \u2212 recovery); ",
            "where one is missing the other is used alone. ",
            if (length(rec)) {
              paste0("Recovery = mean of: ", list_ids(rec), ".")
            } else {
              "Its recovery inputs are not published as separate layers."
            }
          )
        }
      } else if (row$id == "infrastructure_status") {
        "Not scored: a settlement mask from the Global Human Settlement Layer."
      } else {
        k <- kids(d)
        if (length(k) == 1L) {
          paste0("Equal to its single indicator: ", k, ".")
        } else if (length(k)) {
          paste0("Mean of its ", length(k), " indicators (missing values ignored): ",
                 list_ids(k), ".")
        } else {
          "Mean of its indicators (not published as separate layers)."
        }
      }
    },
    indicator = {
      parent <- .wri_parent_ids(catalog)[match(row$id, catalog$id)]
      prow <- catalog[match(parent, catalog$id), , drop = FALSE]
      owner <- if (!is.na(row$subdomain)) {
        tolower(.wri_subdomain_labels[[row$subdomain]])
      } else {
        tolower(.wri_domain_labels[[row$domain]])
      }
      feeds <- if (identical(prow$dimension, row$dimension)) {
        paste0("; averaged with the other ", owner, " ", row$dimension,
               " indicators into ", parent, ".")
      } else if (identical(prow$dimension, "resilience")) {
        paste0("; averaged with the other ", owner, " ", row$dimension,
               " indicators, which feed ", parent, ".")
      } else {
        paste0("; it feeds ", parent, " directly.")
      }
      if (row$id == "sense_of_place_iconic_places_status_presence") {
        return(paste0("Marks where iconic places are (the iconic places status); it ",
                      "is not averaged into ", parent, ", which is 100 \u00d7 resilience."))
      }
      paste0("A rescaled 0\u20131 ", row$dimension,
             " indicator (higher = more resilient)", feeds)
    },
    ""
  )
}

#' Describe a WRI layer
#'
#' Prints a readable "card" for one or more layers: what the layer measures,
#' where it sits in the index (WRI score > domain > dimension > indicator),
#' how it is calculated, its data sources, units, file size and URL.
#'
#' @param id Layer id(s), e.g. `"water_resistance"`. Case-insensitive.
#'   Unknown ids error with "Did you mean" suggestions. A [wri_layers()]
#'   table is also accepted.
#'
#' @return The catalog row(s) for `id` as a data frame, invisibly (columns
#'   as in [wri_layers()] plus `short_label`, `source` and
#'   `higher_is_better`).
#'
#' @examples
#' wri_describe("WRI_score")
#' wri_describe("air_quality_resistance_asthma")
#' info <- wri_describe("water_resistance")
#' info$source
#'
#' @family discover
#' @export
wri_describe <- function(id) {
  catalog <- .wri_catalog()
  ids <- .wri_resolve_ids(id, catalog = catalog)
  rows <- catalog[match(ids, catalog$id), , drop = FALSE]
  rownames(rows) <- NULL
  for (i in seq_len(nrow(rows))) {
    if (i > 1L) cat("\n")
    .wri_print_card(rows[i, , drop = FALSE], catalog)
  }
  invisible(rows)
}

#' Print one layer card
#' @keywords internal
#' @noRd
.wri_print_card <- function(row, catalog) {
  sym <- .wri_symbols()
  width <- max(40L, min(getOption("width", 80L), 100L))
  txt <- function(x) .wri_text(x)
  wrap <- function(x, indent = 2L) {
    paste(strwrap(txt(x), width = width - 1L, indent = indent, exdent = indent),
          collapse = "\n")
  }
  field <- function(name, value) {
    lab <- formatC(name, width = -9L, flag = "-")
    body <- strwrap(txt(value), width = width - 13L)
    if (!length(body)) body <- ""
    cat("  ", lab, "  ", body[1], "\n", sep = "")
    for (b in body[-1]) cat(strrep(" ", 13L), b, "\n", sep = "")
  }

  title <- txt(row$label)
  cat(title, "\n", strrep(sym$rule, min(width, max(20L, nchar(title, "width")))), "\n",
      sep = "")
  if (isTRUE(row$experimental)) {
    cat(sym$warn, " Experimental: not part of the index and hidden from wri_layers() ",
        "by default.\n", sep = "")
  }
  lineage <- .wri_lineage(row$id, catalog)
  path <- vapply(lineage, function(l) {
    r <- catalog[catalog$id == l, , drop = FALSE]
    if (r$level == "domain" && !is.na(r$subdomain)) {
      # Sense of place is not a layer itself: show it as its own path step.
      return(paste0("Sense of place", sym$sep, .wri_subdomain_labels[[r$subdomain]]))
    }
    .wri_node_name(r)
  }, character(1))
  field("id", row$id)
  field("path", paste(path, collapse = sym$sep))
  field("level", paste0(row$level, sym$dot, row$units,
                        if (isTRUE(row$higher_is_better)) " (higher = more resilient)"))
  field("file", paste0(.wri_fmt_mb(row$size_mb), " Cloud-Optimized GeoTIFF", sym$dot,
                       "90 m", sym$dot, "EPSG:5070"))
  cat("\n  What it measures\n", wrap(row$description, 4L), "\n", sep = "")
  formula <- .wri_formula(row, catalog)
  if (nzchar(formula)) {
    cat("\n  How it is calculated\n", wrap(formula, 4L), "\n", sep = "")
  }
  cat("\n  Source\n", wrap(row$source, 4L), "\n\n", sep = "")
  kids <- wri_children(row$id)
  if (length(kids)) field("children", paste(kids, collapse = ", "))
  field("url", if (is.na(row$url)) "not hosted" else row$url)
  cat("  ", formatC("next", width = -9L, flag = "-"), "  ",
      "wri_get(\"", row$id, "\", aoi = <place>)\n", sep = "")
  invisible(row)
}

#' Print the structure of the Wildfire Resilience Index
#'
#' Draws the index as a tree - WRI score, domain scores, dimensions and
#' indicators - with each layer's short name and id, so you can see at a
#' glance what feeds into what. Uses box-drawing characters on UTF-8
#' consoles and plain ASCII elsewhere.
#'
#' @param domain Optional domain (or sense-of-place sub-domain) to show
#'   only that branch, e.g. `"water"` or `"Iconic species"`.
#' @param include_experimental Logical. Include experimental layers.
#'
#' @return Invisibly, a data frame of the tree's edges with columns
#'   `parent`, `child` and `level` (the child's level).
#'
#' @examples
#' wri_tree("water")
#' wri_tree("sense of place")
#' edges <- wri_tree()
#' table(edges$level)
#'
#' @family discover
#' @export
wri_tree <- function(domain = NULL, include_experimental = FALSE) {
  cat_all <- .wri_catalog()
  edges <- .wri_edges(cat_all, include_experimental = include_experimental)
  sym <- .wri_symbols()
  index_id <- cat_all$id[cat_all$level %in% "index"][1]

  # Roots to draw: the whole index, or the domain-score node(s) of a domain.
  if (is.null(domain)) {
    roots <- index_id
  } else {
    d <- .wri_match_domain(domain)
    roots <- cat_all$id[cat_all$level %in% "domain" &
                          (cat_all$domain %in% d | cat_all$subdomain %in% d)]
  }

  label_of <- function(id) {
    row <- cat_all[cat_all$id == id, , drop = FALSE]
    name <- switch(row$level,
                   domain = if (!is.na(row$subdomain)) {
                     .wri_subdomain_labels[[row$subdomain]]
                   } else .wri_domain_labels[[row$domain]],
                   .wri_node_name(row))
    paste0(.wri_text(name), "  [", id, "]")
  }
  children_of <- function(id) {
    k <- edges$child[edges$parent == id]
    cat_all$id[cat_all$id %in% k]
  }

  lines <- character()
  shown <- character()
  draw <- function(id, prefix, last) {
    lines <<- c(lines, paste0(prefix, if (last) sym$elbow else sym$tee, label_of(id)))
    shown <<- c(shown, id)
    kids <- children_of(id)
    child_prefix <- paste0(prefix, if (last) sym$blank else sym$pipe)
    for (j in seq_along(kids)) draw(kids[j], child_prefix, j == length(kids))
  }
  # Draw a set of siblings, grouping the two sense-of-place sub-domain scores
  # under one virtual "Sense of place" node (it is not a layer of its own).
  draw_siblings <- function(ids, prefix) {
    rows <- cat_all[match(ids, cat_all$id), , drop = FALSE]
    sop <- ids[rows$level %in% "domain" & !is.na(rows$subdomain)]
    items <- unique(ifelse(ids %in% sop, "<sop>", ids))
    for (j in seq_along(items)) {
      last <- j == length(items)
      if (items[j] == "<sop>") {
        lines <<- c(lines, paste0(prefix, if (last) sym$elbow else sym$tee,
                                  .wri_text("Sense of place  (mean of the two sub-domains)")))
        sub_prefix <- paste0(prefix, if (last) sym$blank else sym$pipe)
        for (k in seq_along(sop)) draw(sop[k], sub_prefix, k == length(sop))
      } else {
        draw(items[j], prefix, last)
      }
    }
  }

  if (identical(roots, index_id)) {
    lines <- label_of(index_id)
    shown <- index_id
    draw_siblings(children_of(index_id), "")
  } else {
    draw_siblings(roots, "")
  }
  cat(lines, sep = "\n")
  n_ind <- sum(cat_all$level[cat_all$id %in% shown] %in% "indicator")
  cat("\n", length(shown), " layers (", n_ind, " indicators). ",
      "Details: wri_describe(\"<id>\").\n", sep = "")

  out <- edges[edges$child %in% shown & edges$parent %in% shown, , drop = FALSE]
  rownames(out) <- NULL
  invisible(out)
}
