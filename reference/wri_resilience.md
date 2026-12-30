# Resilience from resistance and recovery

Applies the WRI resilience formula \$\$resilience = 1 - (1 - resistance)
\times (1 - recovery)\$\$ A place is resilient when it either resists
fire well \*or\* recovers well: resilience is high unless both are low.

## Usage

``` r
wri_resilience(resistance, recovery)
```

## Arguments

- resistance, recovery:

  Resistance and recovery on the 0-1 scale: numeric vectors (recycled if
  one has length 1) or \`SpatRaster\`s on the same grid (e.g. from
  \[wri_get()\]).

## Value

Same type as the inputs: a numeric vector, or a \`SpatRaster\` (layers
named \`\<domain\>\_resilience\` when the inputs follow the WRI naming,
else \`"resilience"\`). Values are on 0-1.

## Details

Works cell-wise on \`SpatRaster\`s (layer by layer for multi-layer
inputs) and element-wise on numeric vectors; a single number can be
combined with a raster. Missing values propagate (a cell without
resistance or recovery has no resilience), exactly as in the WRI
pipeline.

## See also

Other formulas:
[`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md),
[`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md),
[`wri_domain_score()`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md)

## Examples

``` r
wri_resilience(resistance = 0.4, recovery = 0.5)  # 0.7
#> [1] 0.7
wri_resilience(c(0.2, 0.9, NA), 0.5)
#> [1] 0.60 0.95   NA

# On rasters (synthetic example)
r1 <- terra::rast(nrows = 2, ncols = 2, vals = c(0.1, 0.4, 0.8, NA))
r2 <- terra::rast(nrows = 2, ncols = 2, vals = 0.5)
terra::values(wri_resilience(r1, r2))
#>      resilience
#> [1,]       0.55
#> [2,]       0.70
#> [3,]       0.90
#> [4,]         NA
```
