# =============================================================================
# Catalog & dictionary (module A)
#
# The catalog is the single table every other module asks "what is this layer?".
# It joins two sources:
#   * the bundled STAC tree (inst/stac/)        -> which layers exist + COG URL
#   * inst/extdata/layer_dictionary.csv         -> labels, hierarchy, text, size
# Both are read once per session and cached in .wri_env. Catalog quirks of the
# STAC metadata (see dev/SPEC-0.2.md section 1) are fixed in the dictionary and
# by .wri_parse_id(), never by editing the STAC JSON.
# =============================================================================

# -----------------------------------------------------------------------------
# Text helpers: UTF-8 symbols with ASCII fallbacks
# -----------------------------------------------------------------------------

#' Is the session able to print UTF-8?
#' @keywords internal
#' @noRd
.wri_utf8 <- function() {
  isTRUE(l10n_info()[["UTF-8"]])
}

#' Printing symbols (box drawing, separators) with ASCII fallbacks
#' @keywords internal
#' @noRd
.wri_symbols <- function(utf8 = .wri_utf8()) {
  if (utf8) {
    list(
      tee = "\u251c\u2500\u2500 ", elbow = "\u2514\u2500\u2500 ",
      pipe = "\u2502   ", blank = "    ",
      sep = " \u203a ", dot = " \u00b7 ", rule = "\u2500",
      warn = "!", bullet = "\u2022"
    )
  } else {
    list(
      tee = "|-- ", elbow = "`-- ", pipe = "|   ", blank = "    ",
      sep = " > ", dot = " - ", rule = "-", warn = "!", bullet = "*"
    )
  }
}

#' Make dictionary text printable on non-UTF-8 consoles
#'
#' The dictionary uses a few typographic characters (em/en dash, minus,
#' multiplication sign). On a UTF-8 console they are kept; otherwise they are
#' replaced by ASCII look-alikes.
#' @keywords internal
#' @noRd
.wri_text <- function(x, utf8 = .wri_utf8()) {
  x <- as.character(x)
  if (utf8) return(x)
  map <- c(
    "\u2014" = "-", "\u2013" = "-", "\u2212" = "-", "\u00d7" = "x",
    "\u203a" = ">", "\u00b7" = "-", "\u2265" = ">=", "\u2264" = "<=",
    "\u2026" = "..."
  )
  for (k in names(map)) x <- gsub(k, map[[k]], x, fixed = TRUE)
  out <- iconv(x, from = "UTF-8", to = "ASCII", sub = "?")
  out[is.na(out)] <- x[is.na(out)]
  out
}

#' Truncate strings to a display width, adding an ellipsis
#' @keywords internal
#' @noRd
.wri_trunc <- function(x, width) {
  width <- max(4L, as.integer(width))
  long <- !is.na(x) & nchar(x, type = "width") > width
  x[long] <- paste0(substr(x[long], 1L, width - 3L), "...")
  x
}

#' Normalise free text to an id-like key ("Air Quality!" -> "air_quality")
#' @keywords internal
#' @noRd
.wri_norm_key <- function(x) {
  x <- tolower(trimws(as.character(x)))
  x <- gsub("[^a-z0-9]+", "_", x)
  gsub("^_+|_+$", "", x)
}

# -----------------------------------------------------------------------------
# "Did you mean" suggestions
# -----------------------------------------------------------------------------

#' Suggest close matches for a mistyped value
#'
#' Ranks candidates by edit distance, rewarding substring and word overlap,
#' so both typos ("water_statsu") and fragments ("asthma") find their target.
#'
#' @param x Single string.
#' @param choices Candidate strings.
#' @param n Maximum number of suggestions.
#' @return Character vector (possibly empty).
#' @keywords internal
#' @noRd
.wri_suggest <- function(x, choices, n = 3L) {
  choices <- unique(choices[!is.na(choices)])
  if (!length(choices) || length(x) != 1L || is.na(x) || !nzchar(x)) {
    return(character())
  }
  xl <- tolower(x)
  cl <- tolower(choices)
  d <- as.vector(utils::adist(xl, cl))
  sub_hit <- grepl(xl, cl, fixed = TRUE)
  tokens <- strsplit(xl, "[^a-z0-9]+")[[1]]
  tokens <- tokens[nchar(tokens) >= 3L]
  tok_hit <- if (length(tokens)) {
    Reduce(`+`, lapply(tokens, function(t) grepl(t, cl, fixed = TRUE)))
  } else {
    rep(0L, length(cl))
  }
  close <- d <= max(2L, ceiling(nchar(xl) * 0.34))
  keep <- sub_hit | tok_hit > 0 | close
  if (!any(keep)) return(character())
  score <- d - 8 * sub_hit - 4 * tok_hit / max(1L, length(tokens))
  ord <- order(score[keep], d[keep], nchar(choices[keep]))
  utils::head(choices[keep][ord], n)
}

#' Format a "Did you mean" sentence (empty string when nothing is close)
#' @keywords internal
#' @noRd
.wri_did_you_mean <- function(x, choices, n = 3L) {
  s <- .wri_suggest(x, choices, n = n)
  if (!length(s)) return("")
  paste0("\nDid you mean: ", paste0("\"", s, "\"", collapse = ", "), "?")
}

# -----------------------------------------------------------------------------
# Layer id parsing (fixes the STAC quirks structurally)
# -----------------------------------------------------------------------------

