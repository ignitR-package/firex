# Discovering Available Layers

This vignette shows how to inspect the Wildfire Resilience Index (WRI)
catalog with the original firex 0.1 functions, which still work
unchanged. Since firex 0.2,
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md)
and
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md)
offer a friendlier, labelled view of the same catalog; see
[`vignette("firex", package = "firex")`](https://ignitr-package.github.io/firex/articles/firex.md).
The rest of this vignette shows how to inspect the catalog before
downloading data. Users start by listing available layers, then narrow
the catalog to the layer ID they need. Catalog browsing reads the local
STAC index bundled with the package, so this step does not require a
large data download.

## Setup

Load firex. No other packages are needed for catalog browsing.

``` r

library(firex)
```

## Browsing the Full Catalog

[`wri_overview()`](https://ignitr-package.github.io/firex/reference/wri_overview.md)
reads the local STAC index and prints a structured summary of all 82
available layers. Call it with no arguments to see all domains,
dimensions, and data types at a glance:

``` r

wri_overview()
```

``` text
WRI DATA SUMMARY
-------------------
Read at: 2026-12-09 16:39:24
Layer ID naming convention: <domain>_<dimension>[_<indicator>]
Collections (1): wri_ignitR
Unique wri_domain values (11): air_quality, communities, iconic_places, iconic_species, infrastructure, livelihoods, natural_habitats, sense_of_place, species, unknown, water
Unique data_type values (3): aggregate, final_score, indicator
Unique wri_dimension values (5): domain_score, recovery, resilience, resistance, status
Total layers available: 82
Browse them with wri_layers(); explain one with wri_describe("<id>").
```

The object summarizes the 82 available layers grouped by domain,
dimension, and data type. The parsed catalog is cached for the session:
`wri_overview(fresh = FALSE)` (and the same argument of
[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)
and
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md))
re-uses it instead of reading the files again.

## Getting the Catalog as a Data Frame

[`wri_overview_df()`](https://ignitr-package.github.io/firex/reference/wri_overview_df.md)
returns the same information as a flat data frame, one row per layer.
This is useful for filtering with standard R tools:

``` r

df <- wri_overview_df()
nrow(df)
#> [1] 82

# Filter to water-domain aggregate layers
subset(
  df,
  wri_domain == "water" & data_type == "aggregate",
  select = c(id, wri_dimension, data_type)
)
#>                    id wri_dimension data_type
#> 75 water_domain_score  domain_score aggregate
#> 76   water_resilience    resilience aggregate
#> 77   water_resistance    resistance aggregate
#> 80       water_status        status aggregate
```

The ten named WRI domains are `air_quality`, `communities`,
`iconic_places`, `iconic_species`, `infrastructure`, `livelihoods`,
`natural_habitats`, `sense_of_place`, `species`, and `water`. The
`unknown` domain is used for the overall `WRI_score` layer. The five WRI
dimension values are `domain_score`, `recovery`, `resilience`,
`resistance`, and `status`. These columns are the raw STAC properties,
quirks included: for example, `iconic_places` and `iconic_species` are
the two sub-domains of sense of place, and three iconic-species
indicators have no dimension.
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md)
returns a cleaned table with separate `domain`, `subdomain`, `dimension`
and `level` columns.

## Inspecting a Single Layer

Once you have identified a layer ID,
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
retrieves its full metadata record, including the hosted COG URL,
geographic extent, CRS, and classification properties. Transposing with
[`t()`](https://rspatial.github.io/terra/reference/transpose.html) makes
it easier to read:

``` r

t(layer_info("WRI_score"))
#>               [,1]
#> id            "WRI_score"
#> collection    "wri_ignitR"
#> asset_name    "data"
#> asset_href    "https://knb.ecoinformatics.org/data/wri-data-processing/cogs/WRI_score.tif"
#> asset_type    "image/tiff; application=geotiff; profile=cloud-optimized"
#> datetime      "2026-06-05T00:00:00Z"
#> proj_code     "EPSG:5070"
#> data_type     "final_score"
#> wri_domain    "unknown"
#> wri_dimension NA
#> is_hosted     "TRUE"
#> xmin          "-146.2082"
#> ymin          "19.1074"
#> xmax          "173.7109"
#> ymax          "54.8056"
#> label         "Wildfire Resilience Index score"
#> level         "index"
#> units         "score 0–100"
#> size_mb       "3488.3"
#> description   "The headline Wildfire Resilience Index, 0–100: ..."
```

The `asset_href` field is the direct URL to the hosted COG file on KNB.
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
uses this URL to open a virtual connection via GDAL; you do not need to
use it directly
([`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)
gives the GDAL path for other software). Since firex 0.2,
[`layer_info()`](https://ignitr-package.github.io/firex/reference/layer_info.md)
also returns the layer’s `label`, `level`, `units`, `size_mb` and
`description` from the bundled layer dictionary.

The `xmin`, `ymin`, `xmax`, and `ymax` fields are the STAC item bounding
box in WGS84. Treat them with care: they are an artefact of reprojecting
the EPSG:5070 grid, whose Aleutian Islands cross the 180th meridian, and
they do not describe the data (for example, `ymax` is 54.8 degrees north
although the index reaches the Arctic coast of Alaska). firex checks
areas of interest against the true grid extent in EPSG:5070 instead.

## Advanced: Querying STAC Items Directly

For filtering on combinations of properties not easily expressed as data
frame queries,
[`query_stac_flexible()`](https://ignitr-package.github.io/firex/reference/query_stac_flexible.md)
filters the underlying STAC item list by any property value:

``` r

catalog <- wri_overview()
items <- lapply(catalog$data$items, function(x) x$item)

# All resistance indicators in the water domain
water_resist <- query_stac_flexible(
  items,
  wri_domain = "water",
  wri_dimension = "resistance",
  data_type = "indicator"
)

vapply(water_resist, function(x) x$id, character(1))
#> [1] "water_resistance_drought_plans"
#> [2] "water_resistance_water_treatment"
```

Since firex 0.2, a filter value may also be a vector (an item matches if
its property equals any of the values), e.g.
`query_stac_flexible(items, wri_dimension = c("status", "resistance"))`.

Once users identify a layer ID, they can pass that ID to
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
or
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
with a place name, a bounding box, or an existing spatial object as the
area of interest.
