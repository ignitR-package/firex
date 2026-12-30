# Analysis recipes

Short, copy-ready recipes for common analyses. All of them return plain
R objects: `SpatRaster`s from terra, data frames, and ggplot objects.
They fit into any workflow.

``` r

library(firex)
library(terra)
```

The running example is three domain-score layers for one county:

``` r

x <- wri_get(c("WRI_score", "water_domain_score", "communities_domain_score"),
             aoi = "Butte County, CA", res = 270)
```

## Values for many places: `wri_extract()`

[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md)
returns a tidy table with one row per place and layer. It works two
ways.

**From a raster you already have.** This is fast for many places: fetch
the region once, then summarize every polygon in it.

``` r

or_wri <- wri_get("WRI_score", aoi = "Oregon", res = "auto")    # 360 m, ~3 s
or_counties <- wri_boundaries("county", states = "OR")
by_county <- wri_extract(or_wri, or_counties)
head(by_county[order(by_county$value), ], 5)    # lowest-scoring counties
#>      place     layer    value n_cells
#> 35 Wheeler WRI_score 72.34078   34622
#> 12   Grant WRI_score 72.41560   90305
#> 11 Gilliam WRI_score 72.91047   23568
#> 28 Sherman WRI_score 73.17583   17173
#> 8    Curry WRI_score 73.47201   31816
```

**Fetching each place.** Give `x = NULL` and layer `ids`. This suits a
few places far apart:

``` r

wri_extract(NULL, c("Butte County, CA", "Boulder County, CO", "Missoula County, MT"),
            ids = c("WRI_score", "water_domain_score"), res = "auto")
#>                 place              layer    value n_cells
#> 1    Butte County, CA          WRI_score 75.28302  535657
#> 2    Butte County, CA water_domain_score 70.16544  535657
#> 3  Boulder County, CO          WRI_score 75.98683  231911
#> 4  Boulder County, CO water_domain_score 65.54129  231911
#> 5 Missoula County, MT          WRI_score 72.36470  834158
#> 6 Missoula County, MT water_domain_score 52.39476  834158
```

**Points.** Use `wri_point(..., buffer_km = 0)` or a data frame with
`lon`/`lat` columns. The value is the cell under each point:

``` r

sites <- wri_point(c(-121.60, -105.27, -113.99), c(39.76, 40.01, 46.87),
                   buffer_km = 0, name = c("Paradise", "Boulder", "Missoula"))
wri_extract(NULL, sites, ids = "WRI_score")
#>      place     layer    value n_cells
#> 1 Paradise WRI_score 79.65261       1
#> 2  Boulder WRI_score 76.22826       1
#> 3 Missoula WRI_score 71.50290       1
```

For polygons, `fun` can be `"mean"` (the default), `"median"`, `"min"`,
`"max"`, `"sd"`, `"sum"`, or any function of the valid cell values, such
as `fun = function(v) mean(v < 70)` for the share of cells below 70. A
cell belongs to a polygon when its centre is inside it. Pass
`touches = TRUE` for very small polygons. `places` may also be an `sf`
object or a vector file path.

## Summary statistics: `wri_stats()`

``` r

wri_stats(x)
#>                      layer n_cells n_valid pct_valid     mean       sd      min
#> 1                WRI_score   94136   60273  64.02758 75.27587 3.052721 65.09293
#> 2       water_domain_score   94136   60273  64.02758 70.15433 1.847836 65.07877
#> 3 communities_domain_score   94136   34098  36.22206 81.51543 4.095811 58.56063
#>        q10      q25      q50      q75      q90      max sampled
#> 1 70.94388 73.29646 75.46947 77.95855 78.66021 83.30210   FALSE
#> 2 68.40328 68.40328 68.69832 72.07623 72.07623 72.18573   FALSE
#> 3 77.66612 79.17189 80.62999 83.02995 84.99634 96.67177   FALSE
```

`n_cells` counts the cells in the raster’s bounding box. `n_valid`
counts the cells with data, inside the county and where the layer
exists. Here, communities covers only part of the county. Use `probs` to
choose the quantiles.
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)
also accepts numeric vectors and data frames.

## Hotspots: `wri_hotspots()`

Flag the lowest (least resilient) or highest share of an area:

``` r

h <- wri_hotspots(x[["WRI_score"]], prob = 0.1)                 # raster: 1 / NA
attr(h, "threshold")

wri_hotspots(x[["WRI_score"]], prob = 0.1, as_polygons = TRUE)  # dissolved polygons
#>  class       : SpatVector
#>  geometry    : polygons
#>  names       :     layer direction  prob threshold area_km2
#>  values      : WRI_score       low   0.1   70.9439   439.44

wri_hotspots(x[["WRI_score"]], prob = 0.1, direction = "high")
```