#' Parse WRI layer ids into their place in the hierarchy
#'
#' Rules (SPEC section 1): `WRI_score` is the index; every other id starts with
#' a domain id; sense-of-place ids continue with a sub-domain id; then either
#' `domain_score`, a dimension aggregate, or `<dimension>_<indicator>`. The
#' three iconic-species indicators named `<indicator>_<dimension>`
#' (`area_recovery`, `traits_recovery`, `traits_resistance`) are handled by
#' looking for the dimension at the end.
#'
#' @param id Character vector of ids.
#' @return data.frame with columns id, level, domain, subdomain, dimension,
#'   indicator, experimental (NA level when an id cannot be parsed).
#' @keywords internal
#' @noRd
.wri_parse_id <- function(id) {
  id <- as.character(id)
  dims <- c("status", "resistance", "recovery", "resilience")
  # Longest domain ids first so a prefix can never shadow a longer id.
  doms <- .wri_domain_ids[order(-nchar(.wri_domain_ids))]
  subs <- names(.wri_subdomain_labels)

  one <- function(x) {
    na <- NA_character_
    res <- list(level = na, domain = na, subdomain = na, dimension = na, indicator = na)
    if (is.na(x) || !nzchar(x)) return(res)
    if (identical(x, "WRI_score")) {
      res$level <- "index"
      return(res)
    }
    dom <- doms[startsWith(x, paste0(doms, "_"))][1]
    if (is.na(dom)) return(res)
    rest <- substring(x, nchar(dom) + 2L)
    sub <- na
    if (dom == "sense_of_place") {
      sub <- subs[startsWith(rest, paste0(subs, "_"))][1]
      if (is.na(sub)) return(res)
      rest <- substring(rest, nchar(sub) + 2L)
    }
    res$domain <- dom
    res$subdomain <- sub
    if (rest == "domain_score") {
      res$level <- "domain"
      res$dimension <- "domain_score"
      return(res)
    }
    if (rest %in% dims) {
      res$level <- "dimension"
      res$dimension <- rest
      return(res)
    }
    parts <- strsplit(rest, "_", fixed = TRUE)[[1]]
    if (length(parts) >= 2L && parts[1] %in% dims) {
      res$dimension <- parts[1]
      res$indicator <- paste(parts[-1], collapse = "_")
    } else if (length(parts) >= 2L && parts[length(parts)] %in% dims) {
      # iconic_species quirk: <indicator>_<dimension> with NULL STAC dimension
      res$dimension <- parts[length(parts)]
      res$indicator <- paste(parts[-length(parts)], collapse = "_")
    } else {
      res$domain <- na
      res$subdomain <- na
      return(res)
    }
    res$level <- "indicator"
    res
  }

  rows <- lapply(id, one)
  out <- data.frame(
    id = id,
    level = vapply(rows, `[[`, "", "level"),
    domain = vapply(rows, `[[`, "", "domain"),
    subdomain = vapply(rows, `[[`, "", "subdomain"),
    dimension = vapply(rows, `[[`, "", "dimension"),
    indicator = vapply(rows, `[[`, "", "indicator"),
    stringsAsFactors = FALSE
  )
  out$experimental <- grepl("_test$", id)
  out
}

# -----------------------------------------------------------------------------
# Cached readers
# -----------------------------------------------------------------------------

#' Read (and cache) the bundled layer dictionary
#' @keywords internal
#' @noRd
.wri_dictionary <- function(refresh = FALSE) {
  if (!isTRUE(refresh) && !is.null(.wri_env$dictionary)) {
    return(.wri_env$dictionary)
  }
  path <- tryCatch(.wri_extdata("layer_dictionary.csv"), error = function(e) NA_character_)
  if (is.na(path) || !file.exists(path)) {
    stop(
      "The firex layer dictionary (extdata/layer_dictionary.csv) is missing.\n",
      "Reinstall firex, e.g. install.packages(\"firex\").",
      call. = FALSE
    )
  }
  chr <- c("id", "label", "short_label", "level", "domain", "subdomain",
           "dimension", "indicator", "description", "source", "units")
  classes <- c(stats::setNames(rep("character", length(chr)), chr),
               higher_is_better = "logical", experimental = "logical",
               size_mb = "numeric")
  dict <- utils::read.csv(
    path, colClasses = classes, na.strings = c("", "NA"),
    encoding = "UTF-8", stringsAsFactors = FALSE, check.names = FALSE
  )
  missing_cols <- setdiff(names(classes), names(dict))
  if (length(missing_cols)) {
    stop("The firex layer dictionary is malformed (missing columns: ",
         paste(missing_cols, collapse = ", "), "). Reinstall firex.",
         call. = FALSE)
  }
  dict <- dict[!is.na(dict$id) & !duplicated(dict$id), names(classes), drop = FALSE]
  rownames(dict) <- NULL
  .wri_env$dictionary <- dict
  dict
}

#' Read (and cache) the STAC tree
#'
#' Re-reading the tree invalidates every cache derived from it.
#' @keywords internal
#' @noRd
.wri_stac_tree <- function(refresh = FALSE) {
  if (!isTRUE(refresh) && !is.null(.wri_env$stac_tree)) {
    return(.wri_env$stac_tree)
  }
  tree <- wri_read_stac_tree()
  .wri_env$stac_tree <- tree
  .wri_env$stac_built_at <- Sys.time()
  .wri_env$stac_df <- NULL
  .wri_env$catalog <- NULL
  tree
}

#' Flattened STAC items (one row per asset), cached
#' @keywords internal
#' @noRd
.wri_stac_items <- function(refresh = FALSE) {
  if (isTRUE(refresh) || is.null(.wri_env$stac_tree)) {
    .wri_stac_tree(refresh = TRUE)
  }
  if (is.null(.wri_env$stac_df)) {
    .wri_env$stac_df <- wri_items_df(.wri_env$stac_tree)
  }
  .wri_env$stac_df
}

#' Canonical sort order for catalog rows
#'
#' Index first, then domains in WRI order (sub-domains places before species),
#' then within a domain: domain score, dimension aggregates, indicators, each
#' in status > resistance > recovery > resilience order.
#' @keywords internal
#' @noRd
.wri_catalog_order <- function(catalog) {
  lvl <- match(catalog$level, c("index", "domain", "dimension", "indicator"))
  dom <- match(catalog$domain, .wri_domain_ids)
  sub <- match(catalog$subdomain, names(.wri_subdomain_labels))
  dim <- match(catalog$dimension,
               c("domain_score", "status", "resistance", "recovery", "resilience"))
  order(
    ifelse(is.na(dom), 0L, dom),
    ifelse(is.na(sub), 0L, sub),
    ifelse(lvl == 4L, 2L, ifelse(lvl == 1L, 0L, 1L)),
    ifelse(is.na(dim), 0L, dim),
    catalog$id,
    na.last = TRUE
  )
}

