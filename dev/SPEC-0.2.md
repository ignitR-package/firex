# firex 0.2.0 — design spec ("blow it out")

Owner: Carlo Broderick (maintainer). Written 2026-12-09.
Goal: turn firex from "4 functions that stream a COG" into the go-to toolkit for
**finding, fetching, summarizing and visualizing** the Wildfire Resilience Index
(WRI) — while staying simple to learn (six headline verbs) and CRAN-clean.

0.1.0 is pending at CRAN. 0.2.0 lives on branch `firex-0.2-expansion`;
nothing here is pushed or submitted without Carlo's OK.

---------------------------------------------------------------------------
## 1. What the WRI is (facts the code relies on)

* 8 domains: air_quality, communities, infrastructure, livelihoods,
  natural_habitats, sense_of_place, species, water.
  Sense of place has two sub-domains: iconic_places, iconic_species.
* Dimensions: status, resistance, recovery, resilience, domain_score.
* Formulas (wri-public/templates_and_functions/score_calculation_template.R):
  - status / resistance / recovery = mean of their indicators (na.rm), 0–1
  - resilience = 1 − (1 − resistance) × (1 − recovery)
  - domain_score = mean(status, resilience) × 100  (0–100)
  - WRI_score = unweighted mean of the 8 domain scores; sense_of_place is the
    mean of iconic_places + iconic_species domain scores first.
* Grid: EPSG:5070 (CONUS Albers), 90 m, 52,355 × 57,865 cells, extent
  x −5,216,640 … −504,690, y 991,232 … 6,199,082. 82 COGs on KNB, ~25 GB.
  Study region: 12 western US states + British Columbia + Yukon.
* Value ranges / nodata / overviews: see §8 "Data facts" (measured).

Catalog quirks to fix in the parsed catalog (NOT by editing STAC JSON):
* `WRI_score` has wri_domain "unknown" → level "index", domain NA.
* Sense-of-place aggregates carry wri_domain "sense_of_place" while their
  indicators carry iconic_places / iconic_species → domain = sense_of_place,
  subdomain = iconic_places | iconic_species for all of them.
* iconic_species indicators `*_area_recovery`, `*_traits_recovery`,
  `*_traits_resistance` have NULL dimension → recovery/recovery/resistance.
* `infrastructure_resistance_wildland_urban_interface_test` is a leaked test
  layer → `experimental = TRUE`, hidden from wri_layers() by default.
* STAC item bbox is garbage (−146…173.7 lon; antimeridian artefact of
  reprojecting the 5070 extent). Overlap checks must use the true 5070 extent.
* `get_layer()` 0.1 crops to the AOI *extent* only — polygons are never used
  to mask. 0.2 masks to the real geometry (mask = TRUE default).

---------------------------------------------------------------------------
## 2. Headline API (README "six verbs")

```r
wri_layers()                 # what's in the index (tidy, filterable, searchable)
wri_place("Butte County, CA")# names -> polygons (bundled boundaries + geocoder)
wri_get(ids, aoi, res)       # fetch one or many layers as an aligned SpatRaster
wri_map(x)                   # beautiful ggplot map in one call
wri_profile(place)           # place "report card" across all domains
wri_explorer()               # point-and-click Shiny explorer
```

Everything else supports these. Back-compat: `wri_overview()`,
`wri_overview_df()`, `layer_info()`, `get_layer()`, `query_stac_flexible()`
keep working with the same arguments/return types (new optional args only).

---------------------------------------------------------------------------
## 3. Module contracts (file ownership)

Conventions for every module
* Base R + terra + ggplot2 + rstac + stats/utils/grDevices/tools only in
  Imports. Anything else (leaflet, shiny, sf, htmlwidgets) is Suggests and
  guarded with `rlang`-free `requireNamespace()` checks via
  `.wri_need(pkg, why)` (in R/utils-internal.R).
* Every exported function: roxygen docs with @param/@return/@examples
  (examples that hit the network wrapped in `\donttest{}` **and** guarded by
  `if (interactive())` or `\dontrun` only when unavoidable), @family tag,
  @export. Internal helpers prefixed `.wri_` with @noRd.
