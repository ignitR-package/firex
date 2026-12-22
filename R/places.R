# =============================================================================
# Places & boundaries (module B)
#
# Turns the things people actually type ("Butte County, CA", "butte co ca",
# "BC", "Sacramento", "Paradise, California") into polygons on EPSG:4326.
#
# Lookup order for wri_place():
#   1. bundled admin-1 units (12 states + British Columbia + Yukon)
#   2. bundled admin-2 units (counties, Alaska boroughs / census areas)
#   3. bundled populated places (Natural Earth) -> 10 km circle
#   4. OpenStreetMap Nominatim (online, opt-out with geocode = FALSE)
#
# The boundaries live in inst/extdata/wri_boundaries.gpkg (built by
# data-raw/boundaries.py) and are read once per session into .wri_env.
# Name matching works on a plain data.frame index built from the attribute
# tables, so the matching rules are testable without touching geometry.
# =============================================================================

# -----------------------------------------------------------------------------
# Constants
# -----------------------------------------------------------------------------

#' Data sources quoted in the `source` column
#' @keywords internal
#' @noRd
.wri_place_sources <- c(
  us = "US Census Bureau cartographic boundaries 2023 (1:20m)",
  ca = "Natural Earth 10m admin-1 (public domain)",
  city = "Natural Earth populated places (public domain); 10 km buffer",
  osm = "OpenStreetMap Nominatim; (c) OpenStreetMap contributors, ODbL"
)

#' Radius (km) of the circle drawn around a bundled city
#' @keywords internal
#' @noRd
.wri_city_buffer_km <- 10

#' Radius (km) of the circle drawn around a geocoded point / line
#' @keywords internal
#' @noRd
.wri_geocode_buffer_km <- 1

#' Extra spellings accepted for admin-1 units (normalised, spaces removed)
#'
#' Two-letter postal codes and full names are added automatically from the
#' boundaries; these are the common longer abbreviations.
#' @keywords internal
#' @noRd
.wri_admin1_aliases <- c(
  alas = "AK", ariz = "AZ", calif = "CA", colo = "CO", mont = "MT",
  nev = "NV", nmex = "NM", ore = "OR", oreg = "OR", wash = "WA",
  wyo = "WY", yk = "YT", yuk = "YT", britcol = "BC"
)

#' Trailing words that mark a county-level name (token sequences)
#'
#' Longest sequences first so "city and borough" wins over "borough".
#' @keywords internal
#' @noRd
.wri_admin2_suffixes <- list(
  c("city", "and", "borough"), c("census", "area"), "county", "cnty", "cty",
  "co", "borough", "boro", "parish", "municipality", "muni"
)

#' Trailing country words / parts dropped before matching
#' @keywords internal
#' @noRd
.wri_country_words <- list(
  c("united", "states", "of", "america"), c("united", "states"), "usa",
  "us", "america", "canada"
)

# -----------------------------------------------------------------------------
# Text normalisation
# -----------------------------------------------------------------------------

#' Fold accented Latin letters to ASCII
#'
#' `iconv(..., "ASCII//TRANSLIT")` is platform dependent (macOS turns "n with
#' tilde" into "~n"), so the common letters are mapped explicitly and anything
#' left over is dropped.
#' @keywords internal
#' @noRd
.wri_fold_ascii <- function(x) {
  lower <- c(0xe0:0xe5, 0xe7, 0xe8:0xeb, 0xec:0xef, 0xf1, 0xf2:0xf6, 0xf8,
             0xf9:0xfc, 0xfd, 0xff, 0x101, 0x113, 0x11f, 0x121, 0x12b, 0x14d,
             0x16b)
  upper <- c(0xc0:0xc5, 0xc7, 0xc8:0xcb, 0xcc:0xcf, 0xd1, 0xd2:0xd6, 0xd8,
             0xd9:0xdc, 0xdd, 0x178, 0x100, 0x112, 0x11e, 0x120, 0x12a, 0x14c,
             0x16a)
  to <- paste0(strrep("a", 6), "c", strrep("e", 4), strrep("i", 4), "n",
               strrep("o", 6), strrep("u", 4), "yy", "aeggiou")
  x <- enc2utf8(as.character(x))
  x <- chartr(intToUtf8(lower), to, x)
  x <- chartr(intToUtf8(upper), toupper(to), x)
  out <- iconv(x, from = "UTF-8", to = "ASCII", sub = "")
  out[is.na(out)] <- ""
  out
}

#' Normalise a place string to lower-case space-separated tokens
#'
#' Case, accents, punctuation and "&" are ignored; apostrophes vanish
#' ("Coeur d'Alene" -> "coeur dalene"); "saint"/"mount"/"fort" become
#' "st"/"mt"/"ft" so either spelling matches.
#' @param x Character vector.
#' @return Character vector of normalised strings ("" for NA).
#' @keywords internal
#' @noRd
.wri_norm_place <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("['`\u2018\u2019]", "", x)
  x <- tolower(.wri_fold_ascii(x))
  x <- gsub("&", " and ", x, fixed = TRUE)
  x <- gsub("[^a-z0-9]+", " ", x)
  x <- gsub("\\bsaint\\b", "st", x)
  x <- gsub("\\bmount\\b", "mt", x)
  x <- gsub("\\bfort\\b", "ft", x)
  trimws(gsub(" +", " ", x))
}

#' Matching key: normalised and with all spaces removed
#'
#' Removing spaces makes "Matanuska-Susitna", "Matanuska Susitna" and
#' "MatanuskaSusitna" identical.
#' @keywords internal
#' @noRd
.wri_place_key <- function(x) gsub(" ", "", .wri_norm_place(x), fixed = TRUE)

#' Split a normalised string into tokens (character(0) for "")
#' @keywords internal
#' @noRd
.wri_tokens <- function(x) {
  if (!nzchar(x)) return(character(0))
  strsplit(x, " ", fixed = TRUE)[[1]]
}

#' Does `tokens` end with the token sequence `suffix`?
#' @keywords internal
#' @noRd
.wri_ends_with_tokens <- function(tokens, suffix) {
  n <- length(tokens)
  k <- length(suffix)
  n >= k && identical(tokens[(n - k + 1L):n], suffix)
}

#' Drop trailing country words ("..., USA", "... canada")
#' @keywords internal
#' @noRd
.wri_drop_country <- function(tokens) {
  repeat {
    hit <- FALSE
    for (w in .wri_country_words) {
      if (length(tokens) > length(w) && .wri_ends_with_tokens(tokens, w)) {
        tokens <- tokens[seq_len(length(tokens) - length(w))]
        hit <- TRUE
        break
      }
    }
    if (!hit) return(tokens)
  }
}

# -----------------------------------------------------------------------------
# Bundled boundaries (read once per session)
# -----------------------------------------------------------------------------

#' One layer of the bundled boundaries GeoPackage, cached in .wri_env
#'
#' @param layer "admin1", "admin2" or "cities".
#' @return SpatVector (EPSG:4326). Callers must not modify it in place; every
#'   public function returns a subset (a new object).
#' @keywords internal
#' @noRd
.wri_boundary_layer <- function(layer = c("admin1", "admin2", "cities")) {
  layer <- match.arg(layer)
  if (is.null(.wri_env$boundaries)) .wri_env$boundaries <- list()
  v <- .wri_env$boundaries[[layer]]
  if (is.null(v)) {
    path <- .wri_extdata("wri_boundaries.gpkg")
    v <- tryCatch(
      terra::vect(path, layer = layer),
      error = function(e) {
        stop("Could not read the bundled boundaries (layer '", layer, "'): ",
             conditionMessage(e), "\nReinstall firex.", call. = FALSE)
      }
    )
    .wri_env$boundaries[[layer]] <- v
  }
  v
}

