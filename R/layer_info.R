# =============================================================================
# Public: Single-layer metadata access (0.1 API, kept for backward compat.)
# =============================================================================

#' Get metadata for one WRI layer
#'
#' Returns the STAC metadata row(s) for a single layer, plus its
#' human-readable label, level, units, size and description from the firex
#' layer dictionary. For a printed explanation use [wri_describe()].
#'
#' @param layer_id Character. The layer/item id to look up, e.g.
#'   `"WRI_score"`. See [wri_layers()] for all ids.
#' @param fresh Logical. If `TRUE` (default), re-reads the catalog from disk.
#'   If `FALSE`, reuses the catalog cached in this session.
#'
#' @return A data frame with one row per asset of the layer (one row for
#'   every hosted layer today): the STAC columns of [wri_overview_df()]
#'   followed by `label`, `level`, `units`, `size_mb` and `description`.
#'
#' @examples
#' layer_info("WRI_score", fresh = FALSE)
#' layer_info("water_status", fresh = FALSE)$label
#'
#' @family legacy
#' @export
layer_info <- function(layer_id, fresh = TRUE) {
  if (missing(layer_id) || !is.character(layer_id) || length(layer_id) != 1 ||
      is.na(layer_id) || !nzchar(layer_id)) {
    stop("`layer_id` must be a single non-empty character string.", call. = FALSE)
  }
  if (!is.logical(fresh) || length(fresh) != 1L || is.na(fresh)) {
    stop("`fresh` must be TRUE or FALSE.", call. = FALSE)
  }

  wri_df <- .wri_stac_items(refresh = fresh)
  hits <- wri_df[wri_df$id == layer_id, , drop = FALSE]

  if (nrow(hits) == 0) {
    available_ids <- sort(unique(wri_df$id))
    stop(
      "Layer not found: `", layer_id, "`.",
      .wri_did_you_mean(layer_id, available_ids), "\n\n",
      "Example available layer ids:\n  ",
      paste(utils::head(available_ids, 10), collapse = ", "),
      if (length(available_ids) > 10) "\n  ..." else "",
      "\nSee wri_layers() for all ids or wri_search(\"<words>\") to find one.",
      call. = FALSE
    )
  }

  # Enrich with the dictionary (never fail the 0.1 lookup because of it).
  dict <- tryCatch(.wri_dictionary(), error = function(e) NULL)
  extra <- c("label", "level", "units", "size_mb", "description")
  if (!is.null(dict)) {
    pos <- match(hits$id, dict$id)
    for (col in extra) hits[[col]] <- dict[[col]][pos]
  }
  rownames(hits) <- NULL
  hits
}
