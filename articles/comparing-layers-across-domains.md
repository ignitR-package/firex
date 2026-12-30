# Comparing Layers Across Domains

The WRI measures resilience across eight domains: air quality,
communities, infrastructure, livelihoods, natural habitats, sense of
place, species, and water. Each domain has a domain score (0-100) and
resistance and resilience aggregates (0-1), and most also have a status
aggregate (0-1); communities and the iconic-places sub-domain of sense
of place have none. The domain score is 100 x mean(status, resilience),
except for communities, infrastructure and iconic places, where it is
100 x resilience (infrastructure’s status layer is only a presence mask;
see
[`?wri_domain_score`](https://ignitr-package.github.io/firex/reference/wri_domain_score.md)).
Recovery is published only as indicators. This vignette shows how to
retrieve several layers for the same area and compare them with the
firex 0.1 functions. Since firex 0.2,
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md),
[`wri_correlation()`](https://ignitr-package.github.io/firex/reference/wri_correlation.md)
and
[`wri_profile()`](https://ignitr-package.github.io/firex/reference/wri_profile.md)
do the same in fewer lines; see
[`vignette("analysis-recipes", package = "firex")`](https://ignitr-package.github.io/firex/articles/analysis-recipes.md)
and
[`vignette("place-profiles", package = "firex")`](https://ignitr-package.github.io/firex/articles/place-profiles.md).

Start by browsing the catalog to identify the layers you want:

``` r

library(firex)
library(terra)

# Get the full catalog as a data frame
df <- wri_overview_df()

# List all water-domain layers
subset(
  df,
  wri_domain == "water",
  select = c(id, wri_dimension, data_type)
)
#>                                     id wri_dimension data_type
#> 75                  water_domain_score  domain_score aggregate
#> 76                    water_resilience    resilience aggregate
#> 77                    water_resistance    resistance aggregate
#> 78      water_resistance_drought_plans    resistance indicator
#> 79    water_resistance_water_treatment    resistance indicator
#> 80                        water_status        status aggregate
#> 81 water_status_surface_water_quantity        status indicator
#> 82   water_status_surface_water_timing        status indicator
```

Retrieve two domain-level layers for the same area and compare them side
by side. The output of
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
is a terra `SpatRaster`, so standard terra operations work directly:

``` r

# Santa Barbara County, CA in WGS84
sb_bbox <- c(-120.7, 34.4, -119.4, 35.1)

water <- get_layer(
  "water_domain_score",
  aoi = sb_bbox,
  aoi_crs = "EPSG:4326"
)

air <- get_layer(
  "air_quality_domain_score",
  aoi = sb_bbox,
  aoi_crs = "EPSG:4326"
)

# Stack layers and plot together
stack <- c(water, air)
names(stack) <- c("Water domain", "Air quality domain")
plot(stack, col = hcl.colors(100, "YlOrRd", rev = TRUE))

# Compute pixel-level correlation between domains
cor(values(water), values(air), use = "complete.obs")
#>                    air_quality_domain_score
#> water_domain_score               -0.1213711
```

You can retrieve any number of layers this way. For systematic
comparisons, use [`lapply()`](https://rdrr.io/r/base/lapply.html) to
iterate over a vector of layer IDs (or, since firex 0.2,
`wri_get(water_ids, aoi = sb_bbox, aoi_crs = "EPSG:4326")` for one
aligned multi-layer raster):

``` r

# Retrieve all aggregate water-domain layers
water_ids <- subset(
  df,
  wri_domain == "water" & data_type == "aggregate"
)$id

water_layers <- lapply(
  water_ids,
  get_layer,
  aoi = sb_bbox,
  aoi_crs = "EPSG:4326"
)

names(water_layers) <- water_ids

# Inspect dimensions to confirm all layers are aligned
vapply(water_layers, terra::dim, integer(3))
```

![Figure 6. Four aggregate water-domain layers retrieved for Santa
Barbara County, CA using the same bounding box and iterated with
lapply(). Each panel is a SpatRaster in EPSG:5070; colour scales differ
by layer.](fig6_water_domains.png)

Figure 6. Four aggregate water-domain layers retrieved for Santa Barbara
County, CA using the same bounding box and iterated with lapply(). Each
panel is a SpatRaster in EPSG:5070; colour scales differ by layer.

The figure is generated from the reproducible script
`inst/figures/fig6_water_domains.R`.