#' Attribute tables of the three boundary layers (no geometry)
#'
#' Separate from .wri_boundary_layer() so the name matcher can be tested with
#' plain data.frames.
#' @return list(admin1 =, admin2 =, cities =) of data.frames.
#' @keywords internal
#' @noRd
.wri_boundary_tables <- function() {
  lapply(
    c(admin1 = "admin1", admin2 = "admin2", cities = "cities"),
    function(l) terra::values(.wri_boundary_layer(l))
  )
}

#' Build the place-name index from the attribute tables
#'
#' @param tables Output of .wri_boundary_tables().
#' @return data.frame, one row per bundled place: kind (admin1 | admin2 |
#'   city), row (row in its layer), key, key_full, state (2-letter), country,
#'   display, type, source, pop.
#' @keywords internal
#' @noRd
.wri_build_place_index <- function(tables) {
  a1 <- tables$admin1
  a2 <- tables$admin2
  ci <- tables$cities
  is_ca1 <- a1$country == "Canada"
  i1 <- data.frame(
    kind = "admin1", row = seq_len(nrow(a1)),
    key = .wri_place_key(a1$name), key_full = .wri_place_key(a1$name),
    state = a1$abbrev, country = a1$country, display = a1$name,
    type = tolower(a1$type),
    source = ifelse(is_ca1, .wri_place_sources[["ca"]],
                    .wri_place_sources[["us"]]),
    pop = NA_real_, stringsAsFactors = FALSE
  )
  i2 <- data.frame(
    kind = "admin2", row = seq_len(nrow(a2)),
    key = .wri_place_key(a2$name), key_full = .wri_place_key(a2$namelsad),
    state = a2$state_abbrev, country = "United States",
    display = paste0(a2$namelsad, ", ", a2$state_abbrev),
    type = "county", source = .wri_place_sources[["us"]],
    pop = NA_real_, stringsAsFactors = FALSE
  )
  i3 <- data.frame(
    kind = "city", row = seq_len(nrow(ci)),
    key = .wri_place_key(ci$name), key_full = .wri_place_key(ci$name),
    state = ci$state_abbrev, country = ci$country,
    display = paste0(ci$name, ", ", ci$state_abbrev),
    type = "city", source = .wri_place_sources[["city"]],
    pop = as.numeric(ci$pop_max), stringsAsFactors = FALSE
  )
  idx <- rbind(i1, i2, i3)
  rownames(idx) <- NULL
  # admin-1 lookup: key -> 2-letter abbreviation (names, postal codes, aliases)
  lookup <- c(
    stats::setNames(a1$abbrev, i1$key),
    stats::setNames(a1$abbrev, tolower(a1$abbrev)),
    .wri_admin1_aliases[.wri_admin1_aliases %in% a1$abbrev]
  )
  attr(idx, "admin1_lookup") <- lookup
  attr(idx, "admin1_names") <- stats::setNames(a1$name, a1$abbrev)
  idx
}

#' The place-name index, cached in .wri_env
#' @keywords internal
#' @noRd
.wri_place_index <- function() {
  if (is.null(.wri_env$place_index)) {
    .wri_env$place_index <- .wri_build_place_index(.wri_boundary_tables())
  }
  .wri_env$place_index
}

# -----------------------------------------------------------------------------
# Parsing and matching (pure R, no geometry)
# -----------------------------------------------------------------------------

#' Which admin-1 unit do these tokens name? (NA if none)
#'
#' Accepts full names, postal codes and aliases, optionally wrapped in
#' "state of ..." / "... state" / "province of ..." / "... territory".
#' @keywords internal
#' @noRd
.wri_admin1_of <- function(tokens, index) {
  if (!length(tokens)) return(NA_character_)
  lookup <- attr(index, "admin1_lookup")
  try_key <- function(tk) {
    if (!length(tk)) return(NA_character_)
    hit <- lookup[paste(tk, collapse = "")]
    if (is.na(hit)) NA_character_ else unname(hit)
  }
  out <- try_key(tokens)
  if (!is.na(out)) return(out)
  n <- length(tokens)
  lead <- c("state", "province", "territory")
  if (n >= 3L && tokens[1] %in% lead && tokens[2] == "of") {
    out <- try_key(tokens[-(1:2)])
    if (!is.na(out)) return(out)
  }
  if (n >= 2L && tokens[n] %in% lead) {
    # "washington state"; "bc" + "province" etc.
    out <- try_key(tokens[-n])
  }
  out
}

#' Strip a county-type suffix ("county", "co", "census area", ...)
#' @return list(tokens =, stripped = logical)
#' @keywords internal
#' @noRd
.wri_strip_admin2_suffix <- function(tokens) {
  for (s in .wri_admin2_suffixes) {
    if (length(tokens) > length(s) && .wri_ends_with_tokens(tokens, s)) {
      return(list(tokens = tokens[seq_len(length(tokens) - length(s))],
                  stripped = TRUE))
    }
  }
  list(tokens = tokens, stripped = FALSE)
}

#' Parse a raw place string into candidate (place, state) readings
#'
#' @param raw One character string.
#' @param index Place index.
#' @return list with `all` (all tokens after dropping the country), `admin1`
#'   (abbrev if the whole string is an admin-1 unit, else NA), `city_kw`
#'   (string started with "city of"), and `parses`: a list of readings, each
#'   list(place = tokens, full = tokens before suffix stripping, state =
#'   abbrev or NA, county_kw = logical, bare_co = logical: the state is only a
#'   trailing "co" with no comma, which may also be the county suffix).
#'   Readings with an explicit state come first; the last reading has no
#'   state.
#' @keywords internal
#' @noRd
.wri_parse_place <- function(raw, index) {
  parts <- .wri_norm_place(strsplit(raw, ",", fixed = TRUE)[[1]])
  parts <- parts[nzchar(parts)]
  # drop trailing comma-parts that are only a country ("..., USA")
  while (length(parts) > 1L &&
         length(.wri_drop_country(c("x", .wri_tokens(parts[length(parts)])))) == 1L) {
    parts <- parts[-length(parts)]
  }
  all <- .wri_drop_country(.wri_tokens(paste(parts, collapse = " ")))

  city_kw <- length(all) > 2L && identical(all[1:2], c("city", "of"))
  if (city_kw) all <- all[-(1:2)]

  readings <- list()
  add <- function(place, state, bare_co = FALSE) {
    s <- .wri_strip_admin2_suffix(place)
    if (!length(s$tokens)) return(invisible())
    readings[[length(readings) + 1L]] <<- list(
      place = s$tokens, full = place, state = state, county_kw = s$stripped,
      bare_co = bare_co
    )
  }
  # 1. "<place>, <state>"
  if (length(parts) >= 2L && !city_kw) {
    st <- .wri_admin1_of(.wri_tokens(parts[length(parts)]), index)
    if (!is.na(st)) {
      add(.wri_tokens(paste(parts[-length(parts)], collapse = " ")), st)
    }
  }
  # 2. "<place> <state>" with the state as 1-4 trailing tokens
  n <- length(all)
  if (n >= 2L) {
    for (k in seq.int(min(4L, n - 1L), 1L)) {
      st <- .wri_admin1_of(all[(n - k + 1L):n], index)
      # a bare trailing "co" may be Colorado or the county suffix "Co"
      if (!is.na(st)) {
        add(all[seq_len(n - k)], st, bare_co = k == 1L && all[n] == "co")
      }
    }
  }
  # 3. no state
  add(all, NA_character_)

  # de-duplicate readings
  sig <- vapply(readings, function(r) {
    paste(paste(r$place, collapse = " "), r$state, r$county_kw)
  }, character(1))
  readings <- readings[!duplicated(sig)]

  list(
    all = all,
    admin1 = if (city_kw) NA_character_ else .wri_admin1_of(all, index),
    city_kw = city_kw,
    parses = readings
  )
}

