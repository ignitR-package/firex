# Values relative to the West (or to the area itself)

Subtracts a benchmark from every cell, layer by layer, so positive
values mean "more resilient than typical" and negative values "less
resilient". This is what diverging maps (\`wri_map(relative = TRUE)\`,
\[scale_fill_wri_diverging()\]) show.

## Usage

``` r
wri_relative(x, benchmark = c("west", "aoi"))
```

## Arguments

- x:

  A \`SpatRaster\` (e.g. from \[wri_get()\]).

- benchmark:

  \`"west"\` (default) or \`"aoi"\`.

## Value

A \`SpatRaster\` with the same layer names; the benchmark used for each
layer is in \`attr(, "benchmark")\`.

## Details

\* \`benchmark = "west"\`: the West-wide median of the layer (from
\[wri_benchmarks()\]); layers must be named by WRI id (as returned by
\[wri_get()\]). \* \`benchmark = "aoi"\`: the median of the layer within
\`x\` itself (where is this area better or worse than its own typical
value?).

Differences are in the layer's own units (points on 0-100 for scores,
0-1 units for indicators and dimensions).

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
r <- terra::rast(nrows = 4, ncols = 4, vals = seq(60, 90, length.out = 16))
names(r) <- "WRI_score"
rel <- wri_relative(r)              # minus the West-wide median
attr(rel, "benchmark")
#> WRI_score 
#>  73.21169 
range(terra::values(wri_relative(r, "aoi")))
#> [1] -15  15
```
