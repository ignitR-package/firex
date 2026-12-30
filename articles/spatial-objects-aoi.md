# Using Spatial Objects as Areas of Interest

This vignette shows how to pass a spatial object directly to
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
as the area of interest. This is useful when users already have a study
boundary, such as a shapefile, GeoJSON file, sf object, or terra object,
and do not want to manually enter bounding-box coordinates.

For spatial objects,
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
reads the object’s coordinate reference system, derives its extent, and
retrieves the overlapping COG tiles. The returned raster is cropped to
the area-of-interest extent and, **since firex 0.2, masked to the
polygon boundary by default** (`mask = TRUE`): cells outside the polygon
are `NA`. Use `mask = FALSE` for the firex 0.1 behaviour (extent only).
Bounding boxes, rasters and points are only cropped.

## Setup

``` r

library(firex)
library(terra)
library(sf)
```

## Accepted Input Types

[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md)
accepts several area-of-interest input types, including numeric bounding
boxes, spatial files, sf objects, and terra objects. Inputs without
stored coordinate reference system information, such as numeric bounding
boxes and `SpatExtent` objects, require `aoi_crs`. Since firex 0.2 it
also accepts place names, which are resolved with
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
from bundled state, province and county boundaries:

``` r

butte <- get_layer("WRI_score", aoi = "Butte County, CA")
```

## Example: Shapefile Path

Pass the file path as a character string. For a shapefile, the
coordinate reference system is read from the `.prj` sidecar file, so
`aoi_crs` is not needed.

``` r

shp <- system.file(
  "demos/data/Eaton_Perimeter_20250121.shp",
  package = "firex"
)

wri_eaton <- get_layer("WRI_score", aoi = shp)

wri_eaton
#> class       : SpatRaster
#> size        : 99, 145, 1  (nrow, ncol, nlyr)
#> resolution  : 90, 90  (x, y)
#> extent      : -2008770, -1995720, 1466612, 1475522  (xmin, xmax, ymin, ymax)
#> coord. ref. : NAD83 / Conus Albers (EPSG:5070)
#> name        : WRI_score
```

The returned raster covers the extent of the Eaton Fire perimeter, with
cells outside the perimeter set to `NA`. This avoids manually entering
coordinates while keeping the result compatible with terra workflows.
Compare the number of cells with data, masked and unmasked:

``` r

terra::global(wri_eaton, "notNA")
#>           notNA
#> WRI_score  7031

wri_eaton_box <- get_layer("WRI_score", aoi = shp, mask = FALSE)
terra::global(wri_eaton_box, "notNA")
#>           notNA
#> WRI_score 14355
```

## Example: sf Object

``` r

eaton <- sf::st_read(shp, quiet = TRUE)
wri_sf <- get_layer("WRI_score", aoi = eaton)

# The shapefile path and sf object define the same area of interest.
all.equal(terra::ext(wri_eaton), terra::ext(wri_sf))
#> [1] TRUE
```

This shows that users can choose the input format that best matches
their workflow. The package handles the spatial object and derives the
retrieval extent internally.

## Example: SpatExtent

A
[`terra::SpatExtent`](https://rspatial.github.io/terra/reference/SpatExtent-class.html)
stores only the bounding coordinates, not the coordinate reference
system. Because of this, `aoi_crs` must be supplied explicitly.

``` r

eaton_v <- terra::vect(shp)
eaton_crs <- terra::crs(eaton_v)
eaton_ext <- terra::ext(eaton_v)

wri_ext <- get_layer(
  "WRI_score",
  aoi = eaton_ext,
  aoi_crs = eaton_crs
)
```

![Figure 5. Polygon-based area-of-interest input: the Eaton Fire
perimeter. Left: get_layer(..., mask = FALSE) returns every cell of the
perimeter's bounding box (the firex 0.1 behaviour). Right: the default
since firex 0.2, mask = TRUE, sets cells outside the perimeter to
NA.](fig5_spatial_aoi_extent.png)

Figure 5. Polygon-based area-of-interest input: the Eaton Fire
perimeter. Left: get_layer(…, mask = FALSE) returns every cell of the
perimeter’s bounding box (the firex 0.1 behaviour). Right: the default
since firex 0.2, mask = TRUE, sets cells outside the perimeter to NA.

The figure is generated from the reproducible script
`inst/figures/fig5_bbox_vs_polygon.R`.