* Errors: `stop(..., call. = FALSE)` with a message that says what to do.
  Messages via `message()`; respect `quiet = FALSE` args.
* Never change global state without restoring it (CRAN). GDAL config is
  set/restored by `.wri_with_gdal_config()`.
* No writes outside tempdir() unless the user passes a path or opts into the
  cache (`options(firex.cache = TRUE)` or `cache = TRUE`).
* Tests in tests/testthat/test-<module>.R. Offline by default; anything
  touching KNB or Nominatim uses `skip_if_not_remote()` (helper, checks
  `FIREX_RUN_REMOTE_TESTS=true` + `skip_on_cran()` + `skip_if_offline()`).
  Build synthetic SpatRasters on the real 5070 grid for viz/analysis tests.
* Do NOT edit NAMESPACE, DESCRIPTION or man/ by hand — the integrator runs
  roxygen. Test with `pkgload::load_all(export_all = TRUE)`.

### A. Catalog & dictionary — R/catalog.R, R/describe.R,
###    inst/extdata/layer_dictionary.csv, R/wri_overview*.R, R/layer_info.R
* `.wri_catalog(refresh = FALSE)`: reads STAC tree once per session into
  a package environment cache; `fresh = FALSE` in wri_overview()/layer_info()
  now uses the cache (TRUE still rebuilds). Joins the dictionary.
* `layer_dictionary.csv` — one row per id (82). Columns:
  id, label (human title, sentence case, e.g. "Water — resistance"),
  short_label (≤ 28 chars, for facets), level (index|domain|dimension|indicator),
  domain, subdomain, dimension, indicator, description (1–2 plain sentences,
  what it measures and which way is good), source (data source summary),
  units ("score 0–100" or "indicator 0–1"), higher_is_better (TRUE),
  experimental (TRUE only for the _test layer), size_mb (numeric; "2.01K" →
  2010). Content from wri-public domain READMEs; never invent sources.
* `wri_layers(domain = NULL, dimension = NULL, level = NULL, search = NULL,
   include_experimental = FALSE)` → data.frame, class c("wri_layers",
  "data.frame"), columns: id, label, level, domain, subdomain, dimension,
  indicator, units, size_mb, url, description, experimental. Args accept
  vectors; domain matching accepts labels ("Air quality") and ids, case-
  insensitive, and subdomains (iconic_places). `print.wri_layers` = compact
  grouped listing (domain headers, then id · label · size), with the total.
* `wri_search(pattern, fields = c("id","label","description"))` → ranked
  wri_layers rows (exact id > label > description; fixed = FALSE regex,
  case-insensitive; multiple words = AND).
* `wri_domains()` → data.frame: domain, label, description, color (from
  wri_palette("domains")), n_layers, n_indicators, subdomains.
* `wri_describe(id)` → prints a "card" (label, id, level, parent chain
  WRI › Domain › Dimension, what it measures, formula for aggregates,
  source, units, size, URL); returns the one-row data.frame invisibly.
  Unknown id → error with "Did you mean" suggestions (agrep).
* `wri_tree(domain = NULL)` → prints the hierarchy (WRI score → domains →
  dimensions → indicators) with box-drawing characters; returns an edge
  data.frame (parent, child, level) invisibly.
* `wri_children(id)` / `wri_parent(id)` → ids one level down / up.
* `wri_check_availability(ids = NULL, timeout = 10)` → data.frame (id, url,
  available, status_code, size_mb_remote, last_modified) via curl HEAD
  (`utils::curlGetHeaders`, no new deps).
* Fix print.wri_overview double newlines; return invisible(x).

### B. Places & boundaries — R/places.R, data-raw/boundaries.R,
###    inst/extdata/wri_boundaries.gpkg
* Bundled boundaries (EPSG:4326, simplified, total ≤ 1.2 MB):
  admin1 = 12 study states + BC + Yukon (name, abbrev, country, type);
  admin2 = all counties in the 12 states (name, state, state_abbrev, fips).
  Sources: US Census cartographic boundary 1:20m (2023); Natural Earth
  10m admin-1 for Canada. Built by data-raw/boundaries.R (in .Rbuildignore),
  attribution in inst/extdata/README-boundaries.md + DESCRIPTION.
