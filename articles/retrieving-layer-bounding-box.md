# Retrieving a Layer by Bounding Box

This vignette shows the simplest data retrieval workflow: request one
layer for one rectangular area of interest.
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
opens the hosted Cloud Optimized GeoTIFF (COG) through GDAL and uses
range requests, so the user does not need to download the full raster
file.

## Setup

``` r

library(firex)
library(terra)
```

## The Basic Call

[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
takes a layer ID, an `aoi` argument, and for numeric bounding boxes an
explicit `aoi_crs`. Supply the bounding box as
`c(xmin, ymin, xmax, ymax)`. The function checks overlap against the
layer extent and returns a terra raster in the COG native projection
(EPSG:5070, 90 m cells). Since firex 0.2, `aoi` can also be a place name
such as `"Santa Barbara County, CA"`, and `res` asks for coarser cells
(see
[`?get_layer`](https://ignitr-package.github.io/firex/reference/get_layer.md)).

``` r

# Santa Barbara County, CA in WGS84
sb <- c(-120.7, 34.4, -119.4, 35.1)

wri <- get_layer("WRI_score", aoi = sb, aoi_crs = "EPSG:4326")
wri
#> class       : SpatRaster
#> size        : 1171, 1489, 1  (nrow, ncol, nlyr)
#> resolution  : 90, 90  (x, y)
#> extent      : -2228010, -2094000, 1521152, 1626542  (xmin, xmax, ymin, ymax)
#> coord. ref. : NAD83 / Conus Albers (EPSG:5070)
#> source(s)   : memory
#> name        : WRI_score
#> min value   :  66.43679
#> max value   : 83.953781
```

## Plotting the Result

``` r

plot(
  wri,
  main = "WRI Score -- Santa Barbara County",
  col = hcl.colors(100, "YlOrRd", rev = TRUE)
)
```

For a finished map with a legend, state lines and a caption, use
`wri_map(wri)` (see
[`vignette("mapping", package = "firex")`](https://ignitr-package.github.io/firex/articles/mapping.md)).

![Figure 4. WRI score for a bounding box over Santa Barbara County, CA,
returned by get_layer(). Darker red values indicate higher WRI score
values.](fig4_wri_score_bbox.png)

Figure 4. WRI score for a bounding box over Santa Barbara County, CA,
returned by get_layer(). Darker red values indicate higher WRI score
values.

## Working With the Result

Because
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
returns a standard `SpatRaster`, the full terra ecosystem is immediately
available for analysis:

``` r

# Summary statistics (the WRI score runs 0-100; higher = more resilient)
global(wri, fun = c("mean", "sd", "min", "max"), na.rm = TRUE)
#>               mean       sd      min      max
#> WRI_score 75.34346 2.160591 66.43679 83.95378

# Write to a temporary location as a GeoTIFF
output_path <- file.path(tempdir(), "wri_score_sb.tif")
writeRaster(wri, output_path)

# Reproject to WGS84 for export to other tools
wri_wgs84 <- project(wri, "EPSG:4326")
```

## CRS Shorthand

`aoi_crs` accepts any format that terra recognizes: an integer EPSG
code, a character string, or a PROJ or WKT string. These are all
equivalent:

``` r

get_layer("WRI_score", aoi = sb, aoi_crs = 4326)
get_layer("WRI_score", aoi = sb, aoi_crs = "EPSG:4326")
get_layer("WRI_score", aoi = sb, aoi_crs = "WGS84")
```

## Retrieving Multiple Layers for the Same Area

Since firex 0.2,
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md)
fetches several layers in one call and returns them as one aligned,
multi-layer raster named by layer id:

``` r

water <- wri_get(
  c("water_domain_score", "water_status", "water_resistance", "water_resilience"),
  aoi = sb,
  aoi_crs = "EPSG:4326"
)
```

The 0.1 approach still works: use
[`lapply()`](https://rdrr.io/r/base/lapply.html) to iterate over a
vector of layer IDs. All layers share the same extent and resolution
once retrieved, so the results can be stacked directly with
[`terra::c()`](https://rspatial.github.io/terra/reference/c.html):

``` r

water_ids <- subset(
  wri_overview_df(),
  wri_domain == "water" & data_type == "aggregate"
)$id

water_layers <- lapply(
  water_ids,
  get_layer,
  aoi = sb,
  aoi_crs = "EPSG:4326"
)

names(water_layers) <- water_ids

stack <- do.call(c, water_layers)
plot(stack, col = hcl.colors(100, "YlOrRd", rev = TRUE))
```

## Extent Overlap and Error Handling

If the bounding box extends partly outside the COG coverage area,
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
returns the overlapping portion and issues a warning naming the sides
that overflowed:

``` r

wri_big <- get_layer(
  "WRI_score",
  aoi = c(-130, 30, -55, 55),
  aoi_crs = "EPSG:4326",
  res = "auto"
)
#> Warning: Requested bbox extends outside the layer extent to the south
#> (bottom), east (right).
```

If the bounding box falls entirely outside the covered area, the
function stops with an informative error before making any network
request:

``` r

tryCatch(
  get_layer(
    "WRI_score",
    aoi = c(-80, -90, -60, -70),
    aoi_crs = "EPSG:4326"
  ),
  error = function(e) message("Error: ", conditionMessage(e))
)
#> Error: Requested bbox does not overlap the layer extent. The WRI covers
#> 12 western US states (including Alaska), British Columbia and Yukon;
#> check the AOI coordinates and `aoi_crs`.
```

The check uses the true extent of the WRI grid in EPSG:5070. (firex 0.1
compared against the STAC item bounding box, which is unreliable, so
some areas in Alaska, Yukon and northern British Columbia were wrongly
reported as outside the data.)

Use a polygon boundary in place of a rectangular bounding box when you
already have a study area saved as a spatial object or file; see
[`vignette("spatial-objects-aoi", package = "firex")`](https://ignitr-package.github.io/firex/articles/spatial-objects-aoi.md).
