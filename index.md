# firex

Find, fetch, summarize and map the Wildfire Resilience Index from R,
without downloading the full dataset.

![Map of the Wildfire Resilience Index score across the western United
States, British Columbia and
Yukon](https://raw.githubusercontent.com/ignitR-package/firex/main/man/figures/gallery-west.png)

The **Wildfire Resilience Index (WRI)**, built at NCEAS, scores how well
people and nature in the West can resist and recover from wildfire. It
covers 12 western US states (AK, AZ, CA, CO, ID, MT, NV, NM, OR, UT, WA,
WY), British Columbia and Yukon on a 90 m grid (EPSG:5070). The index
combines **8 domains**: air quality, communities, infrastructure,
livelihoods, natural habitats, sense of place, species and water. Each
domain score is built from status, resistance and recovery dimensions,
and each dimension averages its own indicators. There are 82 layers,
about 31.7 GB of Cloud-Optimized GeoTIFFs hosted on KNB. **firex** lets
you browse those layers and turn place names into areas of interest. It
streams only the cells you need, at any resolution, builds report cards
for places against West-wide benchmarks, and draws static and
interactive maps.

Domain scores and the WRI score run 0–100. Every other layer runs 0–1.
Higher always means more resilient.

## Installation

firex 0.1.0 has been submitted to CRAN. Once it is accepted, that
release will install with `install.packages("firex")`. Version 0.2.0,
described here, is on GitHub:

``` r

install.packages("remotes")
remotes::install_github("ignitR-package/firex")

# Optional, for interactive maps and the explorer app
install.packages(c("leaflet", "shiny", "bslib"))
```

## Six verbs

``` r

library(firex)
```

**[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md):
what’s in the index.** A filterable, searchable table of all layers. It
prints grouped by domain.

``` r

wri_layers(domain = "water")
#> # WRI layers: 8 layers · 899 MB in total
#>
#> Water (8 · 899 MB)
#>   water_domain_score                   Domain score                       155 MB
#>   water_status                         Status                             132 MB
#>   water_resistance                     Resistance                         101 MB
#>   water_resilience                     Resilience                         101 MB
#>   water_status_surface_water_quantity  Streamflow quantity                111 MB
#>   water_status_surface_water_timing    Streamflow timing                  130 MB
#>   water_resistance_drought_plans       Drought plans                       70 MB
#>   water_resistance_water_treatment     Drinking water systems             100 MB

wri_search("asthma")              # keyword search
wri_describe("water_resistance")  # what it measures, formula, source
wri_tree("water")                 # the hierarchy as a tree
```

**[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md):
names to polygons.** States, provinces, counties and cities are bundled,
so lookups work offline. Anything else is geocoded with OpenStreetMap.

``` r

wri_place("Butte County, CA")
wri_place(c("Oregon", "butte co ca", "BC"))
wri_point(-121.6, 39.76, buffer_km = 5, name = "Paradise")
```

**[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md):
fetch layers as one aligned raster.** `aoi` takes place names, polygons,
files or bounding boxes. Polygon AOIs are masked to their boundary.

``` r

x <- wri_get(c("WRI_score", "water_domain_score"),
             aoi = "Butte County, CA")   # native 90 m
west <- wri_get("WRI_score", res = "auto")  # the whole West, coarse, in seconds
```

**[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md):
a finished map in one call.**

``` r

wri_map("WRI_score")                                   # the map above
wri_map("WRI_score", aoi = "Butte County, CA")
wri_map("water_domain_score", aoi = "Colorado", relative = TRUE)
```

**[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md):
a report card for a place.** Each domain is shown against the West-wide
median.

``` r

wri_profile("Butte County, CA")
#> WRI profile · Butte County, CA
#> 535,657 cells · at 90 m · scores 0-100 (0-1 dimensions x 100)
#>
#> Domain score       Mean                        West  vs West
#>   WRI score        75.3 ███████████████░░░░░   73.2  ▲ +2.1
#>   Air quality      77.0 ███████████████░░░░░   75.3  ▲ +1.6
#>   Communities      81.7 ████████████████░░░░   74.9  ▲ +6.8
#>   Infrastructure   69.6 ██████████████░░░░░░   57.3  ▲ +12.3
#>   Livelihoods      75.0 ███████████████░░░░░   79.2  ▼ -4.2
#>   Natural habitats 71.4 ██████████████░░░░░░   72.6  ▼ -1.2
#>   Sense of place   72.2 ██████████████░░░░░░      —    (mean of sub-domains)
#>     Iconic places  53.5 ███████████░░░░░░░░░   84.3  ▼ -30.9
#>     Iconic species 72.2 ██████████████░░░░░░   79.1  ▼ -6.9
#>   Species          84.3 █████████████████░░░   85.5  ▼ -1.2
#>   Water            70.2 ██████████████░░░░░░   58.9  ▲ +11.2
#>
#> Status             Mean                        West  vs West
#> ... (status, resistance and resilience sections follow)
#>
#> West = West-wide median; ▲/▼ = at least 0.5 points above/below it.
```

[`plot()`](https://rdrr.io/r/graphics/plot.default.html) on a profile
draws it as a chart.
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md)
puts several places side by side.

**[`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md):
point and click.** A Shiny app with a map, a place profile and layer
descriptions. It needs shiny and leaflet.

``` r

wri_explorer()
wri_map_interactive("WRI_score", aoi = "Butte County, CA")  # just the leaflet map
```

## Gallery

Every figure below was made from live WRI data by
[`inst/figures/gallery.R`](https://ignitr-package.github.io/firex/inst/figures/gallery.R).

[TABLE]

## Function overview

| Group | Functions |
|----|----|
| **Discover** | [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md) · [`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md) · [`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md) · [`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md) · [`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md) · [`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md) / [`wri_parent()`](https://ignitr-package.github.io/firex/reference/wri_children.md) · [`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md) |
| **Places** | [`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md) · [`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md) · [`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md) · [`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md) · [`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md) |
| **Retrieve** | [`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md) · [`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md) · [`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md) · [`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md) · [`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md) · [`wri_cache_dir()`](https://ignitr-package.github.io/firex/reference/wri_cache_dir.md) / [`wri_cache_list()`](https://ignitr-package.github.io/firex/reference/wri_cache_list.md) / [`wri_cache_clear()`](https://ignitr-package.github.io/firex/reference/wri_cache_clear.md) |
| **Analyze** | [`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md) · [`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md) · [`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md) · [`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md) · [`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md) · [`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md) · [`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md) · [`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md) · [`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md) · [`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md) |
| **Visualize** | [`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md) · [`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md) · [`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md) · [`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md) · [`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md) · [`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md) · [`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md) · [`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md) · [`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md) · [`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md) · [`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md) · [`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md) · [`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md) / `_d()` / `_diverging()` / `_domain()` · [`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md) |
| **Interactive** | [`wri_map_interactive()`](https://ignitr-package.github.io/firex/reference/wri_map_interactive.md) · [`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md) |
| **Formulas** | [`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md) · [`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md) · [`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md) · [`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md) |
| **Legacy (0.1)** | [`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md) · [`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md) · [`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md) · [`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md) (still supported, unchanged arguments) |

Articles: [Get
started](https://ignitr-package.github.io/firex/articles/firex.html) ·
[Mapping the
WRI](https://ignitr-package.github.io/firex/articles/mapping.html) ·
[Place report
cards](https://ignitr-package.github.io/firex/articles/place-profiles.html)
· [Analysis
recipes](https://ignitr-package.github.io/firex/articles/analysis-recipes.html)

## Performance and the overview caveat

Typical timings on a 4-core Intel Mac over a home connection, with
nothing cached:

| Task | Time |
|----|----|
| Whole-West WRI map, `wri_map("WRI_score")` | ~2.5 s |
| County map at 90 m, `wri_map("WRI_score", aoi = "Butte County, CA")` | ~3 s |
| 9-panel domain grid, `wri_map_domains("Sonoma County, CA")` | ~13 s |
| Full place profile (35 layers), `wri_profile("Butte County, CA")` | ~18 s |

Speed comes from reading only the tiles that cover your area. Coarse
requests (`res = "auto"` or `res = <metres>`) are exact, the mean of the
valid native 90 m cells, when they need at most
`getOption("firex.exact_read_cells", 2e7)` native cells (counties, metro
areas). Larger reads, such as states and the whole West, use the COGs’
internal overviews for speed. **Those overviews were built with
NaN-propagating averaging**, so any missing cell in a 2×2 window blanks
the coarser cell:

- For `WRI_score` and the layers that share its coverage (24 of 82), the
  loss is limited to coasts, lakes and the study-area edge, and state or
  whole-West maps take seconds.
- For the other 58 layers coarse overviews are mostly empty. firex knows
  this from a bundled table (`inst/extdata/overview_health.csv`) and
  averages native cells instead, up to
  `getOption("firex.max_read_cells", 2.5e8)` (about 30 s for a state).
  Beyond that it falls back to the finest overview that fits, and
  **warns** how much coverage is lost.

`options(firex.exact_read_cells = Inf)` makes every read within the
budget exact. The real fix belongs on the data side: rebuild the
overviews with NaN-aware averaging (`data-raw/rebuild_cog_overviews.sh`
in the GitHub repository).

Other knobs: `options(firex.max_cells = 4e6)` caps the cells
`res = "auto"` returns. `cache = TRUE` (or
`options(firex.cache = TRUE)`) re-uses results across sessions.
[`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md)
saves whole files for offline work.

## Data and credits

- The Wildfire Resilience Index is produced by the [National Center for
  Ecological Analysis and Synthesis
  (NCEAS)](https://www.nceas.ucsb.edu/) and funded by the Gordon and
  Betty Moore Foundation. For methods and the official dashboard, see
  [wildfireindex.org](https://www.wildfireindex.org/).
- The COGs are hosted on the [Knowledge Network for Biocomplexity
  (KNB)](https://knb.ecoinformatics.org/data/wri-data-processing/cogs/).
  The data will get a persistent DOI when the dataset is formally
  published.
- Bundled boundaries: US Census Bureau cartographic boundary files
  (2023, 1:20m) and Natural Earth (10m admin-1 and populated places),
  both in the public domain. See
  [`inst/extdata/README-boundaries.md`](https://ignitr-package.github.io/firex/inst/extdata/README-boundaries.md).
- Optional geocoding in
  [`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
  uses [OpenStreetMap Nominatim](https://nominatim.openstreetmap.org/).
  Geocoded shapes are © OpenStreetMap contributors (ODbL). firex sends
  at most 1 request per second with a User-Agent that identifies firex.
  Use `geocode = FALSE` to stay offline.
- Basemaps in interactive maps default to Esri World Gray Canvas
  (attribution is shown on the map).

## Citation

``` r

citation("firex")
```

Please also cite the Wildfire Resilience Index itself (see
[wildfireindex.org](https://www.wildfireindex.org/)).

## Authors

Ixel Medrano, Emily Miller, Hylaea Miller, Kaiju Morquecho  
Bren School of Environmental Science and Management, UC Santa Barbara

**Maintainer:** Carlo Broderick  
**Client:** Dr. Caitlin Fong (NCEAS)  
**Faculty Advisor:** Dr. Max Czapanskiy  
**Capstone Instructor:** Dr. Carmen Galaz-García

## License

MIT © firex authors. See
[LICENSE.md](https://github.com/ignitR-package/firex/blob/main/LICENSE.md).
