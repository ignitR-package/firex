# Hotspots: the lowest (or highest) scoring share of an area

Flags the cells in the lowest (\`direction = "low"\`, the least
resilient) or highest \`prob\` share of each layer's values, e.g. the 10
resilient land in a county. The threshold is the \`prob\` quantile of
the layer's values within \`x\`, so hotspots are relative to the area
you fetched (fetch the whole West for West-wide hotspots). All cells
tied at the threshold are flagged, so the flagged share can be well
above \`prob\` for layers with many equal values (communities,
livelihoods and infrastructure domain scores are constant over whole
census areas: the "lowest 10 flagged share clearly exceeds \`prob\`.

## Usage

``` r
wri_hotspots(x, prob = 0.1, direction = c("low", "high"), as_polygons = FALSE)
```

## Arguments

- x:

  A \`SpatRaster\` (one or more layers).

- prob:

  Share of cells to flag, between 0 and 1 (default 0.1).

- direction:

  \`"low"\` (default: lowest values = least resilient) or \`"high"\`.

- as_polygons:

  Logical; \`TRUE\` returns dissolved polygons instead of a raster.

## Value

With \`as_polygons = FALSE\`, a \`SpatRaster\` with the same layer names
holding 1 for hotspot cells and \`NA\` elsewhere; the thresholds are in
\`attr(, "threshold")\`. With \`as_polygons = TRUE\`, a \`SpatVector\`
with one (multi-)polygon per layer and columns \`layer\`, \`direction\`,
\`prob\`, \`threshold\`, \`area_km2\`.

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
r <- terra::rast(nrows = 10, ncols = 10, vals = 1:100,
                 xmin = 0, xmax = 900, ymin = 0, ymax = 900,
                 crs = "EPSG:5070")
names(r) <- "WRI_score"
h <- wri_hotspots(r, prob = 0.2)
terra::global(h, "notNA")     # 20 cells
#>           notNA
#> WRI_score    20
attr(h, "threshold")
#> WRI_score 
#>      20.8 
wri_hotspots(r, prob = 0.2, direction = "high", as_polygons = TRUE)
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 1, 5  (geometries, attributes)
#> extent      : 0, 900, 0, 180  (xmin, xmax, ymin, ymax)
#> coord. ref. : NAD83 / Conus Albers (EPSG:5070)
#> names       :     layer direction  prob threshold area_km2
#> type        :     <chr>     <chr> <num>     <num>    <num>
#> values      : WRI_score      high   0.2      80.2    0.162
```
