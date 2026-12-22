# =============================================================================
# Shared internal constants and helpers (used by every module)
# =============================================================================

#' Package-level cache environment
#'
#' Holds the parsed catalog, dictionary, boundaries and benchmarks once they
#' have been read in a session.
#' @keywords internal
#' @noRd
.wri_env <- new.env(parent = emptyenv())

#' The WRI raster grid (identical for all 82 layers)
#'
#' Measured from the hosted COGs on 2026-12-09.
#' @keywords internal
#' @noRd
.wri_grid <- list(
  crs = "EPSG:5070",
  res = 90,
  xmin = -5216639.669534829,
  xmax = -504689.66953482945,
  ymin = 991231.6884919972,
  ymax = 6199081.688491997,
  nrow = 57865L,
  ncol = 52355L,
  overview_factors = c(2L, 4L, 8L, 16L, 32L, 64L, 128L)
)

#' Domain ids in the fixed WRI order, with display labels
#'
#' The order is used for every table and plot so a domain always appears in
#' the same place and with the same colour.
#' @keywords internal
#' @noRd
.wri_domain_ids <- c(
  "air_quality", "communities", "infrastructure", "livelihoods",
  "natural_habitats", "sense_of_place", "species", "water"
)

#' @keywords internal
#' @noRd
.wri_domain_labels <- c(
  air_quality = "Air quality",
  communities = "Communities",
  infrastructure = "Infrastructure",
  livelihoods = "Livelihoods",
  natural_habitats = "Natural habitats",
  sense_of_place = "Sense of place",
  species = "Species",
  water = "Water"
)

#' @keywords internal
#' @noRd
.wri_subdomain_labels <- c(
  iconic_places = "Iconic places",
  iconic_species = "Iconic species"
)

#' Dimension ids in WRI order, with display labels
#' @keywords internal
#' @noRd
.wri_dimension_labels <- c(
  status = "Status",
  resistance = "Resistance",
  recovery = "Recovery",
  resilience = "Resilience",
  domain_score = "Domain score"
)

#' Valid value range for a layer id
#'
#' `WRI_score` and every `*_domain_score` are on 0-100; all other layers are
#' on 0-1.
#'
#' @param id Character vector of layer ids.
#' @return A 2-column numeric matrix (min, max), one row per id; for a single
#'   id a length-2 numeric vector.
#' @keywords internal
#' @noRd
.wri_value_range <- function(id) {
  is_100 <- id == "WRI_score" | grepl("domain_score$", id)
  out <- cbind(min = 0, max = ifelse(is_100, 100, 1))
  if (length(id) == 1L) out[1, ] else out
}

#' Clamp raster or numeric values to a range
#'
#' Coarse COG overviews overshoot the valid range slightly; clamp them.
#' @param x Numeric vector or SpatRaster.
#' @param range Length-2 numeric.
#' @keywords internal
#' @noRd
.wri_clamp <- function(x, range) {
  if (inherits(x, "SpatRaster")) {
    return(terra::clamp(x, lower = range[1], upper = range[2], values = TRUE))
  }
  pmin(pmax(x, range[1]), range[2])
}

#' Require a suggested package
#'
#' @param pkg Package name.
#' @param why Short phrase completing "... is needed to <why>".
#' @keywords internal
#' @noRd
.wri_need <- function(pkg, why) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop(
      "Package '", pkg, "' is needed to ", why, ".\n",
      "Install it with install.packages(\"", pkg, "\").",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

#' Path to a file shipped in inst/extdata (dev or installed)
#'
#' @param file File name inside inst/extdata.
#' @keywords internal
#' @noRd
.wri_extdata <- function(file) {
  pkg_path <- tryCatch(wri_get_pkg_path(), error = function(e) NA_character_)
  if (!is.na(pkg_path)) {
    dev <- file.path(pkg_path, "inst", "extdata", file)
    if (file.exists(dev)) return(normalizePath(dev, winslash = "/"))
  }
  inst <- system.file("extdata", file, package = "firex")
  if (!nzchar(inst)) {
    stop("firex data file not found: ", file, call. = FALSE)
  }
  inst
}

#' Format a number of megabytes for messages
#' @keywords internal
#' @noRd
.wri_fmt_mb <- function(mb) {
  ifelse(
    is.na(mb), "unknown size",
    ifelse(mb >= 1000, sprintf("%.1f GB", mb / 1000), sprintf("%.0f MB", mb))
  )
}

#' Emit a message unless quiet
#' @keywords internal
#' @noRd
.wri_msg <- function(..., quiet = FALSE) {
  if (!isTRUE(quiet)) message(...)
  invisible(NULL)
}
