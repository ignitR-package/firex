# West-wide benchmark statistics for every WRI layer

The distribution of each layer across the whole index area (12 western
US states, British Columbia and Yukon), shipped with firex so places can
be compared with "the West" offline. Statistics are estimated at native
90 m resolution from a fixed, seeded cluster sample of 48 blocks of 512
x 512 cells (about 12.6 million cells), not from the coarse overviews
(which lose coverage for many layers). Built by
\`data-raw/layer_facts.py\`.

## Usage

``` r
wri_benchmarks(ids = NULL, refresh = FALSE)
```

## Arguments

- ids:

  Optional layer ids to return (case-insensitive; see \[wri_layers()\]).
  \`NULL\` (default) returns all layers.

- refresh:

  Logical; re-read the bundled file instead of using the copy cached for
  the session.

## Value

A data.frame with one row per layer and columns \`id\`, \`n\` (cells
sampled), \`mean\`, \`sd\`, \`min\`, \`q10\`, \`q25\`, \`median\`,
\`q75\`, \`q90\`, \`max\`, plus any extra columns in the bundled file
(e.g. the layer's native coverage relative to \`WRI_score\`).

## Details

Values are in each layer's own units: 0-100 for \`WRI_score\` and the
\`\*\_domain_score\` layers, 0-1 for everything else.

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_classify()`](https://ignitr-package.github.io/firex/reference/wri_classify.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
b <- wri_benchmarks()
head(b[, c("id", "median", "q25", "q75")])
#>                              id   median      q25      q75
#> 1                     WRI_score 73.21169 69.94120 75.09444
#> 2      air_quality_domain_score 75.30901 73.16057 77.00081
#> 3        air_quality_resilience  0.52113  0.47884  0.54823
#> 4        air_quality_resistance  0.52113  0.47884  0.54823
#> 5 air_quality_resistance_asthma  0.54167  0.50000  0.58333
#> 6   air_quality_resistance_copd  0.66814  0.62832  0.73451
wri_benchmarks(c("WRI_score", "water_domain_score"))
#>                   id        n     mean       sd      min      q10      q25
#> 1          WRI_score 12582912 72.50929  4.09193 58.05558 67.66447 69.94120
#> 2 water_domain_score 12582912 53.53122 14.58585 15.56770 36.31841 39.17393
#>     median      q75      q90      max native_valid_rel
#> 1 73.21169 75.09444 77.11240 84.45233                1
#> 2 58.93113 66.13886 68.48087 79.66010                1
```
