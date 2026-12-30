# Map a WRI layer

Draws a publication-ready map of one WRI layer in one call: the raster
in the sequential WRI blue ramp (light = low resilience, dark = high),
state (and, for small areas, county) lines, the outline of your area of
interest, a horizontal legend, and a source caption.

## Usage

``` r
wri_map(
  x,
  aoi = NULL,
  title = NULL,
  subtitle = NULL,
  palette = "wri",
  boundaries = c("auto", "state", "county", "none"),
  relative = FALSE,
  classify = FALSE,
  max_cells = 1e+06,
  legend_title = NULL,
  limits = NULL,
  res = "auto",
  aoi_crs = NULL
)
```

## Arguments

- x:

  A layer id (e.g. \`"WRI_score"\`) or a \`SpatRaster\` (first layer is
  mapped).

- aoi:

  Optional area of interest: a place name (see \[wri_place()\]),
  \`SpatVector\`, \`sf\` object, file path or numeric bounding box
  \`c(xmin, ymin, xmax, ymax)\`. Used to fetch \`x\` when it is an id
  and drawn as a dark outline. \`NULL\` maps the whole study area.

- title, subtitle:

  Plot title and subtitle. \`NULL\` builds them from the layer
  dictionary (title = layer label, subtitle = mean value and place). Use
  \`NA\` to omit.

- palette:

  \`"wri"\` (default), \`"viridis"\`, \`"mako"\`, \`"inferno"\` or
  \`"diverging"\` (gray at the layer's West-wide median when known, else
  at the middle of the colour range; red = below, blue = above).

- boundaries:

  Reference lines: \`"auto"\` (states, plus counties for areas under
  ~900 km across), \`"state"\`, \`"county"\` or \`"none"\`.

- relative:

  Logical; map the difference from the West-wide median of the layer
  (red = below, blue = above) instead of the value.

- classify:

  \`FALSE\` (continuous colours), \`TRUE\` or \`"west"\` (5 classes
  relative to the whole WRI area: the lowest ... highest fifth of the
  layer's West-wide distribution), \`"absolute"\` (5 equal bands: 0-20,
  20-40, ... 80-100 on 0-100 layers, 0.2 bands on 0-1 layers) or a
  numeric vector of class breaks (values below the first or above the
  last break get "Below ..." / "Above ..." classes). The West-wide
  fifths come from \[wri_benchmarks()\]: its stored quantiles (min, q10,
  q25, median, q75, q90, max) are interpolated linearly to the 20th,
  40th, 60th and 80th percentiles. Most places sit in a narrow band of
  the 0-100 scale (WRI scores are mostly 60-85), so absolute bands often
  paint a whole state one colour; West-relative fifths show where a
  place stands. Layers without a benchmark (e.g. your own rasters) fall
  back to \`"absolute"\`.

- max_cells:

  Maximum number of raster cells drawn (at least 10,000, so maps stay
  readable); larger rasters are averaged (in memory) or sampled on a
  regular grid (remote) first.

- legend_title:

  Legend title; \`NULL\` uses the layer label and units.

- limits:

  Colour limits: \`NULL\` (stretch to the data), \`"full"\` (valid range
  of the layer) or two numbers.

- res:

  Resolution used when \`x\` is an id; passed to \[get_layer()\].

- aoi_crs:

  CRS of a numeric \`aoi\` bounding box (default: EPSG:4326 for
  longitude/latitude values).

## Value

A ggplot object (print it to draw; add layers with \`+\`).

## Details

\*\*No data.\*\* The area being mapped (your AOI polygon, or the WRI
study area when there is no AOI) is drawn in light gray beneath the
raster, so cells without data show as gray rather than as the lightest
colour of the scale; the caption then says "Gray = no data".

\`x\` can be a layer id - the layer is then fetched at a resolution
suited to the area (\`res = "auto"\`) - or a \`SpatRaster\` you already
have (for example from \[wri_get()\]).

\*\*Colour limits.\*\* By default (\`limits = NULL\`) the colours
stretch over the 2nd-98th percentile of the values shown (rounded to
nice numbers), so differences inside your area are visible; values
beyond the limits get the end colours. Use \`limits = "full"\` for the
layer's whole valid range (0-100 or 0-1), which keeps several maps
comparable (\`"fixed"\` is a synonym), or give two numbers.

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
[`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
[`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
[`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
[`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md),
[`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md),
[`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md),
[`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md),
[`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  # any SpatRaster works: here a synthetic 0-100 surface in EPSG:5070
  r <- terra::rast(nrows = 60, ncols = 80, xmin = -2.2e6, xmax = -2.2e6 + 7200,
                   ymin = 1.95e6, ymax = 1.95e6 + 5400, crs = "EPSG:5070")
  terra::values(r) <- seq(20, 90, length.out = terra::ncell(r))
  names(r) <- "WRI_score"
  wri_map(r, boundaries = "none")
  wri_map(r, boundaries = "none", classify = "absolute")
}

# \donttest{
if (interactive()) {
  wri_map("WRI_score")                         # the whole West
  wri_map("water_domain_score", aoi = "Colorado")
  wri_map("WRI_score", aoi = "Butte County, CA", relative = TRUE)
  wri_map("WRI_score", aoi = "Montana", classify = TRUE) # West fifths
}
# }
```