#' Fallback dictionary rows for STAC ids that the dictionary does not know
#'
#' Keeps firex working if the catalog gains a layer before the dictionary is
#' updated: hierarchy comes from the id, text says plainly that it is unknown.
#' @keywords internal
#' @noRd
.wri_auto_dictionary <- function(ids) {
  p <- .wri_parse_id(ids)
  owner <- ifelse(
    !is.na(p$subdomain),
    paste0("Sense of place: ", tolower(.wri_subdomain_labels[p$subdomain])),
    unname(.wri_domain_labels[p$domain])
  )
  dimlab <- tolower(unname(.wri_dimension_labels[p$dimension]))
  ind <- gsub("_", " ", p$indicator)
  label <- ifelse(
    p$level %in% "index", "Wildfire Resilience Index score",
    ifelse(p$level %in% c("domain", "dimension"),
           paste0(owner, " \u2014 ", dimlab),
           ifelse(p$level %in% "indicator",
                  paste0(owner, " \u2014 ", dimlab, ": ", ind), ids))
  )
  short <- ifelse(p$level %in% "indicator", ind, label)
  data.frame(
    id = ids,
    label = label,
    short_label = .wri_trunc(short, 28L),
    level = p$level,
    domain = p$domain,
    subdomain = p$subdomain,
    dimension = p$dimension,
    indicator = p$indicator,
    description = "No description is available for this layer yet.",
    source = "Unknown (not yet documented in the firex layer dictionary).",
    units = ifelse(ids == "WRI_score" | grepl("domain_score$", ids),
                   "score 0\u2013100", "indicator 0\u20131"),
    higher_is_better = TRUE,
    experimental = p$experimental,
    size_mb = NA_real_,
    stringsAsFactors = FALSE
  )
}

#' The WRI layer catalog (all layers, cached per session)
#'
#' @param refresh Logical. Re-read the STAC tree and dictionary from disk.
#' @return data.frame with one row per layer (including experimental ones):
#'   id, label, short_label, level, domain, subdomain, dimension, indicator,
#'   description, source, units, size_mb, url, experimental, higher_is_better.
#' @keywords internal
#' @noRd
.wri_catalog <- function(refresh = FALSE) {
  if (!isTRUE(refresh) && !is.null(.wri_env$catalog)) {
    return(.wri_env$catalog)
  }
  items <- .wri_stac_items(refresh = refresh)
  dict <- .wri_dictionary(refresh = refresh)

  if (is.null(items) || !nrow(items)) {
    stop("The bundled STAC catalog has no layers. Reinstall firex.", call. = FALSE)
  }

  # One hosted COG URL per id (an item could in principle carry many assets).
  ids <- unique(items$id)
  url <- vapply(ids, function(i) {
    a <- .wri_pick_raster_asset(items[items$id == i, , drop = FALSE])
    if (is.null(a) || !nrow(a)) NA_character_ else as.character(a$asset_href[1])
  }, character(1), USE.NAMES = FALSE)

  known <- dict[match(ids, dict$id), , drop = FALSE]
  unknown <- is.na(known$id)
  if (any(unknown)) {
    known[unknown, ] <- .wri_auto_dictionary(ids[unknown])
  }
  catalog <- known
  catalog$url <- url
  catalog <- catalog[, c("id", "label", "short_label", "level", "domain", "subdomain",
                 "dimension", "indicator", "description", "source", "units",
                 "size_mb", "url", "experimental", "higher_is_better")]
  catalog <- catalog[.wri_catalog_order(catalog), , drop = FALSE]
  rownames(catalog) <- NULL
  .wri_env$catalog <- catalog
  catalog
}

# -----------------------------------------------------------------------------
# Lookups used by every module
# -----------------------------------------------------------------------------

#' Resolve user-supplied layer ids to canonical catalog ids
#'
#' Case-insensitive; a trailing ".tif" is ignored; a `wri_layers` /
#' data.frame with an `id` column is accepted. Unknown ids raise one error
#' that lists every unknown id with "Did you mean" suggestions.
#' @keywords internal
#' @noRd
.wri_resolve_ids <- function(ids, catalog = .wri_catalog(), arg = "id") {
  if (is.data.frame(ids)) {
    if (!"id" %in% names(ids)) {
      stop("`", arg, "` is a data frame without an `id` column. ",
           "Pass layer ids or the result of wri_layers().", call. = FALSE)
    }
    ids <- ids$id
  }
  if (is.factor(ids)) ids <- as.character(ids)
  if (!is.character(ids) || !length(ids) || anyNA(ids) || any(!nzchar(trimws(ids)))) {
    stop("`", arg, "` must be a character vector of WRI layer ids, ",
         "e.g. \"WRI_score\". See wri_layers() for all ids.", call. = FALSE)
  }
  clean <- sub("\\.tiff?$", "", trimws(ids), ignore.case = TRUE)
  pos <- match(tolower(clean), tolower(catalog$id))
  if (anyNA(pos)) {
    bad <- unique(clean[is.na(pos)])
    lines <- vapply(bad, function(b) {
      s <- .wri_suggest(b, catalog$id, n = 3L)
      paste0("  \"", b, "\"", if (length(s)) {
        paste0(". Did you mean ", paste0("\"", s, "\"", collapse = ", "), "?")
      } else "")
    }, character(1))
    stop(
      "Unknown WRI layer id", if (length(bad) > 1L) "s", ":\n",
      paste(lines, collapse = "\n"),
      "\nSee wri_layers() for all ids, or wri_search(\"<words>\") to find one.",
      call. = FALSE
    )
  }
  catalog$id[pos]
}

