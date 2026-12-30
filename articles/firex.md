# Get started with firex

firex gives you the **Wildfire Resilience Index (WRI)** in R. You can
find layers, turn place names into areas, fetch only the cells you need,
and turn them into maps and report cards. This article walks through the
six verbs that cover most work:

| Verb | What it does |
|----|----|
| [`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md) | What’s in the index (a searchable table) |
| [`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md) | Place names to polygons |
| [`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md) | Fetch one or many layers as an aligned raster |
| [`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md) | A finished map in one call |
| [`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md) | A report card for a place |
| [`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md) | A point-and-click app |

## The index in one minute

The WRI covers 12 western US states (AK, AZ, CA, CO, ID, MT, NV, NM, OR,
UT, WA, WY), British Columbia and Yukon. It is on one 90 m grid in the
equal-area projection EPSG:5070, and Alaska alone is about 22% of the
area. It is built in layers:

- the **WRI score** is the mean of **8 domain scores**: air quality,
  communities, infrastructure, livelihoods, natural habitats, sense of
  place, species and water;
- each **domain score** is `100 × mean(status, resilience)`, where
  `resilience = 1 − (1 − resistance) × (1 − recovery)` (communities,
  infrastructure and iconic places use `100 × resilience`);
- **status**, **resistance** and **recovery** are each the mean of their
  **indicators**.

Domain scores and the WRI score run **0–100**. Every other layer runs
**0–1**. **Higher always means more resilient.** There are 82 layers in
all. They are hosted as Cloud-Optimized GeoTIFFs (COGs) on the Knowledge
Network for Biocomplexity (KNB) and total about 31.7 GB. firex reads
only the parts you ask for.

``` r

library(firex)
```

## 1. Discover: `wri_layers()`

[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md)
lists the layers. It reads a bundled catalog, so it works offline.
Filter by `domain`, `dimension`, `level` or `search`:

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
#>
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.

wri_layers(level = "domain")        # the domain scores
as.data.frame(wri_layers())         # the plain table, for dplyr and friends
```

Search by keyword, read about a layer, or see how the index fits
together:

``` r

wri_search("asthma")
#> # WRI layers: 2 layers · 462 MB in total
#>   air_quality_resistance_asthma  Air quality — resistance: adult ast...   104 MB
#>   air_quality_resistance         Air quality — resistance                 358 MB

wri_describe("water_resistance")
#> Water — resistance
#> ────────────────────
#>   id         water_resistance
#>   path       WRI score › Water › Resilience › Resistance
#>   level      dimension · indicator 0–1 (higher = more resilient)
#>   file       101 MB Cloud-Optimized GeoTIFF · 90 m · EPSG:5070
#>
#>   What it measures
#>     Water resistance: the mean of drought plan quality and drinking water
#>     system reliability.
#>
#>   How it is calculated
#>     Mean of its 2 indicators (missing values ignored):
#>     water_resistance_drought_plans, water_resistance_water_treatment.
#> ...

wri_tree("water")
#> └── Water  [water_domain_score]
#>     ├── Status  [water_status]
#>     │   ├── Streamflow quantity  [water_status_surface_water_quantity]
#>     │   └── Streamflow timing  [water_status_surface_water_timing]
#>     └── Resilience  [water_resilience]
#>         └── Resistance  [water_resistance]
#>             ├── Drought plans  [water_resistance_drought_plans]
#>             └── Drinking water systems  [water_resistance_water_treatment]
#>
#> 8 layers (4 indicators). Details: wri_describe("<id>").
```

[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md)
summarizes the eight domains.
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
and
[`wri_parent()`](https://ignitr-package.github.io/firex/reference/wri_children.md)
move up and down the hierarchy.

## 2. Places: `wri_place()`

Most firex functions take an area of interest (`aoi`). The easiest way
to give one is a name. States, provinces and counties of the study area
are bundled, so these lookups work offline:

``` r

wri_place("Butte County, CA")
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 1, 3  (geometries, attributes)
#> extent      : -122.0465, -121.0767, 39.29562, 40.1519  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :             name   type                            source
#> values      : Butte County, CA county US Census Bureau cartographic bo~