#' Match one place string against the bundled index
#'
#' @param raw One character string (not NA).
#' @param type One of "auto", "state", "county", "city".
#' @param index Place index from .wri_place_index().
#' @return list(status = "ok" | "ambiguous" | "none", hit = one index row
#'   (status ok), candidates = index rows (ambiguous), note = character or
#'   NULL, parsed = output of .wri_parse_place()).
#' @keywords internal
#' @noRd
.wri_match_place <- function(raw, type = "auto", index) {
  p <- .wri_parse_place(raw, index)
  ok <- function(rows, note = NULL) {
    list(status = "ok", hit = rows, candidates = NULL, note = note, parsed = p)
  }
  if (!length(p$all)) {
    return(list(status = "none", hit = NULL, candidates = NULL, note = NULL,
                parsed = p))
  }

  # Whole string is a state / province / territory
  if (type %in% c("auto", "state") && !is.na(p$admin1)) {
    return(ok(index[index$kind == "admin1" & index$state == p$admin1, ,
                    drop = FALSE]))
  }
  if (type == "state") {
    return(list(status = "none", hit = NULL, candidates = NULL, note = NULL,
                parsed = p))
  }

  # Result for one reading, or NULL when it matches nothing
  try_reading <- function(r) {
    key <- paste(r$place, collapse = "")
    key_full <- paste(r$full, collapse = "")
    in_state <- if (is.na(r$state)) TRUE else index$state == r$state
    counties <- index[index$kind == "admin2" & in_state &
                        (index$key == key | index$key_full == key_full |
                           index$key == key_full), , drop = FALSE]
    cities <- index[index$kind == "city" & in_state &
                      (index$key == key_full | index$key == key), ,
                    drop = FALSE]
    cities <- cities[order(-cities$pop), , drop = FALSE]

    want_county <- type == "county" || (type == "auto" && r$county_kw)
    want_city <- type == "city" || p$city_kw
    if (want_county) cities <- cities[0, , drop = FALSE]
    if (want_city) counties <- counties[0, , drop = FALSE]

    if (nrow(counties) > 1L) {
      return(list(status = "ambiguous", hit = NULL,
                  candidates = rbind(counties, cities), note = NULL,
                  parsed = p))
    }
    if (nrow(counties) == 1L) {
      note <- NULL
      # consolidated city-counties named like the city (Carson City) need no
      # note; everywhere else say that the county won
      if (nrow(cities) && type == "auto" &&
          counties$key_full != counties$key) {
        note <- paste0(
          "'", raw, "' matched ", counties$display,
          ". A city with this name also exists (", cities$display[1],
          "); use type = \"city\" for a ", .wri_city_buffer_km,
          " km circle around it."
        )
      }
      return(ok(counties, note))
    }
    if (nrow(cities)) {
      note <- NULL
      if (nrow(cities) > 1L) {
        note <- paste0(
          "'", raw, "' matched ", cities$display[1], " (largest of ",
          nrow(cities), " cities with this name; others: ",
          paste(cities$display[-1], collapse = "; "),
          "). Add the state to choose another."
        )
      }
      return(ok(cities[1, , drop = FALSE], note))
    }
    NULL
  }

  for (i in seq_along(p$parses)) {
    r <- p$parses[[i]]
    res <- try_reading(r)
    if (is.null(res)) next
    # "Lake Co": the trailing "co" may be Colorado or the county suffix. Use
    # Colorado only when reading "co" as the suffix (with no state) finds
    # nothing else; otherwise the name is ambiguous.
    if (isTRUE(r$bare_co) && res$status == "ok") {
      alt <- NULL
      for (r2 in p$parses[-seq_len(i)]) {
        if (!is.na(r2$state)) next
        alt <- try_reading(r2)
        if (!is.null(alt)) break
      }
      if (!is.null(alt)) {
        alt_rows <- if (alt$status == "ok") alt$hit else alt$candidates
        cand <- rbind(res$hit, alt_rows)
        cand <- cand[!duplicated(cand[, c("kind", "row")]), , drop = FALSE]
        if (nrow(cand) > 1L) {
          return(list(status = "ambiguous", hit = NULL, candidates = cand,
                      note = NULL, parsed = p))
        }
      }
    }
    return(res)
  }
  list(status = "none", hit = NULL, candidates = NULL, note = NULL, parsed = p)
}

#' "Did you mean" suggestions for an unmatched place string
#'
#' Approximate matching (agrep, ranked by edit distance) of the place part
#' against every bundled name; names in the stated state rank first.
#' @return Character vector of display names (possibly empty).
#' @keywords internal
#' @noRd
.wri_place_suggest <- function(raw, index, n = 5L) {
  p <- .wri_parse_place(raw, index)
  if (!length(p$parses)) return(character(0))
  last <- p$parses[[length(p$parses)]]
  first <- p$parses[[1]]
  key <- paste(first$place, collapse = "")
  if (!nzchar(key)) return(character(0))
  hits <- unique(c(
    agrep(key, index$key, max.distance = 0.25, fixed = TRUE),
    agrep(paste(last$place, collapse = ""), index$key, max.distance = 0.25,
          fixed = TRUE),
    which(nchar(key) >= 4L & startsWith(index$key, key))
  ))
  if (!length(hits)) return(character(0))
  d <- as.numeric(utils::adist(key, index$key[hits]))
  other_state <- if (is.na(first$state)) {
    rep(FALSE, length(hits))
  } else {
    index$state[hits] != first$state
  }
  kind_rank <- match(index$kind[hits], c("admin1", "admin2", "city"))
  o <- order(other_state, d, kind_rank)
  shown <- ifelse(index$kind[hits] == "city",
                  paste0(index$display[hits], " (city)"), index$display[hits])
  utils::head(unique(shown[o]), n)
}

# -----------------------------------------------------------------------------
# Geometry builders
# -----------------------------------------------------------------------------

#' Attach the standard name / type / source attributes
#' @keywords internal
#' @noRd
.wri_set_place_attrs <- function(v, name, type, source) {
  terra::values(v) <- data.frame(name = name, type = type, source = source,
                                 stringsAsFactors = FALSE)
  v
}

#' Vertices of geodesic circles (spherical earth) around lon/lat points
#'
#' Pure-R and vectorised: no projection round trips, no dependence on how a
#' given terra version buffers lon/lat data. On the WGS84 ellipsoid the area
#' is within about 0.5% of pi * r^2. Longitudes are not wrapped, so circles
#' that straddle the antimeridian stay contiguous (e.g. 180.05).
#' @return matrix with columns id, part, x, y (one ring per point).
#' @keywords internal
#' @noRd
.wri_circle_coords <- function(lon, lat, radius_km, n_vertices = 90L) {
  r_earth <- 6371.0088
  theta <- seq(0, 2 * pi, length.out = n_vertices + 1L)[-(n_vertices + 1L)]
  out <- lapply(seq_along(lon), function(i) {
    phi1 <- lat[i] * pi / 180
    lam1 <- lon[i] * pi / 180
    delta <- radius_km[i] / r_earth
    phi2 <- asin(sin(phi1) * cos(delta) + cos(phi1) * sin(delta) * cos(theta))
    lam2 <- lam1 + atan2(sin(theta) * sin(delta) * cos(phi1),
                         cos(delta) - sin(phi1) * sin(phi2))
    # clockwise ring (bearings increase clockwise); terra accepts either order
    cbind(id = i, part = 1, x = lam2 * 180 / pi, y = phi2 * 180 / pi)
  })
  do.call(rbind, out)
}

