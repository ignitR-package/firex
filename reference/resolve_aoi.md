# Resolve an area of interest

Converts supported area-of-interest inputs to a \`terra\` polygon,
bounding box, extent, and CRS, and keeps the true geometry for masking.

## Usage

``` r
resolve_aoi(aoi, aoi_crs = NULL)
```

## Arguments

- aoi:

  Area of interest. Accepted inputs include \`NULL\`, a numeric vector
  \`c(xmin, ymin, xmax, ymax)\`, a character file path readable by
  \`terra::vect()\` or \`terra::rast()\`, place names (any other
  character vector, resolved with \[wri_place()\]), \`sf\`/\`sfc\`
  objects, an sf \`bbox\`, \`raster\` package objects
  (\`RasterLayer\`/\`Stack\`/\`Brick\`, \`Extent\`), \`sp\`
  \`Spatial\*\` objects, or an object supported by \`terra::ext()\`.

- aoi_crs:

  Optional character or integer CRS specification for \`aoi\`, such as
  \`"EPSG:4326"\` or \`4326\`.

## Value

A length-1 logical with result metadata stored in attributes, including
\`"aoi"\` (extent polygon), \`"bbox"\`, \`"extent"\`, \`"crs"\`,
\`"type"\`, \`"geom"\` (the true geometry as a \`SpatVector\` when the
input had one, otherwise the extent polygon) and \`"message"\` when
validation fails.
