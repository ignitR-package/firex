# Domain score from status and resilience

Applies the WRI domain-score formula \$\$domain\\score = 100 \times
mean(status, resilience)\$\$ where the mean ignores a missing input (as
\`terra::mean(..., na.rm = TRUE)\` does in the WRI pipeline): if only
one of the two is available the score is that value times 100.

## Usage

``` r
wri_domain_score(status, resilience)
```

## Arguments

- status, resilience:

  Status and resilience on the 0-1 scale: numeric vectors or
  \`SpatRaster\`s on the same grid. Pass \`NA\` for a missing component
  (and for communities, infrastructure and iconic places, see Details).

## Value

A numeric vector or \`SpatRaster\` of domain scores on 0-100 (raster
layers named \`\<domain\>\_domain_score\` when the inputs follow the WRI
naming).

## Details

This holds for air quality, livelihoods, natural habitats, species,
water and iconic species. Three published domain scores are instead 100
x resilience, because their status is only a presence mask and is not
averaged in: communities (no status layer), infrastructure
(\`infrastructure_status\` is 1 wherever it is defined) and iconic
places (\`sense_of_place_iconic_places_status_presence\`). To rebuild
those, pass \`status = NA\`, e.g. \`wri_domain_score(NA,
r\$infrastructure_resilience)\`. Passing the mask as \`status\` gives
100 x mean(1, resilience), about 20 points above the published
infrastructure score West-wide, so \`wri_domain_score()\` warns when
\`status\` is one of these mask layers.

## See also

Other formulas:
[`wri_composite()`](https://ignitr-package.github.io/firex/reference/wri_composite.md),
[`wri_dimension_score()`](https://ignitr-package.github.io/firex/reference/wri_dimension_score.md),
[`wri_resilience()`](https://ignitr-package.github.io/firex/reference/wri_resilience.md)

## Examples

``` r
wri_domain_score(status = 0.8, resilience = 0.6)   # 70
#> [1] 70
wri_domain_score(status = NA, resilience = 0.6)    # 60 (status missing)
#> [1] 60

# Infrastructure, communities, iconic places: 100 x resilience
wri_domain_score(status = NA, resilience = 0.59)   # 59
#> [1] 59

# Rebuild a domain score from its parts
res <- wri_resilience(resistance = 0.5, recovery = 0.4)
wri_domain_score(status = 0.9, resilience = res)
#> [1] 80
```
