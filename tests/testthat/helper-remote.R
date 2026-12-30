# Skip a test unless remote (KNB / Nominatim) tests were explicitly requested.
skip_if_not_remote <- function() {
  testthat::skip_on_cran()
  if (!identical(tolower(Sys.getenv("FIREX_RUN_REMOTE_TESTS")), "true")) {
    testthat::skip("Remote tests are opt-in: set FIREX_RUN_REMOTE_TESTS=true.")
  }
  testthat::skip_if_offline("knb.ecoinformatics.org")
}

# A small synthetic raster on the real WRI grid (EPSG:5070, 90 m) so offline
# tests exercise the same geometry as hosted layers. Values are deterministic.
fake_wri_raster <- function(ids = "WRI_score", nrow = 40, ncol = 50,
                            xmin = -2200000, ymin = 1950000, scale = NULL) {
  out <- lapply(seq_along(ids), function(i) {
    r <- terra::rast(
      nrows = nrow, ncols = ncol,
      xmin = xmin, xmax = xmin + ncol * 90,
      ymin = ymin, ymax = ymin + nrow * 90,
      crs = "EPSG:5070"
    )
    hi <- if (!is.null(scale)) scale else if (ids[i] == "WRI_score" || grepl("domain_score$", ids[i])) 100 else 1
    v <- (seq_len(nrow * ncol) * (7 + i)) %% 997 / 996 * hi
    v[seq(5, length(v), by = 37)] <- NA
    terra::values(r) <- v
    names(r) <- ids[i]
    r
  })
  do.call(c, out)
}
