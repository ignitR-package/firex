# Fetch several WRI layers as one aligned raster stack

The workhorse for analysis: give it layer ids (or the result of
\[wri_layers()\] / \[wri_search()\]) and an area of interest and get
back one multi-layer \`SpatRaster\` whose layers share exactly the same
grid, named by layer id. The AOI is resolved once and only the parts of
each file that cover it are downloaded.

## Usage

``` r
wri_get(
  ids,
  aoi = NULL,
  aoi_crs = NULL,
  mask = TRUE,
  res = NULL,
  cache = getOption("firex.cache", FALSE),
  quiet = FALSE
)
```

## Arguments

- ids:

  Character vector of layer ids (case-insensitive), or a data frame with
  an \`id\` column such as \`wri_layers(domain = "water")\`. Duplicates
  are dropped.

- aoi:

  Optional area of interest used to crop the layer. Accepted inputs:

  - \`NULL\`, to return the full layer.

  - Place names, e.g. \`"Butte County, CA"\` or \`c("Oregon",
    "Washington")\`, resolved with \[wri_place()\].

  - Numeric vector \`c(xmin, ymin, xmax, ymax)\`.

  - Character file path readable by \`terra::vect()\` or
    \`terra::rast()\`, such as a shapefile, GeoJSON, GeoPackage, or
    raster file.

  - \`terra\` objects: \`SpatVector\`, \`SpatRaster\`, \`SpatExtent\`,
    \`SpatVectorProxy\`, \`SpatVectorCollection\`,
    \`SpatRasterCollection\`, or \`SpatRasterDataset\`.

  - \`sf\` or \`sfc\` objects.

  - \`sp\` spatial objects (needs the sp package).

  - \`raster\` package objects: \`RasterLayer\`, \`RasterStack\`,
    \`RasterBrick\`, or \`Extent\` (needs the raster package). An
    \`Extent\` has no CRS.

  - An \`sf\` \`bbox\` (from \`sf::st_bbox()\`; it keeps its CRS and
    only crops), or a matrix accepted by \`terra::ext()\`.

  CRS-less AOIs, such as numeric bounding boxes and extents, require
  \`aoi_crs\`.

- aoi_crs:

  Optional character or integer CRS specification for \`aoi\`, such as
  \`"EPSG:4326"\` or \`4326\`.

- mask:

  Logical. If \`TRUE\` (default) cells outside a polygon AOI are set to
  \`NA\`; bounding boxes, rasters and points only crop.

- res:

  \`NULL\` (native 90 m), a cell size in metres (\>= 90), or \`"auto"\`.
  See the Resolution section.

- cache:

  Logical. Save and re-use results on disk; see Caching.

- quiet:

  Logical. If \`FALSE\` (default) print one progress line per layer.

## Value

A \[terra::SpatRaster\] with one layer per id (names = ids), in
EPSG:5070. See \[get_layer()\] for resolution, masking and caching
rules.

## See also

Other retrieve:
[`get_layer()`](https://ignitr-package.github.io/firex/reference/get_layer.md),
[`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md),
[`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md),
[`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  # The three water dimensions for a county, at native resolution
  w <- wri_get(c("water_status", "water_resistance", "water_recovery"),
               aoi = "Butte County, CA")

  # Every domain score for a county at 1 km. (Whole-West reads of most
  # domain scores take tens of seconds each and come back with large
  # gaps; see the Resolution section of ?get_layer.)
  scores <- wri_get(wri_layers(level = "domain"), aoi = "Butte County, CA",
                    res = 1000)
  terra::plot(scores)
}
# }
```