wri_place(c("Oregon", "butte co ca", "BC"))    # one feature per name
wri_place("Paradise, CA")                      # not bundled: asks OpenStreetMap
wri_point(-121.6, 39.76, buffer_km = 5)        # a 5 km circle around a point
```

Names that are not bundled are looked up online with OpenStreetMap
Nominatim, at most once per second. Use `geocode = FALSE` to stay
offline. You can pass a name straight to `aoi =` anywhere, as well as
`sf` or `terra` objects, vector files, or a numeric bounding box with
`aoi_crs`.

## 3. Retrieve: `wri_get()`

[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
fetches one or more layers as one multi-layer `SpatRaster` in EPSG:5070,
named by layer id. Only the tiles that cover the area are downloaded.
Polygon areas are masked to their boundary (`mask = TRUE`):

``` r

x <- wri_get(c("WRI_score", "water_domain_score", "communities_domain_score"),
             aoi = "Butte County, CA", res = 270)
#> Fetching 3 WRI layers at 270 m.
#>   [1/3] WRI_score (1.4 s)
#>   [2/3] water_domain_score (0.4 s)
#>   [3/3] communities_domain_score (0.2 s)
x
#> class       : SpatRaster
#> size        : 328, 287, 3  (nrow, ncol, nlyr)
#> resolution  : 270, 270  (x, y)
#> coord. ref. : NAD83 / Conus Albers (EPSG:5070)
#> names       : WRI_score, water_domain_score, communitie~main_score
```

`res` sets the cell size:

- `NULL` (the default) gives native 90 m cells;
- a number in metres (at least 90) averages native cells to that size;
- `"auto"` picks the finest resolution that keeps the result to about 4
  million cells. This makes a whole-West read take a few seconds:
  `wri_get("WRI_score", res = "auto")`.

[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
is the single-layer version from firex 0.1. It now accepts the same
`res`, `mask` and place names. `wri_get_domain("water", aoi = ...)`
fetches a whole domain.

## 4. Map: `wri_map()`

[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md)
takes a layer id or a raster and returns a ggplot. The id is fetched at
a resolution that suits the area:

``` r

wri_map("WRI_score")                              # the whole West, ~2.5 s
wri_map("WRI_score", aoi = "Butte County, CA")    # one county at 90 m, ~3 s
```

![Map of the WRI score across the western US, British Columbia and
Yukon; most of the West scores between 65 and 80.](gallery-west.png)

Light colours are low resilience and dark colours are high. The colours
stretch over the values shown, and `limits = "full"` uses the whole
0–100 range. See
[`vignette("mapping", package = "firex")`](https://ignitr-package.github.io/firex/articles/mapping.md)
for small multiples, relative and classified maps, bivariate maps and
interactive maps.

## 5. Report card: `wri_profile()`

[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
summarizes every domain for one place. Each value is shown next to the
West-wide median:

``` r

butte <- wri_profile("Butte County, CA")
butte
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
#> ...
plot(butte)
```

See
[`vignette("place-profiles", package = "firex")`](https://ignitr-package.github.io/firex/articles/place-profiles.md)
for comparisons and how to read the numbers.

## 6. Explore: `wri_explorer()`

``` r

wri_explorer()
wri_explorer(layer = "water_domain_score", place = "Butte County, CA")
```

This opens a Shiny app in your browser. It has an interactive map with
light, satellite and terrain basemaps, a place report card, and layer
descriptions. It needs the shiny and leaflet packages and an internet
connection.

## Where next

- [`vignette("mapping", package = "firex")`](https://ignitr-package.github.io/firex/articles/mapping.md):
  all the map types.
- [`vignette("place-profiles", package = "firex")`](https://ignitr-package.github.io/firex/articles/place-profiles.md):
  report cards and comparisons.
- [`vignette("analysis-recipes", package = "firex")`](https://ignitr-package.github.io/firex/articles/analysis-recipes.md):
  extracting values for many places, statistics, hotspots, the WRI
  formulas and what-if scenarios, downloads and caching, and using the
  data in QGIS or GDAL.

### A note on speed and coarse reads

Coarse reads (`res = "auto"` or a number) are exact (the mean of the
valid native 90 m cells) when they need at most
`getOption("firex.exact_read_cells", 2e7)` native cells: counties, metro
areas and similar. Larger reads, such as states and the whole West, use
the files’ internal overviews for speed; for `WRI_score` and the layers
that share its coverage they lose cells only near coasts and data edges.
For 58 of the 82 layers those overviews are mostly empty (they were
built with NaN-propagating averaging), so firex averages native cells up
to `getOption("firex.max_read_cells", 2.5e8)` (about 30 s for a state)
and, beyond that, falls back to the finest overview that fits and
**warns** how much coverage is lost. Set
`options(firex.exact_read_cells = Inf)` to make every read within the
budget exact.
