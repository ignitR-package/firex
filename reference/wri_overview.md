# Read the WRI STAC catalog

Reads the STAC catalog bundled with firex and returns a \`wri_overview\`
object holding the raw STAC tree and a flattened table of its items.
Most users will find \[wri_layers()\] friendlier; \`wri_overview()\` is
the low-level view of the STAC metadata.

## Usage

``` r
wri_overview(fresh = TRUE)
```

## Arguments

- fresh:

  Logical. If \`TRUE\` (default), re-reads the catalog from disk (and
  refreshes the session cache). If \`FALSE\`, reuses the catalog already
  read in this session, reading it only the first time.

## Value

An object of class \`wri_overview\`: a list with elements \`path\`
(catalog file), \`built_at\` (when the catalog was read), \`data\` (the
STAC tree: \`catalog_path\`, \`catalog\`, \`collections\`, \`items\`)
and \`wri_df\` (one row per item asset; see \[wri_overview_df()\]).

## Details

The parsed catalog is cached for the session, so repeated calls with
\`fresh = FALSE\` are instant.

## See also

Other legacy:
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md),
[`print.wri_overview()`](https://ignitr-package.github.io/firex/reference/print.wri_overview.md),
[`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md),
[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)

## Examples

``` r
ov <- wri_overview(fresh = FALSE)
ov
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
nrow(ov$wri_df)
#> [1] 82
```
