# =============================================================================
# Interactive explorer (module F): wri_explorer()
#
# The Shiny app itself lives in inst/explorer/app.R so it can also be run
# with shiny::runApp() or deployed as-is. This file only finds and launches
# it.
# =============================================================================

#' Explore the WRI in your browser
#'
#' Opens the **WRI Explorer**, a point-and-click Shiny app for browsing the
#' Wildfire Resilience Index without writing code:
#'
#' * **Map**: pick a domain and a layer, type a place (a state, a county such
#'   as "Butte County, CA", a city, or any place OpenStreetMap knows) and see
#'   the scores on an interactive map ([wri_map_interactive()]), with light,
#'   satellite and terrain basemaps.
#' * **Profile**: a report card for the place across all eight domains
#'   ([wri_profile()]) with a chart and a table, compared with the West.
#' * **Layer info**: what the selected layer measures, how it is computed,
#'   its source and download link ([wri_describe()]).
#' * **About**: the index and its credits.
#'
#' Data are streamed from KNB as you go, so the explorer needs an internet
#' connection. Whole-West maps use coarse overviews and take a few seconds;
#' finer resolutions are available once a place is chosen.
#'
#' @param launch.browser Open the app in a web browser (default: in
#'   interactive sessions). Passed to [shiny::runApp()].
#' @param layer Layer id selected at start (default `"WRI_score"`).
#' @param place Optional place name shown at start, e.g.
#'   `"Butte County, CA"`.
#' @param port Port to serve the app on; `NULL` picks a free one.
#' @param ... Further arguments to [shiny::runApp()], e.g. `host`.
#'
#' @return Called for its side effect of running the app; returns the value
#'   the app was stopped with, invisibly.
#'
#' @examples
#' \donttest{
#' if (interactive()) {
#'   wri_explorer()
#'   wri_explorer(layer = "water_domain_score", place = "Butte County, CA")
#' }
#' }
#' @family interactive
#' @export
wri_explorer <- function(launch.browser = interactive(), layer = "WRI_score",
                         place = NULL, port = NULL, ...) {
  .wri_need("shiny", "run the WRI Explorer")
  .wri_need("leaflet", "draw the WRI Explorer maps")
  if (!is.character(layer) || length(layer) != 1L || is.na(layer) ||
      !nzchar(layer)) {
    stop("`layer` must be a single layer id, e.g. \"WRI_score\".",
         call. = FALSE)
  }
  layer <- .wri_layer_row(layer)$id  # canonical id, "Did you mean" on typos
  if (!is.null(place) && (!is.character(place) || length(place) != 1L ||
                          is.na(place))) {
    stop("`place` must be a single place name, e.g. \"Butte County, CA\".",
         call. = FALSE)
  }
  app_dir <- .wri_explorer_dir()

  # The app reads its start-up choices from options; restore them on exit.
  old <- options(firex.explorer.layer = layer,
                 firex.explorer.place = place)
  on.exit(options(old), add = TRUE)
  args <- list(appDir = app_dir, launch.browser = launch.browser, ...)
  if (!is.null(port)) args$port <- port
  invisible(do.call(shiny::runApp, args))
}

#' Locate the explorer app directory (installed or dev / load_all)
#'
#' pkgload's system.file() shim covers load_all(); the explicit dev lookup
#' is a fallback for sessions where the shim is not in effect.
#' @keywords internal
#' @noRd
.wri_explorer_dir <- function() {
  inst <- system.file("explorer", package = "firex")
  if (nzchar(inst) && file.exists(file.path(inst, "app.R"))) return(inst)
  pkg_path <- tryCatch(wri_get_pkg_path(), error = function(e) NA_character_)
  if (!is.na(pkg_path)) {
    dev <- file.path(pkg_path, "inst", "explorer")
    if (file.exists(file.path(dev, "app.R"))) {
      return(normalizePath(dev, winslash = "/"))
    }
  }
  stop("The WRI Explorer app was not found in the firex installation.\n",
       "Reinstall firex, e.g. install.packages(\"firex\").", call. = FALSE)
}
