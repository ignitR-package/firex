# firex 0.2.0

firex 0.2.0 turns the package from a four-function COG reader into a toolkit
for **finding, fetching, summarizing and mapping** the Wildfire Resilience
Index. The workflow centres on six verbs: `wri_layers()`, `wri_place()`,
`wri_get()`, `wri_map()`, `wri_profile()` and `wri_explorer()`. All 0.1
functions keep their arguments and return types.

## New features

### Discover the index

* `wri_layers()` returns a clean, labelled table of the 82 layers, filterable
  by `domain`, `dimension`, `level` and `search`. It prints as a compact
  listing grouped by domain with download sizes (`print.wri_layers()`).
* `wri_search()` does ranked keyword search over ids, labels and
  descriptions by default (sources, units and other columns via `fields`).
* `wri_describe()` prints a card for a layer: what it measures, where it
  sits in the hierarchy, how it is calculated, its source, units, size and
  URL. Unknown ids get "Did you mean" suggestions.
* `wri_tree()` prints the index hierarchy. `wri_children()` and
  `wri_parent()` navigate it. `wri_domains()` is a reference table of the
  eight domains with their plot colours.
* `wri_check_availability()` checks with HTTP `HEAD` requests that the
  hosted files are reachable.
* A bundled layer dictionary (`inst/extdata/layer_dictionary.csv`) gives
  every layer a label, a short label, a plain-language description, its
  data sources, units and size.

### Places

* `wri_place()` turns names into polygons: states and provinces
  (`"California"`, `"BC"`), counties (`"Butte County, CA"`, `"butte co
  ca"`) and cities (a 10 km circle). Names that are not bundled are
  optionally geocoded with OpenStreetMap Nominatim (`geocode = TRUE`). The
  geocoder is limited to 1 request per second and identifies firex in its
  User-Agent. Ambiguous county names are an error that lists the
  candidates. Geocoded names that start with "Fort" or "Mount", or end in
  a state or province, are looked up with the text you typed, and
  `"<Name> Co"` is no longer silently read as a county in Colorado.
* `wri_point()` makes buffered circles (or plain points with
  `buffer_km = 0`) from coordinates.
* `wri_boundaries()`, `wri_study_area()` and `wri_place_names()` give
  offline access to the bundled boundaries (US Census 2023 1:20m and Natural
  Earth, both public domain).
* Every function that takes an `aoi` now also accepts place names, `sf`
  bounding boxes (`sf::st_bbox()`) and objects from the raster and sp
  packages. terra CRS detection also works when the raster package is
  loaded.

### Retrieve

* `wri_get()` fetches several layers as one aligned multi-layer
  `SpatRaster`, resolving the AOI once. `wri_get_domain()` fetches a whole
  domain.
* `get_layer()` and `wri_get()` gain `res`: native 90 m (`NULL`), any
  coarser cell size in metres, or `"auto"`, which reads a whole-West map of
  `WRI_score` in seconds (layers with eroded overviews take longer; see
  "Data findings").
* Coarse reads are exact (the mean of the valid native cells) up to
  `options(firex.exact_read_cells)` native cells (default 2e7: counties and
  metro areas). Larger reads use the COGs' internal overviews where they
  are usable, and otherwise average native cells up to
  `options(firex.max_read_cells)` (default 2.5e8) before falling back to an
  overview with a coverage warning (see "Data findings"). Coarse values are
  clamped to the layer's valid range.
* Optional on-disk cache: `cache = TRUE` or `options(firex.cache = TRUE)`,
  with `wri_cache_dir()`, `wri_cache_list()` and `wri_cache_clear()`.
  Nothing is written unless you opt in, and `wri_cache_clear()` deletes only
  files that firex wrote.
* `wri_download()` saves whole COGs to a folder you choose.
* `wri_vsi_path()` returns `/vsicurl/` paths for QGIS, GDAL, rasterio or
  `terra::rast()`.
