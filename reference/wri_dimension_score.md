# Dimension score (status, resistance or recovery) from indicators

In the WRI, each dimension of a domain is the plain mean of its
indicators, ignoring missing indicators cell by cell. Use this to
recompute a dimension, or to build a custom one from a subset of
indicators.

## Usage

``` r
wri_dimension_score(..., na.rm = TRUE)
```

## Arguments

- ...:

  Indicators on the 0-1 scale: numeric vectors or \`SpatRaster\`s on the
  same grid, or a single multi-layer \`SpatRaster\` (each layer is one
  indicator) or a list of them.

- na.rm:

  Logical. \`TRUE\` (default, as in the WRI pipeline) averages the
  indicators that are available; \`FALSE\` gives \`NA\` when any is
  missing.

## Value

A numeric vector or single-layer \`SpatRaster\` on 0-1.

## See also

Other formulas:
[`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md),
[`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md),
[`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md)

## Examples

``` r
wri_dimension_score(0.2, 0.4, NA)   # 0.3
#> [1] 0.3
wri_dimension_score(c(0.2, 0.5), c(0.4, NA))
#> [1] 0.3 0.5
```