#' One catalog row for a layer id (error with suggestions if unknown)
#' @keywords internal
#' @noRd
.wri_layer_row <- function(id) {
  if (length(id) != 1L) {
    stop("Give exactly one layer id (got ", length(id), ").", call. = FALSE)
  }
  catalog <- .wri_catalog()
  canon <- .wri_resolve_ids(id, catalog = catalog)
  catalog[catalog$id == canon, , drop = FALSE]
}

#' Human label for layer ids, falling back to the id itself
#'
#' Never errors: plotting code can always call it.
#' @param id Character vector.
#' @param short Use the short (<= 28 character) label instead.
#' @keywords internal
#' @noRd
.wri_layer_label <- function(id, short = FALSE) {
  id <- as.character(id)
  if (!length(id)) return(character())
  dict <- tryCatch(.wri_dictionary(), error = function(e) NULL)
  if (is.null(dict)) return(id)
  col <- if (isTRUE(short)) "short_label" else "label"
  lab <- dict[[col]][match(tolower(id), tolower(dict$id))]
  miss <- is.na(lab)
  lab[miss] <- id[miss]
  lab
}

#' Match free-text domain names to canonical domain / sub-domain ids
#'
#' Accepts ids ("air_quality"), labels ("Air quality"), any case or
#' punctuation, sub-domains ("Iconic places"), full sense-of-place prefixes
#' ("sense_of_place_iconic_species"), unambiguous prefixes ("air") and the
#' legacy name "biodiversity" (= species).
#'
#' @param x Character vector.
#' @return Unique canonical ids, in input order.
#' @keywords internal
#' @noRd
.wri_match_domain <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (!is.character(x) || !length(x) || anyNA(x)) {
    stop("`domain` must be a character vector of domain names or ids, ",
         "e.g. \"water\" or \"Air quality\". See wri_domains().", call. = FALSE)
  }
  keys <- c(.wri_domain_ids, names(.wri_subdomain_labels))
  labels <- c(unname(.wri_domain_labels[.wri_domain_ids]),
              unname(.wri_subdomain_labels))
  label_keys <- .wri_norm_key(labels)
  aliases <- c(
    biodiversity = "species", habitats = "natural_habitats",
    natural_habitat = "natural_habitats", habitat = "natural_habitats",
    sop = "sense_of_place", places = "iconic_places",
    air = "air_quality", aq = "air_quality", community = "communities",
    livelihood = "livelihoods"
  )
  one <- function(xi) {
    k <- .wri_norm_key(xi)
    if (!nzchar(k)) return(NA_character_)
    if (k %in% keys) return(k)
    if (k %in% label_keys) return(keys[match(k, label_keys)])
    if (k %in% names(aliases)) return(unname(aliases[k]))
    k2 <- sub("^sense_of_place_", "", k)
    if (k2 %in% keys) return(k2)
    pre <- keys[startsWith(keys, k) | startsWith(label_keys, k)]
    if (length(unique(pre)) == 1L) return(pre[1])
    NA_character_
  }
  out <- vapply(x, one, character(1), USE.NAMES = FALSE)
  if (anyNA(out)) {
    bad <- x[is.na(out)]
    hint <- vapply(bad, function(b) {
      s <- .wri_suggest(.wri_norm_key(b), keys, n = 2L)
      if (length(s)) paste0(" (did you mean \"", paste(s, collapse = "\" or \""), "\"?)") else ""
    }, character(1))
    stop(
      "Unknown WRI domain: ", paste0("\"", bad, "\"", hint, collapse = ", "), ".\n",
      "Domains: ", paste(.wri_domain_ids, collapse = ", "),
      "; sense-of-place sub-domains: ",
      paste(names(.wri_subdomain_labels), collapse = ", "), ".",
      call. = FALSE
    )
  }
  unique(out)
}

#' Match free-text dimension names ("Domain score", "resilience", ...)
#' @keywords internal
#' @noRd
.wri_match_dimension <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  valid <- names(.wri_dimension_labels)
  if (!is.character(x) || !length(x) || anyNA(x)) {
    stop("`dimension` must be a character vector; one or more of: ",
         paste(valid, collapse = ", "), ".", call. = FALSE)
  }
  k <- .wri_norm_key(x)
  k[k %in% c("score", "domain", "domain_scores", "scores")] <- "domain_score"
  k <- sub("s$", "", k)
  k[k %in% c("statu", "statuse")] <- "status"
  pos <- vapply(k, function(ki) {
    if (ki %in% valid) return(ki)
    hit <- valid[startsWith(valid, ki)]
    if (nzchar(ki) && length(hit) == 1L) hit else NA_character_
  }, character(1), USE.NAMES = FALSE)
  if (anyNA(pos)) {
    stop("Unknown dimension: ", paste0("\"", x[is.na(pos)], "\"", collapse = ", "),
         ". Use one or more of: ", paste(valid, collapse = ", "), ".",
         call. = FALSE)
  }
  unique(pos)
}

#' Match free-text level names (also "aggregate" = index + domain + dimension)
#' @keywords internal
#' @noRd
.wri_match_level <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  valid <- c("index", "domain", "dimension", "indicator")
  if (!is.character(x) || !length(x) || anyNA(x)) {
    stop("`level` must be a character vector; one or more of: ",
         paste(c(valid, "aggregate"), collapse = ", "), ".", call. = FALSE)
  }
  k <- .wri_norm_key(x)
  k[k %in% c("indices", "indexes", "wri", "wri_score")] <- "index"
  k <- sub("s$", "", k)
  out <- character()
  for (i in seq_along(k)) {
    if (k[i] %in% valid) {
      out <- c(out, k[i])
    } else if (k[i] %in% c("aggregate", "score")) {
      out <- c(out, valid[1:3])
    } else {
      stop("Unknown level: \"", x[i], "\". Use one or more of: ",
           paste(c(valid, "aggregate"), collapse = ", "), ".", call. = FALSE)
    }
  }
  unique(out)
}