Thresholds are relative to the area you fetched. For West-wide hotspots,
fetch the whole West (`res = "auto"`). The polygons can be written out
with
[`terra::writeVector()`](https://rspatial.github.io/terra/reference/writeVector.html),
mapped with `wri_map(aoi = ...)`, or used as `places` in
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md).

## Classes and area tallies: `wri_classify()`

``` r

k <- wri_classify(x[["WRI_score"]])        # 20-point bands, "Very low" .. "Very high"
freq(k)
#>   layer     value count
#> 1     1      High 59486
#> 2     1 Very high   787
```

Most of the West scores 65–80 on the WRI score, so fixed bands put
nearly everything in one class. Quantile classes
(`breaks = <number of classes>`) spread an area evenly:

``` r

k5 <- wri_classify(x[["WRI_score"]], breaks = 5)
levels(k5)[[1]]$class
#> [1] "Very low"  "Low"       "Moderate"  "High"      "Very high"

# Area per class (EPSG:5070 is equal-area; 270 m cells are 0.0729 km2)
f <- freq(k5)
f$area_km2 <- f$count * prod(res(k5)) / 1e6
```

The same default `breaks` work on 0–1 layers, because they are divided
by 100 automatically. Custom breaks such as `c(0, 65, 70, 75, 80, 100)`
are given on the 0–100 scale.

## Compared with the West: `wri_relative()`

``` r

rel <- wri_relative(x[["WRI_score"]])      # minus the West-wide median (73.2)
attr(rel, "benchmark")
#> WRI_score
#>  73.21169
global(rel > 0, "mean", na.rm = TRUE)      # share of the county above the West

rel_local <- wri_relative(x, benchmark = "aoi")   # vs the county's own median
```

[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md)
gives the full West-wide distribution of every layer (mean, sd,
quantiles), estimated at native resolution.

## Distributions and correlation

``` r

wri_plot_distribution(x)                      # histograms, with West-wide medians
wri_plot_distribution(or_wri,                 # one panel per place
                      by = c("Wheeler County, OR", "Curry County, OR"))

cm <- wri_correlation(x)                      # Spearman, on a sample of cells
cm
#> <wri_correlation> Spearman correlation of 3 layers (34,098 cells with data in every layer)
#>                               [1]   [2]  [3]
#> [1] WRI_score                1.00
#> [2] water_domain_score       0.20  1.00
#> [3] communities_domain_score 0.63 -0.39 1.00
plot(cm)
```

## Formulas and what-if scenarios

The WRI formulas are exported. They work on numbers and, cell by cell,
on rasters:

| Function | Formula |
|----|----|
| `wri_dimension_score(...)` | status / resistance / recovery = mean of indicators (missing ignored) |
| `wri_resilience(resistance, recovery)` | `1 − (1 − resistance) × (1 − recovery)` |
| `wri_domain_score(status, resilience)` | `100 × mean(status, resilience)` (missing ignored); communities, infrastructure and iconic places use `100 × resilience` |
| `wri_composite(...)` | WRI score = mean of 8 domain scores; sense of place = mean(iconic places, iconic species) first |

``` r

wri_resilience(resistance = 0.4, recovery = 0.5)
#> [1] 0.7
wri_domain_score(status = 0.8, resilience = 0.6)
#> [1] 70

scores <- list(air_quality = 75, communities = 60, infrastructure = 70,
               livelihoods = 65, natural_habitats = 80, iconic_places = 84,
               iconic_species = 78, species = 77, water = 69)
wri_composite(scores)
#> [1] 72.125
wri_composite(scores, weights = c(water = 2))     # a what-if weighting
#> [1] 71.77778
```

**Rebuild a published layer.** Water resistance is the mean of its two
indicators. The difference from the published layer is at float
precision:

``` r

w <- wri_get(c("water_resistance", "water_resistance_drought_plans",
               "water_resistance_water_treatment", "water_status",
               "water_resilience", "water_domain_score"),
             aoi = "Butte County, CA", res = 270)
rebuilt <- wri_dimension_score(w[["water_resistance_drought_plans"]],
                               w[["water_resistance_water_treatment"]])
global(abs(rebuilt - w[["water_resistance"]]), "max", na.rm = TRUE)
#>                          max
#> dimension_score 4.470348e-08
```

**What if water resistance rose by 0.2?** Water has no published
recovery layers, so its resilience equals its resistance (recovery = 0):

``` r

better_res <- wri_resilience(clamp(w[["water_resistance"]] + 0.2, upper = 1), 0)
better <- wri_domain_score(w[["water_status"]], better_res)
global(c(w[["water_domain_score"]], better), "mean", na.rm = TRUE)
#>                          mean
#> water_domain_score   70.15433
#> water_domain_score.1 80.15433
```

