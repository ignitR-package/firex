# Classify scores into ordered classes

Turns continuous scores into a categorical raster (e.g. "Very low" ...
"Very high") for maps and area tallies. Classes are right-closed
intervals (\`(20, 40\]\`), the lowest one also includes its lower bound.

## Usage

``` r
wri_classify(
  x,
  breaks = c(0, 20, 40, 60, 80, 100),
  labels = c("Very low", "Low", "Moderate", "High", "Very high")
)
```

## Arguments

- x:

  A \`SpatRaster\` (one or more layers, e.g. from \[wri_get()\]).

- breaks:

  Class boundaries on 0-100 (default: five equal classes of 20 points),
  or a single integer \>= 2 for quantile classes.

- labels:

  Class labels, one per class (length \`length(breaks) - 1\`). When the
  number of classes is not 5 and \`labels\` is not given, labels like
  \`"0-20"\` are generated.

## Value

A categorical \`SpatRaster\` with the same layer names; cell values are
class numbers 1..k with \`labels\` as levels (see \[terra::levels()\]).
Values outside the breaks become \`NA\`, except that a WRI layer's
slight overshoot of its valid range (coarse overviews) is clamped first
when the breaks span the whole range.

## Details

\`breaks\` are given on the 0-100 score scale. For layers on 0-1 (all
indicators and status / resistance / recovery / resilience) they are
divided by 100 automatically, so the same call works for every WRI
layer; breaks that are all \<= 1 are used as given. A single number
\`n\` instead asks for \`n\` classes with (about) equal numbers of cells
(quantile breaks), computed per layer.

## See also

Other analysis:
[`wri_as_df()`](https://ignitr-package.github.io/firex/reference/wri_as_df.md),
[`wri_benchmarks()`](https://ignitr-package.github.io/firex/reference/wri_benchmarks.md),
[`wri_compare()`](https://ignitr-package.github.io/firex/reference/wri_compare.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md),
[`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md),
[`wri_hotspots()`](https://ignitr-package.github.io/firex/reference/wri_hotspots.md),
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md),
[`wri_relative()`](https://ignitr-package.github.io/firex/reference/wri_relative.md),
[`wri_stats()`](https://ignitr-package.github.io/firex/reference/wri_stats.md)

## Examples

``` r
r <- terra::rast(nrows = 5, ncols = 5, vals = seq(0, 100, length.out = 25))
names(r) <- "WRI_score"
k <- wri_classify(r)
terra::levels(k)[[1]]
#>   value     class
#> 1     1  Very low
#> 2     2       Low
#> 3     3  Moderate
#> 4     4      High
#> 5     5 Very high
table(terra::values(k))
#> 
#> 1 2 3 4 5 
#> 5 5 5 5 5 

# The same default breaks work on a 0-1 layer
r01 <- r / 100
names(r01) <- "water_status"
terra::freq(wri_classify(r01))
#>   layer     value count
#> 1     1  Very low     5
#> 2     1       Low     5
#> 3     1  Moderate     5
#> 4     1      High     5
#> 5     1 Very high     5

# Quartile classes
terra::levels(wri_classify(r, breaks = 4))[[1]]
#>   value  class
#> 1     1   0-25
#> 2     2  25-50
#> 3     3  50-75
#> 4     4 75-100
```