* Remote reads use tuned GDAL settings (multi-range requests, retries, no
  directory listing). These are set only for the duration of the read and
  then restored.

### Analyze

* `wri_profile()` builds a report card for a place across all domains and
  dimensions: mean, median, IQR, West-wide median, difference and
  percentile. It prints as a text scorecard and plots with `plot()`.
  `wri_compare()` profiles several places side by side.
* `wri_benchmarks()` gives bundled West-wide statistics for every layer.
* `wri_extract()` returns tidy values for many polygons or points, either
  from a raster you already have or by fetching each place.
* `wri_stats()`, `wri_classify()`, `wri_hotspots()`, `wri_relative()`,
  `wri_correlation()` (with `print()` and `plot()` methods) and
  `wri_as_df()`. Quantile classes from `wri_classify()` always include the
  lowest and highest cells, and `wri_hotspots()` warns when tied values
  flag far more cells than `prob` asks for.

### Formulas

* `wri_dimension_score()`, `wri_resilience()`, `wri_domain_score()` and
  `wri_composite()` implement the published WRI formulas on numbers and
  rasters, so you can rebuild a score or run what-if scenarios.
  `wri_composite()` takes optional `weights`.

### Visualize

* `wri_map()` draws a publication-ready map in one call: the sequential WRI
  ramp, state and county lines, the AOI outline, a legend and a source
  caption. Options cover a relative map (diverging, compared with the
  West), a classified map and custom limits. `classify = TRUE` gives
  fifths of the West-wide distribution (so a class says how a cell ranks
  across the whole study area); `classify = "absolute"` gives fixed
  20-point bands. With your own breaks (`classify = c(...)`), values
  outside them get open-ended classes instead of being shown as no data.
  `palette = "diverging"` on an absolute map is centred on the West-wide
  median.
* `wri_map_grid()` and `wri_map_domains()` draw small multiples with one
  shared legend; `wri_map_grid()` takes a `legend_title`. A layer with no
  data in the AOI keeps its (empty) panel. `wri_map_bivariate()` draws a
  3×3 bivariate map with its key.
* `wri_plot_profile()`, `wri_plot_scorecard()`, `wri_plot_compare()`,
  `wri_plot_distribution()`, `wri_plot_correlation()` and
  `wri_plot_structure()` (a sunburst of the index).
* Plot building blocks: `wri_palette()`, `theme_wri()`,
  `scale_fill_wri_c()`, `scale_fill_wri_d()`, `scale_fill_wri_diverging()`,
  `scale_fill_wri_domain()` and `scale_colour_wri_domain()`.

### Interactive

* `wri_map_interactive()` draws leaflet maps of one or more layers with a
  layer switcher, legend, AOI outline and basemap choices (needs leaflet).
  The default basemap is `"Esri.WorldGrayCanvas"`, because CARTO basemaps
  now need an API key. Legend labels line up with the colours for any
  `limits`.
* `wri_explorer()` opens a Shiny app with a map, a place profile and layer
  information (needs shiny and leaflet).

## Behaviour changes

* **`get_layer()` now masks polygon AOIs by default (`mask = TRUE`).**
  In 0.1, only the AOI's bounding box was used, so cells outside the polygon
  but inside its extent were returned. Those cells are now `NA`. Use
  `mask = FALSE` for the 0.1 behaviour. Bounding boxes, rasters and points
  are only cropped, as before.
* `get_layer()` accepts layer ids in any case and place names as `aoi`.
* `layer_info()` returns five extra columns from the layer dictionary
  (`label`, `level`, `units`, `size_mb`, `description`). The STAC columns are
  unchanged.
* `query_stac_flexible()` accepts vector filter values (match any) and the
  wrapped items of `wri_overview()$data$items`. Unnamed filters are an
  error.
* `wri_overview()` prints a short pointer to `wri_layers()` and
  `wri_describe()`.

## Bug fixes