#' Buffered (or plain) points as a SpatVector with name/type/source
#' @keywords internal
#' @noRd
.wri_point_vect <- function(lon, lat, buffer_km, name, type, source) {
  if (all(buffer_km == 0)) {
    v <- terra::vect(cbind(lon, lat), type = "points", crs = "EPSG:4326")
  } else {
    if (any(buffer_km == 0)) {
      stop("`buffer_km` must be all zero (points) or all positive (circles).",
           call. = FALSE)
    }
    v <- terra::vect(.wri_circle_coords(lon, lat, buffer_km),
                     type = "polygons", crs = "EPSG:4326")
  }
  .wri_set_place_attrs(v, name, type, source)
}

#' Combine SpatVectors of one geometry type (attributes included)
#'
#' Rebuilt from the geometry matrices rather than via S4 rbind dispatch, so
#' it behaves the same whether or not terra is attached.
#' @param vs List of SpatVectors sharing the geometry type and columns.
#' @return One SpatVector in EPSG:4326.
#' @keywords internal
#' @noRd
.wri_rbind_vect <- function(vs) {
  if (length(vs) == 1L) return(vs[[1]])
  type <- unique(vapply(vs, terra::geomtype, character(1)))
  if (length(type) != 1L) {
    stop("Internal error: cannot combine geometry types ",
         paste(type, collapse = ", "), ".", call. = FALSE)
  }
  offset <- 0
  geoms <- lapply(vs, function(v) {
    g <- terra::geom(v)
    g[, "geom"] <- g[, "geom"] + offset
    offset <<- offset + nrow(v)
    g
  })
  g <- do.call(rbind, geoms)
  colnames(g)[colnames(g) == "geom"] <- "id"
  if (type == "points") g <- g[, c("x", "y"), drop = FALSE]
  atts <- do.call(rbind, lapply(vs, terra::values))
  rownames(atts) <- NULL
  terra::vect(g, type = type, atts = atts, crs = "EPSG:4326")
}

#' Geometry for one matched index row
#' @keywords internal
#' @noRd
.wri_place_geom <- function(hit) {
  if (hit$kind == "city") {
    pt <- .wri_boundary_layer("cities")[hit$row, ]
    xy <- terra::crds(pt)
    return(.wri_point_vect(xy[1, 1], xy[1, 2], .wri_city_buffer_km,
                           hit$display, "city", hit$source))
  }
  layer <- if (hit$kind == "admin1") "admin1" else "admin2"
  v <- .wri_boundary_layer(layer)[hit$row, ]
  .wri_set_place_attrs(v, hit$display, hit$type, hit$source)
}

# -----------------------------------------------------------------------------
# OpenStreetMap Nominatim
# -----------------------------------------------------------------------------

#' Query text sent to Nominatim
#'
#' The user's own text is kept (never the normalised matching tokens, which
#' lose words such as "Nevada" in "Sierra Nevada" and turn "Mount" into
#' "mt"). Only an explicit state is rewritten: a last comma part that names
#' a state/province ("Paradise, CA", "Paradise, Calif.") or a trailing
#' 2-letter postal code ("Mount Shasta City CA") is spelled out and the
#' country appended, because Nominatim otherwise reads "CA" as Canada. A
#' trailing "Co" / "co" is left alone (it is usually "County"); only "CO"
#' in capitals means Colorado there. Anything else is sent as typed.
#' @keywords internal
#' @noRd
.wri_geocode_query <- function(raw, index) {
  raw <- trimws(raw)
  pieces <- trimws(strsplit(raw, ",", fixed = TRUE)[[1]])
  pieces <- pieces[nzchar(pieces)]
  # drop trailing comma parts that are only a country ("..., USA")
  while (length(pieces) > 1L &&
         length(.wri_drop_country(
           c("x", .wri_tokens(.wri_norm_place(pieces[length(pieces)]))))
         ) == 1L) {
    pieces <- pieces[-length(pieces)]
  }
  if (!length(pieces)) return(raw)
  n <- length(pieces)
  last <- pieces[n]
  st <- NA_character_
  if (n >= 2L) {
    # "<place>, <state>": any spelling of the state
    st <- .wri_admin1_of(.wri_tokens(.wri_norm_place(last)), index)
    if (!is.na(st)) pieces <- pieces[-n]
  }
  if (is.na(st)) {
    # "<place> <XX>": a trailing 2-letter postal code
    words <- strsplit(last, "\\s+")[[1]]
    k <- length(words)
    code <- sub("\\.$", "", words[k])
    codes <- names(attr(index, "admin1_names"))
    if (k >= 2L && toupper(code) %in% codes &&
        (toupper(code) != "CO" || identical(code, "CO"))) {
      st <- toupper(code)
      pieces[n] <- paste(words[-k], collapse = " ")
    }
  }
  if (is.na(st)) return(raw)
  st_name <- attr(index, "admin1_names")[[st]]
  country <- if (st %in% c("BC", "YT")) "Canada" else "United States"
  paste(c(pieces, st_name, country), collapse = ", ")
}

#' Geocode one string with OpenStreetMap Nominatim
#'
#' Follows the Nominatim usage policy: descriptive User-Agent, at most one
#' request per second (enforced across calls in the session), results cached
#' for the session.
#'
#' @param query Text sent to Nominatim.
#' @param timeout Seconds.
#' @return list(geom = SpatVector (EPSG:4326, one feature) or NULL when there
#'   is no result, display_name = character).
#' @keywords internal
#' @noRd
.wri_nominatim <- function(query, timeout = 20) {
  if (is.null(.wri_env$geocode_cache)) .wri_env$geocode_cache <- list()
  cached <- .wri_env$geocode_cache[[query]]
  if (!is.null(cached)) return(cached)

  # rate limit: >= 1 s between requests
  last <- .wri_env$nominatim_last
  if (!is.null(last)) {
    wait <- 1.05 - as.numeric(difftime(Sys.time(), last, units = "secs"))
    if (wait > 0) Sys.sleep(wait)
  }

  base <- getOption("firex.nominatim_url",
                    "https://nominatim.openstreetmap.org/search")
  url <- paste0(
    base, "?q=", utils::URLencode(query, reserved = TRUE),
    "&format=geojson&polygon_geojson=1&limit=1&countrycodes=us,ca"
  )
  tmp <- tempfile(fileext = ".geojson")
  on.exit(unlink(tmp), add = TRUE)
  err <- .wri_http_download(url, tmp, timeout = timeout)
  .wri_env$nominatim_last <- Sys.time()
  if (!is.null(err) || !file.exists(tmp) || file.size(tmp) == 0) {
    stop("Could not reach OpenStreetMap Nominatim to geocode '", query, "'",
         if (!is.null(err)) paste0(": ", err), ".\n",
         "Check your internet connection, use a bundled place name ",
         "(see wri_place_names()), or pass your own polygon.", call. = FALSE)
  }

  txt <- paste(readLines(tmp, warn = FALSE, encoding = "UTF-8"),
               collapse = "")
  if (grepl("\"features\"\\s*:\\s*\\[\\s*\\]", txt)) {
    res <- list(geom = NULL, display_name = NA_character_)
  } else {
    m <- regmatches(txt, regexpr(
      "\"display_name\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"", txt, perl = TRUE
    ))
    display <- if (length(m)) {
      gsub("\\\\(.)", "\\1",
           sub("^\"display_name\"\\s*:\\s*\"(.*)\"$", "\\1", m, perl = TRUE))
    } else {
      query
    }
    v <- tryCatch(terra::vect(tmp), error = function(e) NULL)
    if (is.null(v) || nrow(v) == 0L) {
      res <- list(geom = NULL, display_name = NA_character_)
    } else {
      v <- v[1, ]
      if (!nzchar(terra::crs(v))) terra::crs(v) <- "EPSG:4326"
      res <- list(geom = terra::project(v, "EPSG:4326"),
                  display_name = display)
    }
  }
  .wri_env$geocode_cache[[query]] <- res
  res
}