**A custom index.** Pass the domain-score layers straight from
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md).
Layers are matched by name, and a `WRI_score` layer is ignored:

``` r

d <- wri_get(c("WRI_score", wri_layers(level = "domain")$id),
             aoi = "Butte County, CA", res = 270)
wri_comp <- wri_composite(d)                          # reproduces WRI_score
what_if  <- wri_composite(d, weights = c(water = 2))
global(what_if - wri_comp, c("mean", "min", "max"), na.rm = TRUE)
#>                 mean       min      max
#> WRI_score -0.8012135 -2.327632 1.253402
```

At 270 m, `wri_composite(d)` matches the published `WRI_score` closely,
with a county mean of 75.17 against 75.28. It is not exact, because each
layer was averaged to 270 m separately before being combined. At native
90 m the formulas reproduce the published layers. Leaving out a domain
gives a warning, because the result is then not the published index.

## Downloads, caching and availability

``` r

# Is KNB reachable, and how big are the files?
wri_check_availability(c("WRI_score", "water_status"))
#> Checked 2 layers: 2 available.
#>             id ... available status_code size_mb_remote       last_modified
#> 1    WRI_score ...      TRUE         200         3488.3 2026-01-29 15:03:11
#> 2 water_status ...      TRUE         200          131.8 2026-01-30 15:06:09

# Whole files, for offline work (dest_dir is required)
paths <- wri_download(c("water_status", "water_resistance"),
                      dest_dir = "wri_cogs")
r <- rast(paths)
```

The 82 files total about 31.7 GB, and single layers range from about 65
MB to 3.9 GB. Most analyses never need whole files.

**Caching** is opt-in. With `cache = TRUE`, or
`options(firex.cache = TRUE)` for the session, results are saved as
GeoTIFFs and identical requests are re-used, even in later sessions:

``` r

x <- wri_get("WRI_score", aoi = "Butte County, CA", res = 270, cache = TRUE)
wri_cache_list()[, c("id", "res_m", "masked", "aoi", "size_mb")]
#>          id res_m masked         aoi size_mb
#> 1 WRI_score   270   TRUE custom area    0.17
wri_cache_dir()                    # tools::R_user_dir("firex", "cache")
wri_cache_clear(ids = "WRI_score") # or wri_cache_clear() for everything
```

Set `options(firex.cache_dir = "<folder>")` to keep the cache elsewhere.
A repeat of the request above took 0.07 s instead of about 1.5 s.

## Use the data in QGIS, GDAL or Python: `wri_vsi_path()`

Every layer is a Cloud-Optimized GeoTIFF that GDAL-based software can
stream without downloading:

``` r

wri_vsi_path("WRI_score")
#> [1] "/vsicurl/https://knb.ecoinformatics.org/data/wri-data-processing/cogs/WRI_score.tif"
```

- **QGIS:** Layer › Add Layer › Add Raster Layer. Choose Source type
  “Protocol: HTTP(S), cloud, etc.”, type HTTP/HTTPS/FTP, and paste the
  `https://` URL (the path without `/vsicurl/`).
- **GDAL:** `gdalinfo /vsicurl/https://.../WRI_score.tif`, or cut a
  window with
  `gdal_translate -projwin_srs EPSG:4326 -projwin -122.1 40.2 -121.0 39.3 /vsicurl/https://.../WRI_score.tif butte.tif`.
- **Overviews:** open a coarse level with the open option
  `OVERVIEW_LEVEL=k`. Levels are 0-based: level 0 is 180 m, level 4 is
  2.9 km and level 6 is 11.5 km. In GDAL use `-oo OVERVIEW_LEVEL=4`. In
  R use
  `terra::rast(wri_vsi_path("WRI_score"), opts = "OVERVIEW_LEVEL=4")`.
  The overviews of 58 of the 82 layers are NaN-eroded: coverage shrinks
  at each level. firex reads native cells when it can and otherwise
  picks usable levels (warning when it cannot), but other tools do not.
  Check `inst/extdata/overview_health.csv` before relying on them.
- **Python:** `rasterio.open(path)` with the same `/vsicurl/` path.

## Tables for modelling: `wri_as_df()`

``` r

df <- wri_as_df(x)      # x, y (EPSG:5070 cell centres) + one column per layer
head(df)
fit <- lm(WRI_score ~ water_domain_score + communities_domain_score, data = df)
```

Rasters larger than `max_cells` (500,000 by default) are thinned to a
regular grid first. `attr(df, "sampled")` says whether that happened.
Neighbouring cells are spatially autocorrelated, so treat model standard
errors with care.