* The AOI overlap check now uses the true WRI grid extent in EPSG:5070. The
  STAC item bounding box (lon −146…173.7, lat 19.1…54.8) is an antimeridian
  artefact. In 0.1 it wrongly reported AOIs in northern British Columbia,
  Yukon and most of Alaska as outside the data. Status values and messages
  are unchanged. The no-overlap error now says which region the WRI covers.
* `fresh = FALSE` in `wri_overview()`, `wri_overview_df()` and
  `layer_info()` now works and re-uses the catalog parsed earlier in the
  session. In 0.1 it was an error.
* `print.wri_overview()` no longer prints doubled blank lines, and it
  returns its input invisibly.
* Catalog quirks are fixed in the parsed catalog (the bundled STAC JSON is
  untouched):
  * `WRI_score` is treated as the index, not domain "unknown".
  * Sense-of-place layers are consistently domain `sense_of_place` with
    sub-domain `iconic_places` or `iconic_species`.
  * The three iconic-species indicators with no dimension are assigned
    recovery, recovery and resistance.
* The leaked test layer `infrastructure_resistance_wildland_urban_interface_test`
  is marked experimental and hidden from `wri_layers()`, `wri_search()` and
  `wri_tree()` by default (`include_experimental = TRUE` shows it).
* `layer_info()` errors for unknown ids now suggest close matches.
* `check_extent_overlap()` validates its inputs.

## Dependencies

* rstac is no longer used. The bundled STAC JSON is read with jsonlite,
  which removes the sf, s2 and httr2 dependency chain from Imports.
* New Imports: ggplot2 (>= 3.5.0), jsonlite and the base packages
  grDevices, graphics, stats, tools and utils.
  leaflet, shiny, bslib, sf and htmlwidgets are optional (Suggests).

## Data findings

These were measured on 2026-12-09 from the hosted COGs and documented for
the WRI data team.

* The index has 82 layers, about 31.7 GB in total, on one 90 m grid in
  EPSG:5070 (52,355 × 57,865 cells). It covers 12 US states (AK, AZ, CA, CO,
  ID, MT, NV, NM, OR, UT, WA, WY), British Columbia and Yukon. Alaska is
  about 22% of the index area.
* Domain scores and `WRI_score` are 0–100. Every other layer is 0–1.
* **The internal overviews of 58 of 82 layers are NaN-eroded.** They were
  built with NaN-propagating averaging, so coverage shrinks at each level.
  For example, `communities_domain_score` drops from 74% valid at 90 m to 0%
  at 5.8 km and coarser. Per-level health is bundled in
  `inst/extdata/overview_health.csv`, and firex avoids unusable levels. For
  whole-West reads of those layers it falls back to the best overview with
  a warning about the coverage lost. The data-side fix is
  `data-raw/rebuild_cog_overviews.sh`, which rebuilds the overviews with
  NaN-aware averaging.
* Overview values slightly overshoot the valid range (e.g. `water_status`
  −0.07…1.08), so firex clamps coarse reads.
* Band descriptions inside the files are inconsistent, so firex always names
  layers by catalog id.
* West-wide benchmarks (`wri_benchmarks()`) are estimated at native
  resolution from a seeded sample of 48 blocks of 512 × 512 cells (about
  12.6 million cells), not from the overviews.

# firex 0.1.0

* First release, submitted to CRAN.
* `wri_overview()` and `wri_overview_df()` browse the bundled STAC catalog
  of 82 Wildfire Resilience Index layers hosted as Cloud-Optimized GeoTIFFs
  on KNB.
* `layer_info()` returns the metadata of one layer.
* `get_layer()` streams one layer cropped to an area of interest. The AOI
  can be a numeric bounding box, a vector or raster file path, an sf
  object, or a terra object, with `aoi_crs` for CRS-less inputs.
* `query_stac_flexible()` filters STAC items by property.
* Vignettes cover discovering layers, retrieving by bounding box, using
  spatial objects as AOIs, and comparing layers across domains.