#' Download a URL to a file with the firex User-Agent
#'
#' The User-Agent (required by the Nominatim usage policy) and the timeout
#' are set with options() for the duration of the call only. The method is
#' always "libcurl", which sends options(HTTPUserAgent); the "curl" and
#' "wget" methods (options(download.file.method = ...)) would send their own
#' stock User-Agent instead.
#' @return NULL on success, else the error / warning message.
#' @keywords internal
#' @noRd
.wri_http_download <- function(url, dest, timeout = 20) {
  op <- options(
    HTTPUserAgent = "firex R package (https://github.com/ignitR-package/firex)",
    timeout = max(1, timeout)
  )
  on.exit(options(op), add = TRUE)
  tryCatch(
    {
      utils::download.file(url, dest, method = "libcurl", quiet = TRUE,
                           mode = "wb", headers = c("Accept-Language" = "en"))
      NULL
    },
    error = function(e) conditionMessage(e),
    warning = function(w) conditionMessage(w)
  )
}

#' Geocode a raw place string into a standard place feature (or NULL)
#' @keywords internal
#' @noRd
.wri_geocode_place <- function(raw, index, quiet = FALSE, timeout = 20) {
  query <- .wri_geocode_query(raw, index)
  res <- .wri_nominatim(query, timeout = timeout)
  if (is.null(res$geom)) return(NULL)
  v <- res$geom
  gt <- terra::geomtype(v)
  note <- ""
  if (gt %in% c("points", "lines")) {
    if (gt == "points") {
      xy <- terra::crds(v)
      v <- .wri_point_vect(xy[1, 1], xy[1, 2], .wri_geocode_buffer_km,
                           "x", "x", "x")
    } else {
      v <- terra::buffer(v, width = .wri_geocode_buffer_km * 1000)
    }
    note <- paste0(" OpenStreetMap returned a ", sub("s$", "", gt),
                   "; buffered by ", .wri_geocode_buffer_km, " km.")
  }
  v <- .wri_set_place_attrs(v, trimws(raw), "geocoded",
                            .wri_place_sources[["osm"]])
  .wri_msg("Geocoded with OpenStreetMap Nominatim: '", raw, "' -> ",
           res$display_name, ".", note,
           " (Data (c) OpenStreetMap contributors, ODbL.)", quiet = quiet)
  outside <- tryCatch(
    !any(terra::is.related(v, wri_study_area(), "intersects")),
    error = function(e) FALSE
  )
  if (outside) {
    warning("'", raw, "' (", res$display_name, ") lies outside the WRI ",
            "study area (12 western US states, British Columbia, Yukon); ",
            "WRI layers have no data there.", call. = FALSE)
  }
  v
}

# -----------------------------------------------------------------------------
# Input helpers
# -----------------------------------------------------------------------------

#' Resolve user state/province text to 2-letter codes (error on unknown)
#' @keywords internal
#' @noRd
.wri_resolve_states <- function(states, index = .wri_place_index()) {
  if (is.factor(states)) states <- as.character(states)
  if (!is.character(states) || !length(states) || anyNA(states)) {
    stop("`states` must be a character vector of state / province names or ",
         "abbreviations, e.g. c(\"CA\", \"Oregon\", \"BC\").", call. = FALSE)
  }
  out <- vapply(states, function(s) {
    .wri_admin1_of(.wri_tokens(.wri_norm_place(s)), index)
  }, character(1), USE.NAMES = FALSE)
  if (anyNA(out)) {
    a1 <- attr(index, "admin1_names")
    stop("Unknown state / province: ",
         paste0("'", states[is.na(out)], "'", collapse = ", "), ".\n",
         "The WRI covers: ",
         paste0(a1, " (", names(a1), ")", collapse = ", "), ".",
         call. = FALSE)
  }
  unique(out)
}

#' Normalise an aoi_crs value ("EPSG:4326", 4326, "4326", WKT) or NULL
#' @keywords internal
#' @noRd
.wri_norm_crs <- function(crs) {
  if (is.null(crs)) return(NULL)
  # an sf CRS object (sf::st_crs()) carries its WKT
  if (inherits(crs, "crs") && is.list(crs)) crs <- crs$wkt
  if (length(crs) != 1L || is.na(crs) ||
      !(is.character(crs) || is.numeric(crs))) {
    stop("`aoi_crs` must be a single EPSG code, PROJ string or WKT.",
         call. = FALSE)
  }
  if (is.numeric(crs) || grepl("^[0-9]+$", crs)) {
    crs <- paste0("EPSG:", as.integer(crs))
  }
  # same validity test as resolve_aoi_crs(); PROJ reports unknown codes as a
  # GDAL warning as well, which would only duplicate the error below
  desc <- tryCatch(suppressWarnings(terra::crs(crs, describe = TRUE)),
                   error = function(e) NULL)
  if (is.null(desc) || all(is.na(desc))) {
    stop("`aoi_crs` is not recognized. Provide an EPSG code (e.g. 4326), ",
         "a PROJ string or WKT.", call. = FALSE)
  }
  crs
}

# -----------------------------------------------------------------------------
# Exported functions
# -----------------------------------------------------------------------------

#' Bundled state, province and county boundaries
#'
#' Returns the administrative boundaries that ship with firex, so maps and
#' summaries work offline. `level = "state"` gives the 14 admin-1 units of the
#' WRI study area (12 western US states, British Columbia and Yukon);
#' `level = "county"` gives every county or county-equivalent in the 12 US
#' states (including Alaska boroughs and census areas); `level = "city"`
#' gives the bundled populated places (points).
#'
#' Sources (public domain): US Census Bureau cartographic boundary files 2023
#' at 1:20,000,000; Natural Earth 10m admin-1 states/provinces and populated
#' places. Polygons are simplified (about 1 km) and suitable for mapping and
#' summarising 90 m rasters, not for legal or cadastral use.
#'
#' @param level One of `"state"` (admin-1 units), `"county"` (US counties)
#'   or `"city"` (populated places, points).
#' @param states Optional character vector of states / provinces to keep,
#'   by name or abbreviation, case-insensitive (e.g. `c("CA", "oregon",
#'   "British Columbia")`). Canada has no county level in the bundled data.
#'
#' @return A `SpatVector` in EPSG:4326. Columns for `"state"`: name, abbrev,
#'   country, type. For `"county"`: name, namelsad, state, state_abbrev,
#'   geoid. For `"city"`: name, state_abbrev, country, pop_max.
#'
#' @examples
#' states <- wri_boundaries("state")
#' states
#' pnw <- wri_boundaries("county", states = c("OR", "Washington"))
#' nrow(pnw)
#' terra::plot(pnw)
#'
#' @md
#' @family places
#' @export
wri_boundaries <- function(level = c("state", "county", "city"),
                           states = NULL) {
  level <- match.arg(level)
  layer <- c(state = "admin1", county = "admin2", city = "cities")[[level]]
  v <- .wri_boundary_layer(layer)
  if (is.null(states)) return(v[seq_len(nrow(v)), ])

  st <- .wri_resolve_states(states)
  col <- if (level == "state") "abbrev" else "state_abbrev"
  if (level == "county") {
    canadian <- intersect(st, c("BC", "YT"))
    if (length(canadian)) {
      if (length(canadian) == length(st)) {
        stop("There are no county-level boundaries for British Columbia or ",
             "Yukon. Use wri_boundaries(\"state\", states = ...) instead.",
             call. = FALSE)
      }
      warning("No county-level boundaries for ",
              paste(canadian, collapse = ", "), "; returning the US ",
              "counties only.", call. = FALSE)
    }
  }
  v[terra::values(v)[[col]] %in% st, ]
}