* `wri_boundaries(level = c("state","county"), states = NULL)` → SpatVector.
* `wri_study_area()` → dissolved outline SpatVector of the 14 admin1 units.
* `wri_place(name, type = c("auto","state","county","geocode"),
   geocode = TRUE, quiet = FALSE)` → SpatVector polygon(s) EPSG:4326 with
  columns name, type, source. Matching rules (case/space/punctuation
  insensitive): "California" / "CA" / "british columbia" / "BC" → admin1;
  "Butte County, CA" / "Butte, California" / "butte county california" →
  admin2; ambiguous county without state → error listing the candidates.
  Vector of names → one feature per name. If nothing matches and geocode =
  TRUE → OpenStreetMap Nominatim (https://nominatim.openstreetmap.org/search,
  format=geojson, polygon_geojson=1, limit=1, User-Agent "firex R package
  (https://github.com/ignitR-package/firex)"), max 1 request/second; point
  results are buffered 1 km with a message. Nominatim use is documented as
  an online, opt-out feature.
* `wri_point(lon, lat, buffer_km = 1)` → buffered polygon(s) (vectorised).
* `get_layer()` / `wri_get()` accept a character AOI that is not an
  existing file path → `wri_place()`.

### C. Retrieval — R/get_layer.R, R/retrieve.R, R/cache.R, R/gdal.R,
###    R/resolve_aoi.R (extend), R/check_extent_overlap.R (fix)
* `.wri_with_gdal_config(code)`: sets GDAL_DISABLE_READDIR_ON_OPEN=EMPTY_DIR,
  CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif, GDAL_HTTP_MULTIRANGE=YES,
  GDAL_HTTP_MERGE_CONSECUTIVE_RANGES=YES, VSI_CACHE=TRUE,
  GDAL_HTTP_MAX_RETRY=3, GDAL_HTTP_RETRY_DELAY=1 for the duration and
  restores prior values (terra::getGDALconfig/setGDALconfig).
* resolve_aoi() additionally returns attr "geom" = the true geometry
  (SpatVector polygons/points) when the input had one (sf, SpatVector,
  file, place), else the extent polygon. Existing attrs unchanged.
* Overlap check uses the true grid extent in EPSG:5070 (constant from §1)
  after projecting the AOI; same messages/status ("inside"/"partial"/
  "none") so the 0.1 tests still pass.
* `get_layer(id, aoi = NULL, aoi_crs = NULL, mask = TRUE, res = NULL,
   cache = getOption("firex.cache", FALSE), quiet = TRUE)`:
  - `res` = NULL (native 90 m), a number in metres (≥ 90), or "auto"
    (pick the finest overview keeping ≤ `getOption("firex.max_cells", 4e6)`
    cells for the AOI/full extent). Implemented with GDAL overviews via
    `terra::rast(vsi, opts = "OVERVIEW_LEVEL=k")` (k = 0-based level whose
    resolution ≤ res; finest if none), falling back to read+aggregate.
  - mask = TRUE masks to the AOI geometry (polygons only; bbox = no-op).
  - names(result) <- id; terra::time/metadata untouched; values in memory
    only when the crop is small (let terra decide).
  - Errors keep 0.1 wording ("Failed to retrieve layer '...'\nURL: ...").
* `wri_get(ids, aoi = NULL, aoi_crs = NULL, mask = TRUE, res = NULL,
   cache = ..., quiet = FALSE)` → multi-layer SpatRaster (names = ids).
  `ids` may be a character vector, a wri_layers data.frame, or a domain
  shorthand via `wri_layers(domain = ...)`. Progress message per layer
  unless quiet. Resolves the AOI once.
* `wri_get_domain(domain, aoi = NULL, ..., level = c("dimension","indicator",
   "all"))` → convenience over wri_get().
* `wri_download(ids, dest_dir, overwrite = FALSE, quiet = FALSE)` → full
  COG files (utils::download.file, mode "wb", resumable not required),
  returns paths invisibly. `dest_dir` is required (no default).
  Message with total size first.
* Cache: `wri_cache_dir()` (tools::R_user_dir("firex","cache")),
  `wri_cache_list()`, `wri_cache_clear(ask = interactive())`. Key = md5 of
  id + AOI WKT + res + mask (write key text to a tempfile, tools::md5sum).
  Cached as GeoTIFF; only when cache = TRUE.
* `wri_vsi_path(id)` → "/vsicurl/<url>" for power users (QGIS/GDAL).

### D. Analysis — R/analysis.R, R/profile.R, R/formulas.R,
###    inst/extdata/wri_benchmarks.csv, data-raw/benchmarks.R
* Formulas (vectorised; work on numerics AND SpatRasters):
  `wri_resilience(resistance, recovery)`,
  `wri_domain_score(status, resilience)` (×100),
  `wri_composite(...)` / list of 8 domain scores (sense_of_place handled:
  if iconic_places & iconic_species given, average them first).
* `wri_stats(x, probs = c(.1,.25,.5,.75,.9))` → data.frame per layer: layer,
  n_cells, n_valid, pct_valid, mean, sd, min, q10…q90, max.
* `wri_extract(x, places, fun = "mean", ids = NULL, ..., res = NULL)`:
  x = SpatRaster or NULL with ids (fetch per place). places = SpatVector
  (polys or points), sf, or character (wri_place). Returns tidy
  data.frame: place, layer, value, n_cells (polys). fun ∈ mean, median,
  min, max, sd, or a function.
* `wri_classify(x, breaks = c(0,20,40,60,80,100), labels = c("Very low",
  "Low","Moderate","High","Very high"))` → categorical SpatRaster
  (terra levels); for 0–1 indicators breaks scale automatically.
* `wri_hotspots(x, prob = 0.1, direction = c("low","high"), as_polygons =
  FALSE)` → 1/NA raster (or dissolved polygons) for the lowest/highest
  `prob` share of cells.
* `wri_relative(x, benchmark = c("west","aoi"))` → x minus West-wide median
  (from wri_benchmarks) — feeds diverging maps.
* `wri_correlation(x, method = "spearman", sample = 1e5)` → matrix (class
  wri_correlation) with plot method.
* `wri_benchmarks()` → bundled West-wide stats per layer (computed from the
  coarse overview by data-raw/benchmarks.R): id, mean, median, sd, q10, q25,
  q75, q90, n.
* `wri_profile(place, res = "auto", include = c("domain_score","status",
  "resistance","resilience"), aoi_crs = NULL, quiet = FALSE)` → data.frame
  class c("wri_profile","data.frame"): place, domain, domain_label,
  dimension, id, mean, median, q25, q75, west_median, diff_vs_west, n_cells.
  Includes the WRI_score row (domain = "wri"). print = cli-free text
  scorecard with unicode bars (█ ░) and ▲▼ vs West. plot() →
  wri_plot_profile(). `as.data.frame` strips class.
* `wri_compare(places, ...)` → rbind of profiles (class wri_comparison)
  with plot method → wri_plot_compare().
* `wri_as_df(x, xy = TRUE, na.rm = TRUE, max_cells = 5e5)` → data.frame
  (spatSample regular when bigger).

### E. Static visualization — R/palettes.R, R/theme.R, R/map.R,
###    R/plots.R
Design rules (from the dataviz method; applies to every plot):
* Score magnitude = **sequential, one hue, light → dark** ("wri" ramp,
  validated blue ramp #cce3fd … #0e3d7e; light = low resilience). Optional
  palette = "viridis" / "inferno" / "mako" (grDevices::hcl.colors).
* "Compared to the West" = **diverging**: red (below West median) ↔ gray
  midpoint (#efefef) ↔ blue (above), equal arms, symmetric limits.
* Domains = **categorical, fixed order** (never cycled), slot order:
  air_quality #257de0, communities #f47230, infrastructure #00b894,
  livelihoods #f2a600, natural_habitats #ee7fac, sense_of_place #008a17,
  species #6a4ce2, water #ec4647. Domain colors are used only where
  identity matters (profile/compare dot+bar charts, legends) — never on maps.
* Thin marks, recessive grid, no chart junk; one axis only; direct labels
  where ≤ 4 series; text in text inks (#191919 / #666666), not series
  colors; titles say what the reader should see; captions cite the source
  ("Data: Wildfire Resilience Index (NCEAS), layer <id>").
* `wri_palette(name = c("wri","diverging","domains","viridis","mako",
  "inferno"), n = NULL, reverse = FALSE)` → hex vector (named for domains).
* `theme_wri(base_size = 11, map = FALSE)` (ggplot2 theme; map = TRUE drops
  axes/grid). `scale_fill_wri_c(palette = "wri", limits = NULL, ...)`,
  `scale_fill_wri_d()` (classified), `scale_fill_wri_diverging(midpoint=0)`,
  `scale_colour_wri_domain()`, `scale_fill_wri_domain()`.
* `wri_map(x, aoi = NULL, title = NULL, subtitle = NULL, palette = "wri",
   boundaries = c("auto","state","county","none"), relative = FALSE,
   classify = FALSE, max_cells = 1e6, legend_title = NULL)` → ggplot.
  x = SpatRaster (first layer if many → warn) or a layer id (then fetched
  with res = "auto" over aoi, whole West if NULL). Raster drawn with
  geom_raster from wri_as_df (5070), state/county lines from
  wri_boundaries() projected to 5070 (white 0.25 lines over data + gray
  outline), AOI outline dark 0.6, coord_sf-free (coord_equal with
  expand = FALSE). Legend: horizontal bar at bottom, 0–100 ticks, title =
  label + units. Title defaults to dictionary label; subtitle defaults to
  "Mean <x> · <place>". relative = TRUE → diverging vs West median.
  classify = TRUE → 5 ordinal classes (ordinal ramp steps 250–700).
* `wri_map_grid(x, ncol = NULL, shared_scale = TRUE, ...)` → small
  multiples (facet_wrap on layer label) — one shared legend.
* `wri_map_domains(aoi = NULL, res = "auto")` → fetches the 8 domain
  scores and calls wri_map_grid (plus the WRI score as a 9th panel).
* `wri_map_bivariate(x, y, n = 3, labels = NULL)` → 3×3 bivariate
  choropleth (validated blue×orange scheme, e.g. Stevens) with a legend
  square inset via annotation_custom (no patchwork dependency).
* `wri_plot_profile(profile, show_west = TRUE)` → horizontal lollipop per
  domain (domain identity color dots), x 0–100, West median tick (gray),
  value direct-labelled, sorted by score; WRI score as a bold reference
  line. Facet by dimension when multiple dimensions.
* `wri_plot_scorecard(profile)` → domains × dimensions tile heatmap, value
  text in each cell (text ink, auto light/dark for contrast), "wri" ramp.
* `wri_plot_compare(comparison, dimension = "domain_score")` → Cleveland
  dot plot: rows = domains, dots = places (≤ 3 places → categorical slots
  1–3 with direct labels; > 3 → facets by place).
* `wri_plot_distribution(x, by = NULL)` → histogram with sequential-ramp
  fill by bin + median line & label; multiple layers → small multiples.
* `wri_plot_correlation(x)` → lower-triangle heatmap, diverging ramp,
  coefficients printed.
* `wri_plot_structure()` → sunburst of the index (inner ring domains in
  domain colors, middle dimensions, outer indicators) via geom_rect +
  coord_polar; labels for domains; caption counts.
* `plot.wri_profile`, `plot.wri_comparison`, `plot.wri_correlation`,
  `autoplot` NOT used (avoid ggplot2 generics registration pitfalls).

### F. Interactive — R/leaflet.R, R/explorer.R, inst/explorer/app.R
* `wri_map_interactive(x, aoi = NULL, palette = "wri", opacity = 0.8,
   basemap = "CartoDB.Positron")` → leaflet widget: raster reprojected to
  3857 by leaflet::addRasterImage (max ~4 MB: aggregate first), legend,
  AOI outline, layer control for multi-layer x, popups not required.
  Suggests: leaflet.
* `wri_explorer(launch.browser = interactive())` → shiny app in
  inst/explorer/app.R: sidebar (domain → layer picker, place text box with
  wri_place, resolution select), main tabs: Map (leaflet), Profile (plot +
  table), About layer (wri_describe card). Suggests: shiny, leaflet.

### G. Docs — README.md (+ man/figures gallery), NEWS.md, vignettes,
###    _pkgdown.yml
* README: hero image (West-wide WRI map), the six verbs, gallery grid of 6
  real figures, install, citation, data credit.
* Vignettes (eval = FALSE for network; figures pre-rendered PNG ≤ 120 KB
  each, generated by inst/figures/*.R scripts that write to tempdir() by
  default): keep the 4 existing; add "firex" (Getting started),
  "mapping" (Mapping the WRI), "place-profiles" (Report cards for places),
  "analysis-recipes" (extract, hotspots, bivariate, formulas).
* _pkgdown.yml reference sections: Discover · Places · Retrieve · Analyze ·
  Visualize · Interactive · Formulas · Legacy 0.1 API.
* NEWS.md 0.2.0 entry; DESCRIPTION Version 0.2.0.

---------------------------------------------------------------------------
## 4. Non-goals (parked)
* Recomputing indicators / re-running the pipeline.
* Time series (the index is a single 2024 snapshot today).
* Vector tiles / web hosting.

## 8. Data facts (measured 2026-12-09 from KNB with GDAL 3.9)
* All 82 COGs: float32, nodata = NaN, LZW, 512×512 tiles, 52,355 × 57,865
  (same grid for every layer), internal overviews at factors 2,4,8,16,32,64,
  128 (0-based OVERVIEW_LEVEL 0…6 → 180 m … 11.5 km).
* Study area = 12 states AK, AZ, CA, CO, ID, MT, NV, NM, OR, UT, WA, WY +
  British Columbia + Yukon. **Alaska is 22% of the index area**; BC 15%.
* Value ranges: `*_domain_score` and `WRI_score` are 0–100; every other layer
  (status/resistance/recovery/resilience aggregates and all indicators) is
  0–1. Higher = more resilient everywhere.
* **Overviews are NaN-eroded for about half the layers.** They were built
  with NaN-propagating averaging, so any NaN in a 2×2 window poisons the
  parent: e.g. communities_domain_score valid share in a Sacramento window is
  74% native → 58% (2×) → 39% (4×) → 22% (8×) → 7% (16×) → 0% (≥ 64×).
  WRI_score, species*, iconic_species*, water* are healthy (≥ 96%).
  → inst/extdata/overview_health.csv (data-raw/layer_facts.py) gives, per
  layer and level, valid_frac, rel_to_wri and rel_to_native. firex treats a
  level as *usable* when rel_to_native ≥ 0.9.
  → `res = "auto"` must only use usable levels; otherwise read the finest
  level needed (native for small AOIs) and `terra::aggregate(fun = "mean",
  na.rm = TRUE)` to the target resolution; if that read exceeds
  `getOption("firex.max_read_cells", 2.5e8)` native cells, fall back to the
  best available overview with a warning naming the coverage loss.
  (Recommendation for the data team: rebuild KNB overviews with
  `gdaladdo -r average` after declaring nodata = NaN.)
* Overview values overshoot the valid range slightly (cubic-like resampling,
  e.g. water_status −0.07…1.08). firex clamps coarse reads to [0, 1] or
  [0, 100].
* Coarse read speed: one 128× overview ≈ 1–2 s over HTTP.
* Band descriptions inside the files are inconsistent ("mean", "lyr.1",
  wrong names) — never use them; always name layers by catalog id.
* Benchmarks (West-wide distribution per layer) come from a seeded cluster
  sample of 48 native 512×512 blocks (~12.6 M cells) — not from overviews.