# -----------------------------------------------------------------------------
# Domain colours (module E owns wri_palette(); fall back to the spec values)
# -----------------------------------------------------------------------------

#' Domain identity colours, named by domain id
#' @keywords internal
#' @noRd
.wri_domain_colors <- function() {
  spec <- c(
    air_quality = "#257de0", communities = "#f47230",
    infrastructure = "#00b894", livelihoods = "#f2a600",
    natural_habitats = "#ee7fac", sense_of_place = "#008a17",
    species = "#6a4ce2", water = "#ec4647"
  )
  pal_fun <- get0("wri_palette", envir = topenv(environment()),
                  mode = "function", inherits = FALSE)
  if (is.null(pal_fun)) return(spec)
  pal <- tryCatch(pal_fun("domains"), error = function(e) NULL)
  if (is.null(pal) || is.null(names(pal)) || !all(.wri_domain_ids %in% names(pal))) {
    return(spec)
  }
  pal[.wri_domain_ids]
}

# -----------------------------------------------------------------------------
# Exported: wri_layers() and its print method
# -----------------------------------------------------------------------------

#' Columns of a `wri_layers` table, in order
#' @keywords internal
#' @noRd
.wri_layers_cols <- c("id", "label", "level", "domain", "subdomain", "dimension",
                      "indicator", "units", "size_mb", "url", "description",
                      "experimental")

#' Build a `wri_layers` object from catalog rows
#' @keywords internal
#' @noRd
.wri_new_layers <- function(rows, n_hidden = 0L, ranked = FALSE) {
  out <- rows[, .wri_layers_cols, drop = FALSE]
  rownames(out) <- NULL
  attr(out, "n_hidden") <- as.integer(n_hidden)
  attr(out, "ranked") <- isTRUE(ranked)
  class(out) <- c("wri_layers", "data.frame")
  out
}

#' List the layers in the Wildfire Resilience Index
#'
#' The starting point for finding data: a tidy table with one row per layer
#' (82 Cloud-Optimized GeoTIFFs on KNB), describing where it sits in the
#' index hierarchy, what it measures, its units and its download size.
#' Filters combine with AND; each filter accepts a vector (OR within it).
#'
#' The index hierarchy is: the **WRI score** (level `"index"`) is the mean
#' of eight **domain** scores; each domain score combines **dimension**
#' aggregates (status, resistance, recovery, resilience); dimensions average
#' their **indicators**. Domain scores and the WRI score run 0-100; every
#' other layer runs 0-1; higher always means more resilient.
#'
#' @param domain Optional character vector of domains. Accepts ids
#'   (`"air_quality"`), labels (`"Air quality"`), any case, unambiguous
#'   prefixes (`"air"`) and the sense-of-place sub-domains
#'   (`"iconic_places"`, `"Iconic species"`). See [wri_domains()].
#' @param dimension Optional character vector: `"status"`, `"resistance"`,
#'   `"recovery"`, `"resilience"`, `"domain_score"` (labels like
#'   `"Domain score"` work too).
#' @param level Optional character vector: `"index"`, `"domain"`,
#'   `"dimension"`, `"indicator"`, or `"aggregate"` (= the first three).
#' @param search Optional search text; keeps matching layers ranked by
#'   relevance (see [wri_search()]).
#' @param include_experimental Logical. Include layers that are not part of
#'   the index (one leaked test layer today). Default `FALSE`.
#'
#' @return A data frame of class `wri_layers` with columns `id`, `label`,
#'   `level`, `domain`, `subdomain`, `dimension`, `indicator`, `units`,
#'   `size_mb`, `url`, `description`, `experimental`. It prints as a compact
#'   listing grouped by domain; use `as.data.frame()` for the plain table.
#'
#' @examples
#' wri_layers()
#' wri_layers(domain = "water")
#' wri_layers(level = "domain")
#' wri_layers(domain = "Iconic species", dimension = "resilience")
#' # The plain table
#' head(as.data.frame(wri_layers(level = "indicator")))
#'
#' @family discover
#' @export
wri_layers <- function(domain = NULL, dimension = NULL, level = NULL,
                       search = NULL, include_experimental = FALSE) {
  if (!is.logical(include_experimental) || length(include_experimental) != 1L ||
      is.na(include_experimental)) {
    stop("`include_experimental` must be TRUE or FALSE.", call. = FALSE)
  }
  catalog <- .wri_catalog()
  keep <- rep(TRUE, nrow(catalog))
  if (!is.null(domain)) {
    d <- .wri_match_domain(domain)
    keep <- keep & (catalog$domain %in% d | catalog$subdomain %in% d)
  }
  if (!is.null(dimension)) {
    keep <- keep & catalog$dimension %in% .wri_match_dimension(dimension)
  }
  if (!is.null(level)) {
    keep <- keep & catalog$level %in% .wri_match_level(level)
  }
  n_hidden <- 0L
  if (!include_experimental) {
    n_hidden <- sum(keep & catalog$experimental)
    keep <- keep & !catalog$experimental
  }
  out <- catalog[keep, , drop = FALSE]
  ranked <- FALSE
  if (!is.null(search)) {
    sc <- .wri_search_score(out, search, c("id", "label", "description"), arg = "search")
    out <- out[sc > 0, , drop = FALSE][order(-sc[sc > 0]), , drop = FALSE]
    ranked <- TRUE
  }
  .wri_new_layers(out, n_hidden = n_hidden, ranked = ranked)
}

#' Group header text for a catalog row (domain / sub-domain label)
#' @keywords internal
#' @noRd
.wri_group_label <- function(domain, subdomain) {
  ifelse(
    is.na(domain), "Index",
    ifelse(!is.na(subdomain),
           paste0(.wri_domain_labels[domain], ": ",
                  tolower(.wri_subdomain_labels[subdomain])),
           unname(.wri_domain_labels[domain]))
  )
}

