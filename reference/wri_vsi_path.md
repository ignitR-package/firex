# GDAL virtual file system path for WRI layers

Returns \`"/vsicurl/\<url\>"\` for each layer: the path GDAL-based
software (QGIS, \`gdalinfo\`, \`gdal_translate\`, Python \`rasterio\`,
\`terra::rast()\`) uses to stream a cloud-optimized GeoTIFF straight
from KNB without downloading it.

## Usage

``` r
wri_vsi_path(id)
```

## Arguments

- id:

  Character vector of layer ids, or a \[wri_layers()\] data frame.

## Value

Character vector of \`/vsicurl/\` paths, one per id.

## Details

Overviews: every layer carries internal overviews at factors 2-128 (180
m - 11.5 km). In GDAL tools open one with the open option
\`OVERVIEW_LEVEL=k\` (0-based); in R, \`terra::rast(wri_vsi_path(id),
opts = "OVERVIEW_LEVEL=4")\`. The overviews were built with
NaN-propagating averaging, so they lose cells near missing data (badly
for most layers); \[get_layer()\] averages native cells instead unless
the area is very large.

## See also

Other retrieve:
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md),
[`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md),
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md)

## Examples

``` r
wri_vsi_path("WRI_score")
#> [1] "/vsicurl/https://knb.ecoinformatics.org/data/wri-data-processing/cogs/WRI_score.tif"
wri_vsi_path(c("water_status", "species_domain_score"))
#> [1] "/vsicurl/https://knb.ecoinformatics.org/data/wri-data-processing/cogs/water_status.tif"        
#> [2] "/vsicurl/https://knb.ecoinformatics.org/data/wri-data-processing/cogs/species_domain_score.tif"
# \donttest{
if (interactive()) {
  # Stream the layer lazily with terra (only metadata is read here)
  r <- terra::rast(wri_vsi_path("WRI_score"))
  r
}
# }
```
