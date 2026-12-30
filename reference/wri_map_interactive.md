# Interactive web map of WRI layers

Draws one or more Wildfire Resilience Index layers on a zoomable
\[leaflet\](https://rstudio.github.io/leaflet/) map with a legend, a
scale bar, an outline of your area of interest and, for several layers,
a layer switcher. It is the quickest way to \*look around\* a place:
pan, zoom and flip between basemaps (street map, satellite) under the
scores.

## Usage

``` r
wri_map_interactive(
  x,
  aoi = NULL,
  palette = "wri",
  opacity = 0.8,
  basemap = "Esri.WorldGrayCanvas",
  aoi_crs = NULL,
  res = "auto",
  relative = FALSE,
  limits = NULL,
  max_mb = 3,
  quiet = FALSE
)
```

## Arguments

- x:

  What to map: a WRI layer id or a vector of ids (see \[wri_layers()\]),
  a \`wri_layers\` table, or a \`terra\` \`SpatRaster\` with one or more
  layers (e.g. from \[wri_get()\]). Ids are fetched with \[get_layer()\]
  over \`aoi\` at resolution \`res\`.

- aoi:

  Optional area of interest: a place name (see \[wri_place()\]), a
  \`SpatVector\` or \`sf\` polygon, a file path, or a numeric bounding
  box \`c(xmin, ymin, xmax, ymax)\`. Its outline is drawn and the map
  zooms to it. When \`x\` is a \`SpatRaster\`, it is cropped to the AOI
  extent.

- palette:

  Colour palette for continuous layers: \`"wri"\` (default, light = low
  resilience, dark = high), \`"viridis"\`, \`"mako"\`, \`"inferno"\` or
  \`"diverging"\`, or a vector of two or more colours. See
  \[wri_palette()\].

- opacity:

  Opacity of the raster images, between 0 and 1.

- basemap:

  Background tiles: one or more provider names from
  \`leaflet::providers\` (e.g. \`"Esri.WorldGrayCanvas"\`, the default
  quiet light-gray map; \`"Esri.WorldImagery"\` for satellite;
  \`"OpenTopoMap"\` or \`"Esri.WorldTopoMap"\` for terrain;
  \`"OpenStreetMap"\`). Several give a basemap switcher; a named vector
  sets the switcher labels. \`NULL\` or \`"none"\` draws no tiles. CARTO
  basemaps (\`"CartoDB.\*"\`) now require an API key and show a
  watermark without one.

- aoi_crs:

  CRS of \`aoi\` when it carries none (e.g. \`4326\` for a lon/lat
  bounding box).

- res:

  Resolution used when fetching layer ids: \`"auto"\` (default; a coarse
  overview for large areas), a number of metres, or \`NULL\` for native
  90 m cells. Ignored when \`x\` is a \`SpatRaster\`.

- relative:

  Logical. If \`TRUE\`, map each layer as the difference from its
  West-wide median (\[wri_relative()\]) with a diverging palette: blue
  above the West, red below.

- limits:

  Colour scale limits: \`NULL\` (default) stretches over the data,
  \`"full"\` uses the layer's whole valid range (\`"fixed"\` is accepted
  as a synonym), or a numeric \`c(min, max)\` used for every layer.

- max_mb:

  Approximate size limit in megabytes for each layer's image (default
  3). Larger values give sharper but heavier maps.

- quiet:

  Logical; suppress progress messages while fetching.

## Value

A \`leaflet\` htmlwidget. Print it to view it in the RStudio viewer or a
browser, add to it with other \`leaflet\` functions, or save it with
\`htmlwidgets::saveWidget()\`. With several layers, the first is shown
and the rest can be switched on in the layer control.

## Details

Rasters are resampled to Web Mercator (EPSG:3857) for display and
reduced so that each image stays below about \`max_mb\` megabytes, which
keeps the map fast and small enough to save with
\[htmlwidgets::saveWidget()\]. For analysis, use the original raster,
not the map.

By default the colours stretch over the bulk of the values in view (2nd
to 98th percentile, rounded outward, never beyond the layer's valid
range of 0-100 for domain scores and the WRI score or 0-1 for everything
else), so local differences are visible; use \`limits = "full"\` for the
whole valid range when maps must be comparable. Legends read from high
(top, dark) to low. Rasters whose values fall well outside the valid
range (for example differences from \[wri_relative()\]) are coloured on
their own range, with a diverging palette centred on zero when they
straddle it. Categorical rasters (from \[wri_classify()\]) get one
colour per class. The few Aleutian islands west of the 180th meridian
are not drawn.

## See also

Other interactive:
[`wri_explorer()`](https://ignitr-package.github.io/firex/reference/wri_explorer.md)

## Examples

``` r
if (requireNamespace("leaflet", quietly = TRUE)) {
  # Any SpatRaster on the WRI grid (here a small synthetic one)
  r <- terra::rast(nrows = 60, ncols = 60, xmin = -2200000,
                   xmax = -2200000 + 60 * 90, ymin = 1950000,
                   ymax = 1950000 + 60 * 90, crs = "EPSG:5070")
  terra::values(r) <- seq(0, 100, length.out = terra::ncell(r))
  names(r) <- "WRI_score"
  m <- wri_map_interactive(r)
  if (interactive()) m
}

# \donttest{
if (interactive() && requireNamespace("leaflet", quietly = TRUE)) {
  # Fetch and map a layer for a county, with a satellite basemap option
  wri_map_interactive("WRI_score", aoi = "Butte County, CA",
                      basemap = c("Esri.WorldGrayCanvas",
                                  "Esri.WorldImagery"))

  # Several layers: switch between them in the layer control
  wri_map_interactive(c("water_domain_score", "species_domain_score"),
                      aoi = "Oregon")

  # Where is the West's resilience above or below typical?
  wri_map_interactive("WRI_score", relative = TRUE)
}
# }
```