#' Outline of the WRI study area
#'
#' The 14 admin-1 units covered by the Wildfire Resilience Index (Alaska,
#' Arizona, California, Colorado, Idaho, Montana, Nevada, New Mexico, Oregon,
#' Utah, Washington, Wyoming, British Columbia and Yukon), dissolved into a
#' single outline. Handy as a map backdrop or for checking whether a place is
#' covered.
#'
#' @return A one-feature `SpatVector` (EPSG:4326) with columns name, type
#'   (`"study_area"`), source and n_units (14).
#'
#' @examples
#' sa <- wri_study_area()
#' sa
#' terra::plot(sa)
#'
#' @md
#' @family places
#' @export
wri_study_area <- function() {
  if (is.null(.wri_env$study_area)) {
    a1 <- .wri_boundary_layer("admin1")
    # The US (Census) and Canadian (Natural Earth) outlines come from
    # different sources; if GEOS rejects the union, repair and retry.
    sa <- tryCatch(
      terra::aggregate(a1, dissolve = TRUE),
      error = function(e) terra::aggregate(terra::makeValid(a1),
                                           dissolve = TRUE)
    )
    sa <- .wri_set_place_attrs(
      sa, "WRI study area", "study_area",
      paste(.wri_place_sources[["us"]], "+", .wri_place_sources[["ca"]])
    )
    sa$n_units <- nrow(a1)
    .wri_env$study_area <- sa
  }
  sa <- .wri_env$study_area
  sa[1, ]
}

#' Turn place names into polygons
#'
#' The friendly front door to every firex function that takes an area of
#' interest. Type a state, province, county or city the way you would say
#' it; firex finds it in its bundled boundaries (offline) and, if it is not
#' there, asks OpenStreetMap.
#'
#' @section Matching rules:
#' Matching ignores case, accents, punctuation and extra spaces.
#' * **States / provinces**: full name, postal code or common abbreviation:
#'   `"California"`, `"CA"`, `"Calif."`, `"british columbia"`, `"BC"`,
#'   `"Yukon Territory"`, `"Washington State"`.
#' * **Counties** (incl. Alaska boroughs and census areas): with or without
#'   the suffix ("County", "Co", "Borough", "Census Area", "Parish",
#'   "Municipality", "City and Borough") and with the state given by name or
#'   abbreviation, after a comma or not: `"Butte County, CA"`,
#'   `"Butte, California"`, `"butte county california"`, `"butte co ca"`,
#'   `"Matanuska-Susitna Borough"`. A county name that exists in several
#'   states (e.g. `"Lake County"`) is an error that lists the candidates; add
#'   the state. A trailing "Co" without a comma may be the suffix or
#'   Colorado, so `"Lake Co"` is ambiguous too; `"Lake Co, CO"`,
#'   `"Lake, CO"` and `"Lake Colorado"` mean Colorado.
#' * **Cities** from the bundled Natural Earth populated places become a
#'   circle of radius 10 km around the city point (type `"city"`), e.g.
#'   `"Reno"`, `"Vancouver, BC"`, `"city of Sacramento"`. When a name is
#'   both a county and a city (`"Sacramento"`), the county wins in
#'   `type = "auto"`; a message says so (use `type = "city"` for the city).
#'   When several cities share a name and no state is given, the most
#'   populous one is used (with a message).
#' * **Anything else** is sent to OpenStreetMap Nominatim when
#'   `geocode = TRUE`: national forests, towns, parks, neighbourhoods, ...
#'   (`"Paradise, CA"`, `"Yosemite National Park"`).
#'
#' @section Online geocoding:
#' Geocoding is an online, opt-out feature: with `geocode = TRUE` (default)
#' names that are not bundled are looked up with the free OpenStreetMap
#' Nominatim service (`https://nominatim.openstreetmap.org`, limited to the
#' US and Canada). firex follows the Nominatim usage policy: it identifies
#' itself with a descriptive User-Agent, sends at most one request per
#' second and caches answers for the session. Point (and line) results are
#' buffered by 1 km. Geocoded shapes are (c) OpenStreetMap contributors,
#' ODbL. Set `geocode = FALSE` to stay offline; set
#' `options(firex.nominatim_url = ...)` to use your own Nominatim server.
#'
#' @param name Character vector of place names. One feature is returned per
#'   element, in order.
#' @param type What to look for: `"auto"` (default; state, then county, then
#'   city, then geocoder), `"state"` (admin-1 units only, including BC and
#'   Yukon), `"county"`, `"city"`, or `"geocode"` (skip the bundled data and
#'   ask OpenStreetMap directly). The bundled states and counties are
#'   complete for the study area, so `"state"` and `"county"` never fall
#'   back to the geocoder; `"auto"` and `"city"` do (when `geocode = TRUE`).
#' @param geocode Logical. If `TRUE` (default), names not found in the
#'   bundled boundaries are geocoded online with OpenStreetMap Nominatim. If
#'   `FALSE`, unknown names are an error with spelling suggestions.
#' @param quiet Logical. If `TRUE`, suppress informational messages.
#' @param timeout Seconds to wait for each Nominatim request (a positive
#'   number).
#'
#' @return A `SpatVector` of polygons in EPSG:4326 with one feature per
#'   element of `name` and columns:
#'   * `name`: canonical name, e.g. `"Butte County, CA"`, `"California"`,
#'     `"Reno, NV"`; for geocoded places, the text you supplied.
#'   * `type`: `"state"`, `"province"`, `"territory"`, `"county"`, `"city"`
#'     or `"geocoded"`.
#'   * `source`: where the geometry came from.
#'
#' @examples
#' wri_place("Butte County, CA")
#' wri_place(c("Oregon", "butte co ca", "BC", "Reno"))
#'
#' # Ambiguous county names list the candidates
#' try(wri_place("Lake County", geocode = FALSE))
#'
#' \donttest{
#' if (interactive()) {
#'   # Not bundled: geocoded with OpenStreetMap Nominatim (online)
#'   paradise <- wri_place("Paradise, CA")
#'   terra::plot(paradise)
#' }
#' }
#'
#' @md
#' @family places
#' @export
wri_place <- function(name,
                      type = c("auto", "state", "county", "city", "geocode"),
                      geocode = TRUE, quiet = FALSE, timeout = 20) {
  type <- match.arg(type)
  if (is.factor(name)) name <- as.character(name)
  if (!is.character(name) || !length(name)) {
    stop("`name` must be a character vector of place names, e.g. ",
         "wri_place(\"Butte County, CA\").", call. = FALSE)
  }
  bad <- is.na(name) | !nzchar(trimws(name))
  if (any(bad)) {
    stop("`name` has missing or empty values at position(s) ",
         paste(which(bad), collapse = ", "), ".", call. = FALSE)
  }
  if (!is.logical(geocode) || length(geocode) != 1L || is.na(geocode)) {
    stop("`geocode` must be TRUE or FALSE.", call. = FALSE)
  }
  if (type == "geocode" && !geocode) {
    stop("type = \"geocode\" needs geocode = TRUE.", call. = FALSE)
  }
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) ||
      timeout <= 0) {
    stop("`timeout` must be a positive number of seconds.", call. = FALSE)
  }
  # The bundled states/provinces and counties are complete for the study
  # area, so an explicit type = "state" / "county" never falls back to the
  # geocoder (which would return some other kind of place).
  can_geocode <- geocode && !type %in% c("state", "county")

  index <- .wri_place_index()
  feats <- lapply(name, function(nm) {
    if (type != "geocode") {
      m <- .wri_match_place(nm, type = type, index = index)
      if (m$status == "ok") {
        if (!is.null(m$note)) .wri_msg(m$note, quiet = quiet)
        return(.wri_place_geom(m$hit))
      }
      if (m$status == "ambiguous") {
        cand <- m$candidates
        shown <- ifelse(cand$kind == "city",
                        paste0(cand$display, " (city)"), cand$display)
        stop("'", nm, "' matches ", nrow(cand), " places: ",
             paste(shown, collapse = "; "), ".\n",
             "Add the state, e.g. wri_place(\"", cand$display[1], "\").",
             call. = FALSE)
      }
      if (!can_geocode) {
        sug <- .wri_place_suggest(nm, index)
        stop("No bundled place matches '", nm, "'",
             if (type != "auto") paste0(" (type = \"", type, "\")"), ".",
             if (length(sug)) {
               paste0("\nDid you mean: ", paste(sug, collapse = "; "), "?")
             },
             "\nBrowse names with wri_place_names()",
             if (geocode) {
               paste0(", or use type = \"auto\" to also search ",
                      "OpenStreetMap.")
             } else {
               ", or use geocode = TRUE to search OpenStreetMap."
             },
             call. = FALSE)
      }
    }
    v <- .wri_geocode_place(nm, index, quiet = quiet, timeout = timeout)
    if (is.null(v)) {
      sug <- .wri_place_suggest(nm, index)
      stop("No place called '", nm, "' was found in the bundled boundaries ",
           "or by OpenStreetMap Nominatim.",
           if (length(sug)) {
             paste0("\nDid you mean: ", paste(sug, collapse = "; "), "?")
           },
           "\nTry adding the state (\"Paradise, CA\") or pass a polygon.",
           call. = FALSE)
    }
    v
  })
  .wri_rbind_vect(feats)
}

