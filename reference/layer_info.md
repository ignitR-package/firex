# Get metadata for one WRI layer

Returns the STAC metadata row(s) for a single layer, plus its
human-readable label, level, units, size and description from the firex
layer dictionary. For a printed explanation use \[wri_describe()\].

## Usage

``` r
layer_info(layer_id, fresh = TRUE)
```

## Arguments

- layer_id:

  Character. The layer/item id to look up, e.g. \`"WRI_score"\`. See
  \[wri_layers()\] for all ids.

- fresh:

  Logical. If \`TRUE\` (default), re-reads the catalog from disk. If
  \`FALSE\`, reuses the catalog cached in this session.

## Value

A data frame with one row per asset of the layer (one row for every
hosted layer today): the STAC columns of \[wri_overview_df()\] followed
by \`label\`, \`level\`, \`units\`, \`size_mb\` and \`description\`.

## See also

Other legacy:
[`print.wri_overview()`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md),
[`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md),
[`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md),
[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)

## Examples

``` r
layer_info("WRI_score", fresh = FALSE)
#>          id collection asset_name
#> 1 WRI_score wri_ignitR       data
#>                                                                   asset_href
#> 1 https://knb.ecoinformatics.org/data/wri-data-processing/cogs/WRI_score.tif
#>                                                 asset_type             datetime
#> 1 image/tiff; application=geotiff; profile=cloud-optimized 2026-06-05T00:00:00Z
#>   proj_code   data_type wri_domain wri_dimension is_hosted      xmin    ymin
#> 1 EPSG:5070 final_score    unknown          <NA>      TRUE -146.2082 19.1074
#>       xmax    ymax                           label level       units size_mb
#> 1 173.7109 54.8056 Wildfire Resilience Index score index score 0–100  3488.3
#>                                                                                                                                                                                                                    description
#> 1 The headline Wildfire Resilience Index, 0–100: the unweighted mean of the eight domain scores, with sense of place first averaged from its iconic places and iconic species scores. Higher means more resilient to wildfire.
layer_info("water_status", fresh = FALSE)$label
#> [1] "Water — status"
```