#' Display text for a row: the label without its leading "Domain - " part
#' @keywords internal
#' @noRd
.wri_row_text <- function(label) {
  out <- sub("^.*? \u2014 ", "", label, perl = TRUE)
  paste0(toupper(substr(out, 1L, 1L)), substring(out, 2L))
}

#' Print a WRI layer listing
#'
#' Compact listing grouped by domain (or ranked, for search results), with
#' each layer's id, a short description and its download size.
#'
#' @param x A `wri_layers` object.
#' @param n Maximum number of layers to print (default all).
#' @param ... Ignored.
#' @return `x`, invisibly.
#' @examples
#' print(wri_layers(domain = "water"))
#' print(wri_layers(), n = 5)
#' @family discover
#' @export
print.wri_layers <- function(x, n = NULL, ...) {
  if (!all(c("id", "label", "domain", "subdomain", "size_mb") %in% names(x))) {
    return(NextMethod())
  }
  sym <- .wri_symbols()
  width <- max(40L, getOption("width", 80L))
  total <- nrow(x)
  size <- sum(x$size_mb, na.rm = TRUE)
  hidden <- attr(x, "n_hidden") %||% 0L
  header <- paste0(
    "# WRI layers: ", total, if (total == 1L) " layer" else " layers",
    if (total) paste0(sym$dot, .wri_fmt_mb(size), " in total") else ""
  )
  cat(header, "\n", sep = "")
  if (isTRUE(hidden > 0L)) {
    cat("# ", hidden, " experimental layer", if (hidden > 1L) "s", " hidden ",
        "(include_experimental = TRUE to show)\n", sep = "")
  }
  if (!total) {
    cat("No layers match. Try wri_search(\"<words>\") or wri_layers() without filters.\n")
    return(invisible(x))
  }
  # n = Inf (as the footer suggests) or any number; NA/non-numeric -> all.
  n <- suppressWarnings(as.numeric(n)[1])
  n <- if (is.null(n) || is.na(n)) total else as.integer(max(0, min(total, floor(n))))
  shown <- x[seq_len(n), , drop = FALSE]

  ranked <- isTRUE(attr(x, "ranked"))
  # Display text: within a domain group the id already says where a layer
  # sits, so aggregates show their dimension and indicators their short
  # label; ranked (search) results show the full label.
  short <- .wri_layer_label(shown$id, short = TRUE)
  text <- if (ranked) {
    shown$label
  } else {
    ifelse(shown$level %in% c("indicator", "index"), short, .wri_row_text(shown$label))
  }
  text <- .wri_text(text)
  idw <- min(max(c(1L, nchar(shown$id))), max(24L, min(46L, width - 30L)))
  sizew <- 8L
  textw <- max(10L, width - 2L - idw - 2L - sizew - 1L)
  fmt_row <- function(i) {
    id <- formatC(shown$id[i], width = -idw, flag = "-")
    txt <- .wri_trunc(text[i], textw)
    if (nchar(shown$id[i]) > idw) {
      # Very long id: put the text on the next line rather than misalign.
      return(c(paste0("  ", shown$id[i]),
               paste0("  ", strrep(" ", idw), "  ",
                      formatC(txt, width = -textw, flag = "-"), " ",
                      formatC(.wri_fmt_mb(shown$size_mb[i]), width = sizew))))
    }
    paste0("  ", id, "  ", formatC(txt, width = -textw, flag = "-"), " ",
           formatC(.wri_fmt_mb(shown$size_mb[i]), width = sizew))
  }

  if (ranked) {
    for (i in seq_len(n)) cat(fmt_row(i), sep = "\n")
  } else {
    groups <- .wri_group_label(shown$domain, shown$subdomain)
    for (g in unique(groups)) {
      rows <- which(groups == g)
      gsize <- sum(shown$size_mb[rows], na.rm = TRUE)
      cat("\n", .wri_text(g), " (", length(rows), sym$dot, .wri_fmt_mb(gsize), ")\n",
          sep = "")
      for (i in rows) cat(fmt_row(i), sep = "\n")
    }
  }
  if (n < total) {
    cat("# ... and ", total - n, " more (print(x, n = Inf) to see all)\n", sep = "")
  }
  cat("\n# wri_describe(\"<id>\") explains a layer; wri_get(<ids>, aoi) fetches it.\n")
  invisible(x)
}

# -----------------------------------------------------------------------------
# Exported: wri_search()
# -----------------------------------------------------------------------------

