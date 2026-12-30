# Print a WRI overview summary

Prints a compact summary of the collections and layer metadata in a
\`wri_overview\` object.

## Usage

``` r
# S3 method for class 'wri_overview'
print(x, ...)
```

## Arguments

- x:

  A \`wri_overview\` object.

- ...:

  Additional arguments passed to the S3 method. Currently unused.

## Value

\`x\`, invisibly (called for its side effect of printing).

## See also

Other legacy:
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md),
[`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md),
[`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md),
[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)

## Examples

``` r
print(wri_overview(fresh = FALSE))
#> WRI DATA SUMMARY
#> -------------------
#> Read at: 2026-12-30 18:40:05
#> Layer ID naming convention: <domain>_<dimension>[_<indicator>]
#> Collections (1): wri_ignitR
#> Unique wri_domain values (11): air_quality, communities, iconic_places, iconic_species, infrastructure, livelihoods, natural_habitats, sense_of_place, species, unknown, water
#> Unique data_type values (3): aggregate, final_score, indicator
#> Unique wri_dimension values (5): domain_score, recovery, resilience, resistance, status
#> Total layers available: 82
#> Browse them with wri_layers(); explain one with wri_describe("<id>").
```
