# Get a WRI raster layer

Streams one hosted WRI layer (a cloud-optimized GeoTIFF on KNB) and
returns it cropped - and by default masked - to an area of interest, at
native 90 m resolution or any coarser resolution. Only the parts of the
file covering the area are downloaded.

## Usage

``` r
get_layer(
  id,
  aoi = NULL,
  aoi_crs = NULL,
  mask = TRUE,
  res = NULL,
  cache = getOption("firex.cache", FALSE),
  quiet = TRUE
)
```

## Arguments

- id:

  Character. Layer id to retrieve. See \[wri_layers()\] or
  \[wri_search()\] for available ids (case-insensitive).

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

  Logical. If \`FALSE\`, report what is read and from where.

## Value

A single-layer \[terra::SpatRaster\] in EPSG:5070 named \`id\`, cropped
to \`aoi\` (or the full layer when \`aoi = NULL\`). The full native
layer is returned lazily: nothing is downloaded until values are used.

## Resolution

\* \`res = NULL\` (default): native 90 m cells. \* \`res = \<metres\>\`
(\>= 90): cells of that size, aligned to the WRI grid, each the mean of
the valid 90 m cells it covers (very large areas are the exception; see
below). \* \`res = "auto"\`: the finest power-of-two multiple of 90 m
(90, 180, ... 11,520 m) that keeps the result within
\`getOption("firex.max_cells", 4e6)\` cells.

Coarse cells are computed in one of two ways: \* \*\*Exact\*\*
(averaging the valid 90 m cells, ignoring missing ones) when the read
needs at most \`getOption("firex.exact_read_cells", 2e7)\` native cells:
counties, metro areas and other areas up to roughly 400 x 400 km. This
takes a few seconds per layer. \* \*\*Fast\*\* for larger reads, using
the files' internal overviews where they are usable: state-sized and
whole-West maps take seconds. The hosted overviews were built with
NaN-propagating averaging, so they lose cells wherever data are missing
nearby (coasts, lakes, the edges of the study area). For \`WRI_score\`
and the layers that share its coverage (species, water, iconic species)
the loss is mostly limited to those edges.

For the other 58 of the 82 layers (including six of the nine domain
scores) the overviews are mostly empty, so firex averages native cells
up to \`getOption("firex.max_read_cells", 2.5e8)\` (about 30 s for a
state). Past that budget it reads the finest overview that fits, which
leaves large gaps, and \*\*warns\*\* how much coverage is lost.

Set \`options(firex.exact_read_cells = Inf)\` to always average native
cells within \`firex.max_read_cells\` (exact, slower), or lower it for
speed. Raise \`options(firex.max_read_cells = ...)\` for complete
coverage of very large areas.

Coarse values are clamped to the layer's valid range (0-1, or 0-100 for
scores).

## Caching

With \`cache = TRUE\` (or \`options(firex.cache = TRUE)\`) results are
saved as GeoTIFFs in \[wri_cache_dir()\] and re-used by identical later
requests. Whole layers at native resolution are never cached (use
\[wri_download()\]).

## See also

Other retrieve:
[`wri_download()`](https://ignitr-package.github.io/firex/reference/wri_download.md),
[`wri_get()`](https://ignitr-package.github.io/firex/reference/wri_get.md),
[`wri_get_domain()`](https://ignitr-package.github.io/firex/reference/wri_get_domain.md),
[`wri_vsi_path()`](https://ignitr-package.github.io/firex/reference/wri_vsi_path.md)

## Examples

``` r
# \donttest{
if (interactive()) {
  # Native 90 m cells for a county, masked to its boundary
  butte <- get_layer("WRI_score", aoi = "Butte County, CA")

  # A bounding box in lon/lat
  bay <- get_layer("water_domain_score", aoi = c(-122.6, 37.2, -121.7, 38.2),
                   aoi_crs = 4326)

  # The whole West in a few seconds (WRI_score's overviews are nearly
  # complete; most other layers are slow and patchy at this scale)
  west <- get_layer("WRI_score", res = "auto")
  terra::plot(west)
}
# }
```
