# Query STAC items flexibly by any property

Keeps the STAC items whose \`properties\` match every filter. A filter
value may be a vector, in which case an item matches if its property
equals any of the values. For a friendlier, labelled interface see
\[wri_layers()\].

## Usage

``` r
query_stac_flexible(items, ...)
```

## Arguments

- items:

  List of STAC items, e.g. \`wri_overview()\$data\$items\` or the
  \`features\` of a STAC API search result.

- ...:

  Named property-value pairs to filter by, e.g. \`wri_domain = "water"\`
  or \`wri_dimension = c("status", "resistance")\`.

## Value

The filtered list of items (same structure as \`items\`).

## See also

Other legacy:
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md),
[`print.wri_overview()`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md),
[`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md),
[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)

## Examples

``` r
items <- list(
  list(properties = list(wri_domain = "water", data_type = "status")),
  list(properties = list(wri_domain = "land", data_type = "status"))
)
query_stac_flexible(items, wri_domain = "water", data_type = "status")
#> [[1]]
#> [[1]]$properties
#> [[1]]$properties$wri_domain
#> [1] "water"
#> 
#> [[1]]$properties$data_type
#> [1] "status"
#> 
#> 
#> 
query_stac_flexible(items, wri_domain = c("water", "land"))
#> [[1]]
#> [[1]]$properties
#> [[1]]$properties$wri_domain
#> [1] "water"
#> 
#> [[1]]$properties$data_type
#> [1] "status"
#> 
#> 
#> 
#> [[2]]
#> [[2]]$properties
#> [[2]]$properties$wri_domain
#> [1] "land"
#> 
#> [[2]]$properties$data_type
#> [1] "status"
#> 
#> 
#> 
```