#' Relevance score of catalog rows for a search pattern (0 = no match)
#' @keywords internal
#' @noRd
.wri_search_score <- function(catalog, pattern, fields, arg = "pattern") {
  if (!is.character(pattern) || length(pattern) != 1L || is.na(pattern) ||
      !nzchar(trimws(pattern))) {
    stop("`", arg, "` must be a single, non-empty string, e.g. \"asthma\" or ",
         "\"water resistance\".", call. = FALSE)
  }
  if (!nrow(catalog)) return(numeric())
  words <- strsplit(trimws(pattern), "\\s+")[[1]]
  for (w in words) {
    ok <- tryCatch({
      grepl(w, "", ignore.case = TRUE)
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (!ok) {
      stop("\"", w, "\" is not a valid regular expression. Escape special ",
           "characters (e.g. \"\\\\(\") or search plain words.", call. = FALSE)
    }
  }
  weights <- c(id = 20, label = 30, short_label = 30, description = 10,
               source = 5, domain = 8, subdomain = 8, dimension = 8,
               indicator = 15, units = 3, level = 3)
  text <- lapply(fields, function(f) {
    v <- as.character(catalog[[f]])
    v[is.na(v)] <- ""
    # Let "water status" match the id "water_status".
    if (f %in% c("id", "domain", "subdomain", "dimension", "indicator")) {
      v <- paste(v, gsub("_", " ", v))
    }
    v
  })
  names(text) <- fields
  score <- numeric(nrow(catalog))
  all_hit <- rep(TRUE, nrow(catalog))
  for (w in words) {
    hit_any <- rep(FALSE, nrow(catalog))
    for (f in fields) {
      h <- grepl(w, text[[f]], ignore.case = TRUE)
      score <- score + h * (weights[[f]] %||% 5)
      hit_any <- hit_any | h
    }
    all_hit <- all_hit & hit_any
  }
  # Whole-phrase bonuses: an exact id beats everything, then label phrases.
  phrase <- trimws(pattern)
  if ("id" %in% fields) {
    score <- score + 1000 * (tolower(catalog$id) == tolower(phrase))
    score <- score + 40 * (tolower(catalog$id) == tolower(gsub("\\s+", "_", phrase)))
  }
  if ("label" %in% fields && length(words) > 1L) {
    # Each word is a valid regex, but the joined phrase need not be: no bonus then.
    bonus <- tryCatch(suppressWarnings(grepl(phrase, catalog$label, ignore.case = TRUE)),
                      error = function(e) FALSE)
    score <- score + 15 * bonus
  }
  # Gentle preference for aggregates when relevance ties (they summarise more).
  score <- score + 0.5 * (catalog$level %in% c("index", "domain", "dimension"))
  score[!all_hit] <- 0
  score
}

#' Search the WRI layers by keyword
#'
#' Finds layers whose id, label or description match every word of
#' `pattern` (case-insensitive regular expressions; several words = AND),
#' ranked by relevance: an exact id first, then label matches, then
#' description matches.
#'
#' @param pattern A single string, e.g. `"asthma"`, `"water resistance"` or
#'   `"egress|evacuation"`.
#' @param fields Columns to search. Any of `"id"`, `"label"`,
#'   `"short_label"`, `"description"`, `"source"`, `"domain"`, `"subdomain"`,
#'   `"dimension"`, `"indicator"`, `"units"`, `"level"`.
#' @param include_experimental Logical. Also search experimental layers.
#'
#' @return A `wri_layers` data frame of matching layers in rank order (zero
#'   rows when nothing matches).
#'
#' @examples
#' wri_search("asthma")
#' wri_search("water resistance")
#' wri_search("fire station|fire resource")
#' # Which layers use OpenStreetMap?
#' wri_search("OpenStreetMap", fields = "source")
#'
#' @family discover
#' @export
wri_search <- function(pattern, fields = c("id", "label", "description"),
                       include_experimental = FALSE) {
  allowed <- c("id", "label", "short_label", "description", "source", "domain",
               "subdomain", "dimension", "indicator", "units", "level")
  if (!is.character(fields) || !length(fields) || anyNA(fields)) {
    stop("`fields` must be a character vector, e.g. c(\"id\", \"label\").",
         call. = FALSE)
  }
  bad <- setdiff(fields, allowed)
  if (length(bad)) {
    stop("Unknown search field(s): ", paste(bad, collapse = ", "),
         ". Use any of: ", paste(allowed, collapse = ", "), ".", call. = FALSE)
  }
  if (!is.logical(include_experimental) || length(include_experimental) != 1L ||
      is.na(include_experimental)) {
    stop("`include_experimental` must be TRUE or FALSE.", call. = FALSE)
  }
  catalog <- .wri_catalog()
  sc <- .wri_search_score(catalog, pattern, unique(fields))
  hit <- sc > 0
  # Count matching experimental layers so print() can say they were hidden.
  n_hidden <- 0L
  if (!include_experimental) {
    n_hidden <- sum(hit & catalog$experimental)
    hit <- hit & !catalog$experimental
  }
  out <- catalog[hit, , drop = FALSE][order(-sc[hit]), , drop = FALSE]
  .wri_new_layers(out, n_hidden = n_hidden, ranked = TRUE)
}

# -----------------------------------------------------------------------------
# Exported: wri_domains()
# -----------------------------------------------------------------------------

#' One-sentence domain descriptions (from the wri-public domain READMEs)
#' @keywords internal
#' @noRd
.wri_domain_descriptions <- c(
  air_quality = paste(
    "Exposure to wildfire smoke (days with poor air quality) and how",
    "vulnerable residents are to it: respiratory illness, sensitive age",
    "groups, outdoor workers and hospital access."),
  communities = paste(
    "Social and institutional capacity to prepare for and withstand fire:",
    "wildfire plans, Firewise sites, volunteer fire stations, evacuation",
    "routes and social vulnerability, plus the means to recover."),
  infrastructure = paste(
    "The built environment's capacity to resist ignition and support",
    "evacuation, firefighting and rebuilding: building codes, defensible",
    "space, egress roads, fire resources and wildland-urban interface."),
  livelihoods = paste(
    "Economic vulnerability of households to wildfire disruption: income,",
    "unemployment, housing cost burden, fire-vulnerable jobs and the",
    "diversity of the local economy."),
  natural_habitats = paste(
    "Ecological condition of natural vegetation and its capacity to resist",
    "and recover from fire: remaining natural cover, protection, stand",
    "structure, drought stress, productivity and tree traits."),
  sense_of_place = paste(
    "Places and species people value: iconic places (parks and historic",
    "structures) and culturally iconic species, scored as two sub-domains",
    "that are averaged in the index."),
  species = paste(
    "Landscape-wide resilience of all mapped vertebrate and plant species:",
    "extinction risk, fire-response traits and range size."),
  water = paste(
    "Condition of streamflow and the preparedness of water management:",
    "streamflow quantity and timing, drought plans and drinking water",
    "system reliability.")
)

#' The eight WRI domains
#'
#' A small reference table of the domains that make up the index, with the
#' colour firex uses for each domain in plots, and how many layers each has.
#'
#' @return A data frame with columns `domain` (id), `label`, `description`,
#'   `color` (hex, matching `wri_palette("domains")`), `n_layers` (published
#'   layers, excluding experimental ones), `n_indicators`, and `subdomains`
#'   (comma-separated sub-domain ids, `NA` when there are none).
#'
#' @examples
#' wri_domains()
#' wri_domains()[, c("label", "n_layers", "n_indicators")]
#'
#' @family discover
#' @export
wri_domains <- function() {
  catalog <- .wri_catalog()
  catalog <- catalog[!catalog$experimental, , drop = FALSE]
  ids <- .wri_domain_ids
  data.frame(
    domain = ids,
    label = unname(.wri_domain_labels[ids]),
    description = unname(.wri_domain_descriptions[ids]),
    color = unname(.wri_domain_colors()[ids]),
    n_layers = vapply(ids, function(d) sum(catalog$domain %in% d), integer(1),
                      USE.NAMES = FALSE),
    n_indicators = vapply(ids, function(d) {
      sum(catalog$domain %in% d & catalog$level %in% "indicator")
    }, integer(1), USE.NAMES = FALSE),
    subdomains = vapply(ids, function(d) {
      s <- unique(stats::na.omit(catalog$subdomain[catalog$domain %in% d]))
      if (length(s)) paste(s, collapse = ", ") else NA_character_
    }, character(1), USE.NAMES = FALSE),
    stringsAsFactors = FALSE
  )
}

# -----------------------------------------------------------------------------
# Exported: wri_check_availability()
# -----------------------------------------------------------------------------

#' Parse an HTTP date ("Fri, 30 Jan 2026 12:24:31 GMT") locale-independently
#' @keywords internal
#' @noRd
.wri_parse_http_date <- function(x) {
  out <- rep(as.POSIXct(NA, tz = "UTC"), length(x))
  m <- regmatches(x, regexec(
    "([0-9]{1,2}) ([A-Za-z]{3}) ([0-9]{4}) ([0-9]{2}):([0-9]{2}):([0-9]{2})", x
  ))
  months <- c("jan", "feb", "mar", "apr", "may", "jun",
              "jul", "aug", "sep", "oct", "nov", "dec")
  for (i in seq_along(m)) {
    p <- m[[i]]
    if (length(p) != 7L) next
    mo <- match(tolower(p[3]), months)
    if (is.na(mo)) next
    out[i] <- ISOdatetime(as.integer(p[4]), mo, as.integer(p[2]), as.integer(p[5]),
                          as.integer(p[6]), as.integer(p[7]), tz = "UTC")
  }
  out
}

#' Last value of an HTTP header in a curlGetHeaders() result
#' @keywords internal
#' @noRd
.wri_header_value <- function(headers, name) {
  pat <- paste0("^", name, ":")
  hit <- grep(pat, headers, ignore.case = TRUE, value = TRUE)
  if (!length(hit)) return(NA_character_)
  trimws(sub(pat, "", hit[length(hit)], ignore.case = TRUE))
}

#' Check that WRI layers are reachable on KNB
#'
#' Sends a lightweight HTTP `HEAD` request for each layer's Cloud-Optimized
#' GeoTIFF (nothing is downloaded) and reports whether it is available, its
#' size on the server and when it was last modified. Useful before a long
#' analysis, or to diagnose a failed [wri_get()]. Needs an internet
#' connection.
#'
#' @param ids Layer ids (character vector or a [wri_layers()] table). `NULL`
#'   (default) checks every layer.
#' @param timeout Seconds to wait for each server response.
#' @param quiet Logical. Suppress the one-line summary message.
#'
#' @return A data frame with columns `id`, `url`, `available` (logical),
#'   `status_code` (integer HTTP status, `NA` if the request failed),
#'   `size_mb_remote` (numeric, MB = 10^6 bytes) and `last_modified`
#'   (POSIXct, UTC).
#'
#' @examples
#' \donttest{
#' if (interactive()) {
#'   wri_check_availability("WRI_score")
#'   wri_check_availability(wri_layers(domain = "water"))
#' }
#' }
#'
#' @family discover
#' @export
wri_check_availability <- function(ids = NULL, timeout = 10, quiet = FALSE) {
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) || timeout <= 0) {
    stop("`timeout` must be a single positive number of seconds.", call. = FALSE)
  }
  # curlGetHeaders() needs a finite integer; cap at one hour (also for Inf).
  timeout <- as.integer(ceiling(min(timeout, 3600)))
  catalog <- .wri_catalog()
  ids <- if (is.null(ids)) catalog$id else .wri_resolve_ids(ids, catalog = catalog, arg = "ids")
  ids <- unique(ids)
  urls <- catalog$url[match(ids, catalog$id)]

  check_one <- function(url) {
    empty <- list(status = NA_integer_, size = NA_real_, modified = NA_character_)
    if (is.na(url)) return(empty)
    h <- tryCatch(
      curlGetHeaders(url, redirect = TRUE, verify = TRUE,
                     timeout = timeout),
      error = function(e) NULL
    )
    if (is.null(h)) return(empty)
    bytes <- suppressWarnings(as.numeric(.wri_header_value(h, "content-length")))
    list(
      status = as.integer(attr(h, "status") %||% NA_integer_),
      size = bytes / 1e6,
      modified = .wri_header_value(h, "last-modified")
    )
  }
  res <- lapply(urls, check_one)
  status <- vapply(res, function(r) r$status, integer(1))
  out <- data.frame(
    id = ids,
    url = urls,
    available = !is.na(status) & status >= 200L & status < 300L,
    status_code = status,
    size_mb_remote = round(vapply(res, function(r) r$size, numeric(1)), 1),
    last_modified = .wri_parse_http_date(vapply(res, function(r) r$modified, character(1))),
    stringsAsFactors = FALSE
  )
  n_ok <- sum(out$available)
  .wri_msg(
    "Checked ", nrow(out), " layer", if (nrow(out) != 1L) "s", ": ", n_ok,
    " available", if (n_ok < nrow(out)) {
      paste0(", ", nrow(out) - n_ok, " not reachable (see `status_code`)")
    } else "", ".",
    quiet = quiet
  )
  out
}
