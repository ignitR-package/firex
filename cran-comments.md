## Submission

This is an update from firex 0.1.0 to 0.2.0. If 0.1.0 is still in the
incoming queue when this is submitted, please treat 0.2.0 as superseding it.

firex 0.2.0 adds functions to discover, retrieve, summarize and map the
Wildfire Resilience Index. See NEWS.md for details. All 0.1.0 functions keep
their arguments and return types. The one deliberate behaviour change is that
`get_layer()` now masks polygon areas of interest by default (`mask = TRUE`).

## R CMD check results

0 errors | 0 warnings | 1 note

* "New submission" (0.1.0 has not been published yet).
* The same NOTE lists 4 pkgdown article URLs in README.md as 404. They
  resolve once the pkgdown site for 0.2.0 is deployed (see the checklist
  below).

The source tarball built by `R CMD build` is about 2.5 MB.

## Test environments

* Local: macOS 15.6 (x86_64), R 4.6.1, GDAL 3.10.3, PROJ 9.6.0, GEOS 3.13.1:
  `R CMD check --as-cran --no-manual` (the PDF manual was not built because
  no LaTeX is installed on this machine). The full test suite, including the
  opt-in remote tests against the hosted data, passed: 373 test blocks.
* TODO before submitting: GitHub Actions R-CMD-check matrix, the full CRAN
  release-candidate workflow (with the PDF manual), and win-builder
  (release and devel).

## Pre-submission checklist (maintainer only; delete before submitting)

* The first example that touches terra (`wri_as_df`) carries the one-off
  GDAL/PROJ start-up time (about 4.7 s locally; the example itself takes
  0.04 s). If a check machine reports it over 5 s, this is the reason.
* Merge the release branch into `main` on GitHub and deploy the pkgdown
  site (<https://ignitr-package.github.io/firex/>) before submitting. The
  README links to pkgdown articles, and its gallery images are absolute
  `https://raw.githubusercontent.com/ignitR-package/firex/main/man/figures/`
  URLs (the gallery PNGs are kept out of the tarball by `.Rbuildignore` to
  save about 1.9 MB). Check that these URLs resolve, because `R CMD check`
  does not check `<img src>` links.

## Notes for CRAN

* **Network use.** The data are Cloud-Optimized GeoTIFFs hosted on the
  Knowledge Network for Biocomplexity (KNB),
  <https://knb.ecoinformatics.org/data/wri-data-processing/cogs/>. Examples
  that need the network are wrapped in `\donttest{}` and
  `if (interactive())`. Vignettes that need the network have `eval = FALSE`
  and use pre-rendered figures. Remote tests are opt-in: they run only when
  `FIREX_RUN_REMOTE_TESTS=true`, and they are skipped on CRAN and when
  offline.
* **Geocoding.** `wri_place()` can look up place names that are not bundled
  with OpenStreetMap Nominatim. This is documented as an online feature that
  can be switched off (`geocode = FALSE`). It follows the Nominatim usage
  policy: at most 1 request per second, a User-Agent that identifies the
  package, and session caching. Examples and tests do not call it on CRAN.
* **Files and global state.** firex writes nothing outside `tempdir()`
  unless the user gives a path (`wri_download(dest_dir = )`) or opts into the
  cache (`cache = TRUE` or `options(firex.cache = TRUE)`, stored in
  `tools::R_user_dir("firex", "cache")`). GDAL configuration options and R
  options that a function changes are restored on exit.
* **Bundled data.** `inst/extdata/` holds public-domain boundaries (US Census
  Bureau, Natural Earth) and small CSV tables derived from the hosted data.
  Their provenance and build scripts are documented in
  `inst/extdata/README-boundaries.md`.
* **Dependencies.** rstac was replaced by jsonlite. ggplot2 is now in
  Imports. leaflet, shiny, bslib, sf and htmlwidgets are in Suggests and
  checked with `requireNamespace()` before use.
