# Summary statistics for each layer

One row of descriptive statistics per raster layer: how many cells have
data, and the mean, spread and quantiles of the values.

## Usage

``` r
wri_stats(x, probs = c(0.1, 0.25, 0.5, 0.75, 0.9), max_cells = 1e+07)
```

## Arguments

- x:

  A \`SpatRaster\` (e.g. from \[wri_get()\]), a numeric vector, or a
  data.frame of numeric columns (one "layer" per column).

- probs:

  Quantile probabilities (0-1); each becomes a column named
  \`q\<percent\>\` (\`0.1\` -\> \`q10\`).

- max_cells:

  Maximum number of cells read to compute quantiles.

## Value

A data.frame with one row per layer: \`layer\`, \`n_cells\`, \`n_valid\`
(non-missing cells), \`pct_valid\` (0-100), \`mean\`, \`sd\`, \`min\`,
one \`q..\` column per \`probs\`, \`max\` and \`sampled\`.

## Details

Counts, mean, sd, min and max are exact. Quantiles are exact up to
\`max_cells\` cells and estimated from a regular sample of \`max_cells\`
cells beyond that (column \`sampled\` says which).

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
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md)

## Examples

``` r
r <- terra::rast(nrows = 10, ncols = 10, vals = c(runif(90), rep(NA, 10)))
names(r) <- "water_status"
wri_stats(r)
#>          layer n_cells n_valid pct_valid      mean        sd         min
#> 1 water_status     100      90        90 0.4714284 0.2898865 0.001055974
#>          q10       q25       q50       q75      q90       max sampled
#> 1 0.08773367 0.2447996 0.4667744 0.7300091 0.841082 0.9939328   FALSE

wri_stats(c(10, 20, 30, NA), probs = 0.5)
#>   layer n_cells n_valid pct_valid mean sd min q50 max sampled
#> 1     x       4       3        75   20 10  10  20  30   FALSE
# \donttest{
if (interactive()) {
  wri_stats(wri_get(c("WRI_score", "water_domain_score"),
                    aoi = "Butte County, CA", res = "auto"))
}
# }
```