#' Buffered points from coordinates
#'
#' Makes circular areas of interest around longitude/latitude points, e.g. a
#' 5 km circle around a town, a field site or an address you have already
#' geocoded. Vectorised over all arguments.
#'
#' Circles are computed geodesically (spherical earth, 90 vertices), so a
#' `buffer_km` of 10 covers about 314 km^2 anywhere in the study area,
#' including Alaska.
#'
#' @param lon Numeric longitudes (decimal degrees, WGS84). Alternatively a
#'   data.frame or matrix with longitude/latitude columns (named lon/lat,
#'   lng/lat, longitude/latitude or x/y; otherwise the first two columns), or
#'   a length-2 numeric `c(lon, lat)` when `lat` is missing.
#' @param lat Numeric latitudes.
#' @param buffer_km Circle radius in kilometres (recycled). `0` returns
#'   plain points, which [wri_extract()] can use for point sampling.
#' @param name Optional feature names (recycled); default
#'   `"Point (lon, lat)"`.
#'
#' @return A `SpatVector` (EPSG:4326; polygons, or points when
#'   `buffer_km = 0`) with one feature per point and columns name, type
#'   (`"point"`) and source.
#'
#' @examples
#' p <- wri_point(-121.6, 39.76, buffer_km = 5, name = "Paradise")
#' p
#' terra::expanse(p, unit = "km") # about 78.5 km^2
#'
#' # Vectorised
#' sites <- wri_point(c(-122.4, -105.3), c(37.8, 40.0), buffer_km = c(2, 10))
#' sites$name
#'
#' @md
#' @family places
#' @export
wri_point <- function(lon, lat, buffer_km = 1, name = NULL) {
  if (missing(lat)) {
    if (is.data.frame(lon) || is.matrix(lon)) {
      xy <- .wri_lonlat_columns(lon)
      lon <- xy$lon
      lat <- xy$lat
    } else if (is.numeric(lon) && length(lon) == 2L) {
      lat <- lon[2]
      lon <- lon[1]
    } else {
      stop("Supply both `lon` and `lat`, e.g. wri_point(-121.6, 39.8).",
           call. = FALSE)
    }
  }
  # a bare NA is logical; let it reach the coordinate check below
  if (is.logical(lon) && all(is.na(lon))) lon <- as.numeric(lon)
  if (is.logical(lat) && all(is.na(lat))) lat <- as.numeric(lat)
  if (!is.numeric(lon) || !is.numeric(lat)) {
    stop("`lon` and `lat` must be numeric (decimal degrees).", call. = FALSE)
  }
  if (!length(lon) || !length(lat)) {
    stop("`lon` and `lat` must not be empty.", call. = FALSE)
  }
  if (!is.numeric(buffer_km) || !length(buffer_km) || anyNA(buffer_km) ||
      any(!is.finite(buffer_km)) || any(buffer_km < 0)) {
    stop("`buffer_km` must be non-negative numbers (kilometres).",
         call. = FALSE)
  }
  n <- max(length(lon), length(lat), length(buffer_km), length(name))
  recyclable <- function(x) length(x) %in% c(1L, n)
  if (!recyclable(lon) || !recyclable(lat) || !recyclable(buffer_km) ||
      (!is.null(name) && !recyclable(name))) {
    stop("`lon`, `lat`, `buffer_km` and `name` must have length 1 or the ",
         "same length.", call. = FALSE)
  }
  lon <- rep_len(as.numeric(lon), n)
  lat <- rep_len(as.numeric(lat), n)
  buffer_km <- rep_len(as.numeric(buffer_km), n)
  bad <- !is.finite(lon) | !is.finite(lat) | abs(lon) > 180 | abs(lat) > 90
  if (any(bad)) {
    stop("Invalid coordinates at position(s) ",
         paste(which(bad), collapse = ", "),
         ": `lon` must be in [-180, 180] and `lat` in [-90, 90] ",
         "(did you swap them, or pass projected metres?).", call. = FALSE)
  }
  if (any(buffer_km > 2000)) {
    stop("`buffer_km` is in kilometres; values above 2000 are not ",
         "supported.", call. = FALSE)
  }
  if (is.null(name)) {
    name <- sprintf("Point (%.4f, %.4f)", lon, lat)
  } else {
    name <- rep_len(as.character(name), n)
  }
  source <- ifelse(
    buffer_km > 0,
    paste0("Coordinates; ", format(buffer_km, trim = TRUE,
                                   drop0trailing = TRUE), " km buffer"),
    "Coordinates"
  )
  .wri_point_vect(lon, lat, buffer_km, name, "point", source)
}

#' Find lon/lat columns in a data.frame or matrix
#'
#' Columns are coerced to numeric without warnings: factors go through
#' their labels (not their integer codes) and text that is not a number
#' becomes NA, which the callers report as invalid coordinates.
#' @return list(lon =, lat =, cols = c(lon column index, lat column index)).
#' @keywords internal
#' @noRd
.wri_lonlat_columns <- function(x) {
  nm <- tolower(colnames(x))
  if (!length(nm)) nm <- rep("", ncol(x))
  pick <- function(cands) {
    i <- match(cands, nm)
    i[!is.na(i)][1]
  }
  ix <- pick(c("lon", "lng", "long", "longitude", "x"))
  iy <- pick(c("lat", "latitude", "y"))
  if (is.na(ix) || is.na(iy)) {
    if (ncol(x) < 2L) {
      stop("Coordinates need two columns (longitude, latitude).",
           call. = FALSE)
    }
    ix <- 1L
    iy <- 2L
  }
  as_num <- function(v) {
    if (is.numeric(v)) return(as.numeric(v))
    suppressWarnings(as.numeric(as.character(v)))
  }
  col <- function(i) if (is.data.frame(x)) x[[i]] else x[, i]
  list(lon = as_num(col(ix)), lat = as_num(col(iy)), cols = c(ix, iy))
}

