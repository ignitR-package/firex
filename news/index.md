# Changelog

## firex 0.2.0

firex 0.2.0 turns the package from a four-function COG reader into a
toolkit for **finding, fetching, summarizing and mapping** the Wildfire
Resilience Index. The workflow centres on six verbs:
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md),
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
and
[`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md).
All 0.1 functions keep their arguments and return types.

### New features

#### Discover the index

- [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md)
  returns a clean, labelled table of the 82 layers, filterable by
  `domain`, `dimension`, `level` and `search`. It prints as a compact
  listing grouped by domain with download sizes
  ([`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md)).
- [`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md)
  does ranked keyword search over ids, labels and descriptions by
  default (sources, units and other columns via `fields`).
- [`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md)
  prints a card for a layer: what it measures, where it sits in the
  hierarchy, how it is calculated, its source, units, size and URL.
  Unknown ids get “Did you mean” suggestions.
- [`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)
  prints the index hierarchy.
  [`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
  and
  [`wri_parent()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
  navigate it.
  [`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md)
  is a reference table of the eight domains with their plot colours.
- [`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md)
  checks with HTTP `HEAD` requests that the hosted files are reachable.
- A bundled layer dictionary (`inst/extdata/layer_dictionary.csv`) gives
  every layer a label, a short label, a plain-language description, its
  data sources, units and size.

#### Places

- [`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
  turns names into polygons: states and provinces (`"California"`,
  `"BC"`), counties (`"Butte County, CA"`, `"butte co ca"`) and cities
  (a 10 km circle). Names that are not bundled are optionally geocoded
  with OpenStreetMap Nominatim (`geocode = TRUE`). The geocoder is
  limited to 1 request per second and identifies firex in its
  User-Agent. Ambiguous county names are an error that lists the
  candidates. Geocoded names that start with “Fort” or “Mount”, or end
  in a state or province, are looked up with the text you typed, and
  `"<Name> Co"` is no longer silently read as a county in Colorado.
- [`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md)
  makes buffered circles (or plain points with `buffer_km = 0`) from
  coordinates.
- [`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md),
  [`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)
  and
  [`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md)
  give offline access to the bundled boundaries (US Census 2023 1:20m
  and Natural Earth, both public domain).
- Every function that takes an `aoi` now also accepts place names, `sf`
  bounding boxes
  ([`sf::st_bbox()`](https://r-spatial.github.io/sf/reference/st_bbox.html))
  and objects from the raster and sp packages. terra CRS detection also
  works when the raster package is loaded.

#### Retrieve

- [`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
  fetches several layers as one aligned multi-layer `SpatRaster`,
  resolving the AOI once.
  [`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md)
  fetches a whole domain.
- [`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
  and
  [`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
  gain `res`: native 90 m (`NULL`), any coarser cell size in metres, or
  `"auto"`, which reads a whole-West map of `WRI_score` in seconds
  (layers with eroded overviews take longer; see “Data findings”).
- Coarse reads are exact (the mean of the valid native cells) up to
  `options(firex.exact_read_cells)` native cells (default 2e7: counties
  and metro areas). Larger reads use the COGs’ internal overviews where
  they are usable, and otherwise average native cells up to
  `options(firex.max_read_cells)` (default 2.5e8) before falling back to
  an overview with a coverage warning (see “Data findings”). Coarse
  values are clamped to the layer’s valid range.
- Optional on-disk cache: `cache = TRUE` or
  `options(firex.cache = TRUE)`, with
  [`wri_cache_dir()`](https://ignitr-package.github.io/firex/reference/wri_cache_dir.md),
  [`wri_cache_list()`](https://ignitr-package.github.io/firex/reference/wri_cache_list.md)
  and
  [`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md).
  Nothing is written unless you opt in, and
  [`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md)
  deletes only files that firex wrote.
- [`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md)
  saves whole COGs to a folder you choose.
- [`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)
  returns `/vsicurl/` paths for QGIS, GDAL, rasterio or
  [`terra::rast()`](https://rspatial.github.io/terra/reference/rast.html).
- Remote reads use tuned GDAL settings (multi-range requests, retries,
  no directory listing). These are set only for the duration of the read
  and then restored.

#### Analyze

- [`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
  builds a report card for a place across all domains and dimensions:
  mean, median, IQR, West-wide median, difference and percentile. It
  prints as a text scorecard and plots with
  [`plot()`](https://rspatial.github.io/terra/reference/plot.html).
  [`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
  profiles several places side by side.
- [`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md)
  gives bundled West-wide statistics for every layer.
- [`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md)
  returns tidy values for many polygons or points, either from a raster
  you already have or by fetching each place.
- [`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md),
  [`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
  [`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
  [`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
  [`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md)
  (with [`print()`](https://rdrr.io/r/base/print.html) and
  [`plot()`](https://rspatial.github.io/terra/reference/plot.html)
  methods) and
  [`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md).
  Quantile classes from
  [`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md)
  always include the lowest and highest cells, and
  [`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md)
  warns when tied values flag far more cells than `prob` asks for.

#### Formulas

- [`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md),
  [`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md),
  [`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md)
  and
  [`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md)
  implement the published WRI formulas on numbers and rasters, so you
  can rebuild a score or run what-if scenarios.
  [`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md)
  takes optional `weights`.

#### Visualize

- [`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md)
  draws a publication-ready map in one call: the sequential WRI ramp,
  state and county lines, the AOI outline, a legend and a source
  caption. Options cover a relative map (diverging, compared with the
  West), a classified map and custom limits. `classify = TRUE` gives
  fifths of the West-wide distribution (so a class says how a cell ranks
  across the whole study area); `classify = "absolute"` gives fixed
  20-point bands. With your own breaks (`classify = c(...)`), values
  outside them get open-ended classes instead of being shown as no data.
  `palette = "diverging"` on an absolute map is centred on the West-wide
  median.
- [`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md)
  and
  [`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md)
  draw small multiples with one shared legend;
  [`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md)
  takes a `legend_title`. A layer with no data in the AOI keeps its
  (empty) panel.
  [`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md)
  draws a 3×3 bivariate map with its key.
- [`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
  [`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
  [`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
  [`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
  [`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md)
  and
  [`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)
  (a sunburst of the index).
- Plot building blocks:
  [`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md),
  [`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
  [`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
  [`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
  [`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
  [`scale_fill_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md)
  and
  [`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md).

#### Interactive

- [`wri_map_interactive()`](https://ignitr-package.github.io/firex/reference/wri_map_interactive.md)
  draws leaflet maps of one or more layers with a layer switcher,
  legend, AOI outline and basemap choices (needs leaflet). The default
  basemap is `"Esri.WorldGrayCanvas"`, because CARTO basemaps now need
  an API key. Legend labels line up with the colours for any `limits`.
- [`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md)
  opens a Shiny app with a map, a place profile and layer information
  (needs shiny and leaflet).

### Behaviour changes

- **[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
  now masks polygon AOIs by default (`mask = TRUE`).** In 0.1, only the
  AOI’s bounding box was used, so cells outside the polygon but inside
  its extent were returned. Those cells are now `NA`. Use `mask = FALSE`
  for the 0.1 behaviour. Bounding boxes, rasters and points are only
  cropped, as before.
- [`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
  accepts layer ids in any case and place names as `aoi`.
- [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
  returns five extra columns from the layer dictionary (`label`,
  `level`, `units`, `size_mb`, `description`). The STAC columns are
  unchanged.
- [`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md)
  accepts vector filter values (match any) and the wrapped items of
  `wri_overview()$data$items`. Unnamed filters are an error.
- [`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md)
  prints a short pointer to
  [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md)
  and
  [`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md).

### Bug fixes

- The AOI overlap check now uses the true WRI grid extent in EPSG:5070.
  The STAC item bounding box (lon −146…173.7, lat 19.1…54.8) is an
  antimeridian artefact. In 0.1 it wrongly reported AOIs in northern
  British Columbia, Yukon and most of Alaska as outside the data. Status
  values and messages are unchanged. The no-overlap error now says which
  region the WRI covers.
- `fresh = FALSE` in
  [`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md),
  [`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)
  and
  [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
  now works and re-uses the catalog parsed earlier in the session. In
  0.1 it was an error.
- [`print.wri_overview()`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md)
  no longer prints doubled blank lines, and it returns its input
  invisibly.
- Catalog quirks are fixed in the parsed catalog (the bundled STAC JSON
  is untouched):
  - `WRI_score` is treated as the index, not domain “unknown”.
  - Sense-of-place layers are consistently domain `sense_of_place` with
    sub-domain `iconic_places` or `iconic_species`.
  - The three iconic-species indicators with no dimension are assigned
    recovery, recovery and resistance.
- The leaked test layer
  `infrastructure_resistance_wildland_urban_interface_test` is marked
  experimental and hidden from
  [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
  [`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md)
  and
  [`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)
  by default (`include_experimental = TRUE` shows it).
- [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
  errors for unknown ids now suggest close matches.
- [`check_extent_overlap()`](https://ignitr-package.github.io/firex/reference/check_extent_overlap.md)
  validates its inputs.

### Dependencies

- rstac is no longer used. The bundled STAC JSON is read with jsonlite,
  which removes the sf, s2 and httr2 dependency chain from Imports.
- New Imports: ggplot2 (\>= 3.5.0), jsonlite and the base packages
  grDevices, graphics, stats, tools and utils. leaflet, shiny, bslib, sf
  and htmlwidgets are optional (Suggests).

### Data findings

These were measured on 2026-12-09 from the hosted COGs and documented
for the WRI data team.

- The index has 82 layers, about 31.7 GB in total, on one 90 m grid in
  EPSG:5070 (52,355 × 57,865 cells). It covers 12 US states (AK, AZ, CA,
  CO, ID, MT, NV, NM, OR, UT, WA, WY), British Columbia and Yukon.
  Alaska is about 22% of the index area.
- Domain scores and `WRI_score` are 0–100. Every other layer is 0–1.
- **The internal overviews of 58 of 82 layers are NaN-eroded.** They
  were built with NaN-propagating averaging, so coverage shrinks at each
  level. For example, `communities_domain_score` drops from 74% valid at
  90 m to 0% at 5.8 km and coarser. Per-level health is bundled in
  `inst/extdata/overview_health.csv`, and firex avoids unusable levels.
  For whole-West reads of those layers it falls back to the best
  overview with a warning about the coverage lost. The data-side fix is
  `data-raw/rebuild_cog_overviews.sh`, which rebuilds the overviews with
  NaN-aware averaging.
- Overview values slightly overshoot the valid range
  (e.g. `water_status` −0.07…1.08), so firex clamps coarse reads.
- Band descriptions inside the files are inconsistent, so firex always
  names layers by catalog id.
- West-wide benchmarks
  ([`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md))
  are estimated at native resolution from a seeded sample of 48 blocks
  of 512 × 512 cells (about 12.6 million cells), not from the overviews.

## firex 0.1.0

- First release, submitted to CRAN.
- [`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md)
  and
  [`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)
  browse the bundled STAC catalog of 82 Wildfire Resilience Index layers
  hosted as Cloud-Optimized GeoTIFFs on KNB.
- [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
  returns the metadata of one layer.
- [`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
  streams one layer cropped to an area of interest. The AOI can be a
  numeric bounding box, a vector or raster file path, an sf object, or a
  terra object, with `aoi_crs` for CRS-less inputs.
- [`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md)
  filters STAC items by property.
- Vignettes cover discovering layers, retrieving by bounding box, using
  spatial objects as AOIs, and comparing layers across domains.
