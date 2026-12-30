# Get the WRI STAC catalog as a data frame

Returns a flattened data frame of all STAC items and their metadata, one
row per asset (Cloud-Optimized GeoTIFF). The columns mirror the raw STAC
properties (\`wri_domain\`, \`wri_dimension\`, \`data_type\`, ...),
including their known quirks; \[wri_layers()\] gives a cleaned, labelled
table.

## Usage

``` r
wri_overview_df(fresh = TRUE)
```

## Arguments

- fresh:

  Logical. If \`TRUE\` (default), re-reads the catalog from disk (and
  refreshes the session cache). If \`FALSE\`, reuses the catalog already
  read in this session, reading it only the first time.

## Value

A data frame with one row per asset (COG/layer), with columns \`id\`,
\`collection\`, \`asset_name\`, \`asset_href\`, \`asset_type\`,
\`datetime\`, \`proj_code\`, \`data_type\`, \`wri_domain\`,
\`wri_dimension\`, \`is_hosted\`, \`xmin\`, \`ymin\`, \`xmax\`,
\`ymax\`.

## Details

Note that the \`xmin\`/\`ymin\`/\`xmax\`/\`ymax\` columns are the STAC
item bounding box in longitude/latitude, which is unreliable for this
catalog (it crosses the antimeridian); the true grid is the EPSG:5070
extent of the rasters.

## See also

Other legacy:
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md),
[`print.wri_overview()`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md),
[`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md),
[`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md)

## Examples

``` r
df <- wri_overview_df(fresh = FALSE)
head(df[, c("id", "wri_domain", "wri_dimension")])
#>                              id  wri_domain wri_dimension
#> 1                     WRI_score     unknown          <NA>
#> 2      air_quality_domain_score air_quality  domain_score
#> 3        air_quality_resilience air_quality    resilience
#> 4        air_quality_resistance air_quality    resistance
#> 5 air_quality_resistance_asthma air_quality    resistance
#> 6   air_quality_resistance_copd air_quality    resistance
```