#' Browse the bundled place names
#'
#' Lists every state, province, county and city that [wri_place()] can find
#' offline, with the exact name it returns.
#'
#' @param pattern Optional regular expression (case-insensitive) matched
#'   against the place names.
#' @param type Which kinds of place to list: any of `"state"` (includes
#'   provinces and territories), `"county"`, `"city"`.
#' @param states Optional states / provinces to keep (names or
#'   abbreviations).
#'
#' @return A data.frame with columns name (what [wri_place()] returns),
#'   type, state (2-letter code), country and population (cities only).
#'
#' @examples
#' head(wri_place_names(type = "county", states = "MT"))
#' wri_place_names("^San ")
#'
#' @md
#' @family places
#' @export
wri_place_names <- function(pattern = NULL,
                            type = c("state", "county", "city"),
                            states = NULL) {
  type <- match.arg(type, several.ok = TRUE)
  idx <- .wri_place_index()
  kind <- c(state = "admin1", county = "admin2", city = "city")[type]
  keep <- idx$kind %in% kind
  if (!is.null(states)) keep <- keep & idx$state %in% .wri_resolve_states(states)
  if (!is.null(pattern)) {
    if (!is.character(pattern) || length(pattern) != 1L || is.na(pattern)) {
      stop("`pattern` must be a single regular expression.", call. = FALSE)
    }
    hit <- tryCatch(
      grepl(pattern, idx$display, ignore.case = TRUE),
      error = function(e) {
        stop("`pattern` is not a valid regular expression: ",
             conditionMessage(e), call. = FALSE)
      }
    )
    keep <- keep & hit
  }
  out <- idx[keep, , drop = FALSE]
  out <- data.frame(
    name = out$display, type = out$type, state = out$state,
    country = out$country, population = out$pop, stringsAsFactors = FALSE
  )
  rownames(out) <- NULL
  out
}

#' Coerce an area of interest to a SpatVector
#'
#' Internal workhorse shared by retrieval, analysis and mapping modules.
#'
#' @param x NULL (returned as NULL), SpatVector, sf / sfc / sfg, character
#'   (an existing file path readable by terra::vect(), otherwise place names
#'   passed to wri_place()), SpatRaster / SpatExtent (extent polygon),
#'   numeric bbox c(xmin, ymin, xmax, ymax), or a data.frame / matrix of
#'   lon/lat coordinates (points).
#' @param aoi_crs CRS for inputs that carry none (bbox, extent, coordinates,
#'   CRS-less vectors). A bbox without aoi_crs is taken as EPSG:4326 when all
#'   values are within +-180, else as the WRI grid CRS (EPSG:5070);
#'   coordinate tables likewise (lon within +-180 and lat within +-90 means
#'   EPSG:4326). Coordinate tables keep their other columns. Supplying
#'   aoi_crs for an object that already has a different CRS is an error.
#' @param ... Passed to wri_place() for place names (e.g. quiet, geocode).
#' @return SpatVector (CRS unchanged from the input) or NULL.
#' @keywords internal
#' @noRd
.wri_as_spatvector <- function(x, aoi_crs = NULL, ...) {
  if (is.null(x)) return(NULL)
  crs_in <- .wri_norm_crs(aoi_crs)
  has_own_crs <- TRUE

  if (inherits(x, "SpatVector")) {
    v <- x
  } else if (inherits(x, c("sf", "sfc", "sfg"))) {
    .wri_need("sf", "use an sf object as an area of interest")
    if (inherits(x, "sfg")) x <- sf::st_sfc(x)
    if (inherits(x, "sfc")) x <- sf::st_sf(geometry = x)
    v <- terra::vect(x)
  } else if (inherits(x, "SpatRaster")) {
    v <- terra::as.polygons(terra::ext(x), crs = terra::crs(x))
  } else if (inherits(x, "SpatExtent")) {
    v <- terra::as.polygons(x)
    has_own_crs <- FALSE
  } else if (is.numeric(x) && is.null(dim(x))) {
    if (length(x) != 4L || anyNA(x) || any(!is.finite(x)) ||
        x[1] >= x[3] || x[2] >= x[4]) {
      stop("A numeric area of interest must be c(xmin, ymin, xmax, ymax) ",
           "with xmin < xmax and ymin < ymax.", call. = FALSE)
    }
    v <- terra::as.polygons(terra::ext(x[c(1, 3, 2, 4)]))
    if (is.null(crs_in)) {
      crs_in <- if (all(abs(x) <= 180)) "EPSG:4326" else .wri_grid$crs
    }
    has_own_crs <- FALSE
  } else if (is.data.frame(x) || is.matrix(x)) {
    if (!nrow(x)) stop("The area of interest has no rows.", call. = FALSE)
    xy <- .wri_lonlat_columns(x)
    bad <- !is.finite(xy$lon) | !is.finite(xy$lat)
    if (any(bad)) {
      stop("The area of interest has missing or non-numeric coordinates in ",
           "row(s) ", paste(utils::head(which(bad), 10L), collapse = ", "),
           if (sum(bad) > 10L) ", ...", ". Remove or fix them first.",
           call. = FALSE)
    }
    # keep the other columns (e.g. a site `name`) as attributes
    atts <- NULL
    if (is.data.frame(x) && ncol(x) > 2L) {
      atts <- as.data.frame(x)[, -xy$cols, drop = FALSE]
      rownames(atts) <- NULL
    }
    v <- terra::vect(cbind(xy$lon, xy$lat), type = "points", atts = atts)
    if (is.null(crs_in)) {
      # same rule as a numeric bbox: degrees if they fit, else the WRI grid
      lonlat <- all(abs(xy$lon) <= 180) && all(abs(xy$lat) <= 90)
      crs_in <- if (lonlat) "EPSG:4326" else .wri_grid$crs
    }
    has_own_crs <- FALSE
  } else if (is.factor(x) || is.character(x)) {
    x <- as.character(x)
    if (!length(x) || anyNA(x)) {
      stop("A character area of interest must be place names or a file ",
           "path, without NA.", call. = FALSE)
    }
    if (length(x) == 1L && file.exists(x)) {
      v <- tryCatch(terra::vect(x), error = function(e) {
        stop("Could not read '", x, "' as vector data: ", conditionMessage(e),
             "\nSupply a GeoPackage, shapefile, GeoJSON or other file ",
             "terra::vect() can read.", call. = FALSE)
      })
    } else {
      # place names always come back in EPSG:4326; aoi_crs does not apply
      return(wri_place(x, ...))
    }
  } else {
    stop("Unsupported area of interest of class '", class(x)[1], "'. ",
         "Use a place name, a SpatVector / sf object, a file path, a ",
         "SpatRaster or a numeric bbox c(xmin, ymin, xmax, ymax).",
         call. = FALSE)
  }

  if (!nrow(v)) stop("The area of interest has no features.", call. = FALSE)

  own <- if (has_own_crs) terra::crs(v) else ""
  if (nzchar(own)) {
    if (!is.null(crs_in) && !terra::same.crs(own, crs_in)) {
      stop("The area of interest already has a CRS; do not also supply a ",
           "different `aoi_crs`.", call. = FALSE)
    }
  } else if (!is.null(crs_in)) {
    terra::crs(v) <- crs_in
  } else {
    stop("The area of interest has no CRS. Supply `aoi_crs` (e.g. ",
         "aoi_crs = 4326) or attach a CRS to it.", call. = FALSE)
  }
  v
}
