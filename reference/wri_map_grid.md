# Small-multiple maps of several WRI layers

One panel per layer, laid out in a grid with one shared legend, so
layers can be compared at a glance. Each panel title gives the layer's
short label and, on a second line, its mean (two short lines fit narrow
panels). Cells without data inside the area show in light gray.

## Usage

``` r
wri_map_grid(
  x,
  ncol = NULL,
  shared_scale = TRUE,
  aoi = NULL,
  title = NULL,
  subtitle = NULL,
  palette = "wri",
  boundaries = c("auto", "state", "county", "none"),
  labels = NULL,
  max_cells = 1e+06,
  limits = NULL,
  res = "auto",
  aoi_crs = NULL,
  legend_title = NULL
)
```

## Arguments

- x:

  A multi-layer \`SpatRaster\` (e.g. from \[wri_get()\]) or a character
  vector of layer ids (fetched over \`aoi\`).

- ncol:

  Number of columns (\`NULL\` chooses a near-square grid).

- shared_scale:

  Logical; use one colour scale for all panels.

- aoi:

  Area of interest (see \[wri_map()\]); used to fetch ids and drawn as
  an outline.

- title, subtitle:

  Plot title / subtitle (\`NULL\` = automatic, \`NA\` = none).

- palette:

  \`"wri"\` (default), \`"viridis"\`, \`"mako"\`, \`"inferno"\` or
  \`"diverging"\` (see \[wri_palette()\]). On a shared scale the
  diverging gray sits at the West-wide median when all panels share one
  (e.g. a single layer), otherwise at the middle of the colour range.

- boundaries:

  \`"auto"\`/\`"state"\` (state lines), \`"county"\` or \`"none"\`.

- labels:

  Optional panel labels (one per layer); default = the short dictionary
  labels.

- max_cells:

  Maximum raster cells drawn in total, split across panels but never
  fewer than 10,000 per panel (so with many layers more than
  \`max_cells\` cells may be drawn). Must be at least 10,000.

- limits:

  Colour limits for a shared scale: \`NULL\` (stretch to the data),
  \`"full"\` or two numbers.

- res:

  Resolution used when fetching ids.

- aoi_crs:

  CRS of a numeric \`aoi\` bounding box.

- legend_title:

  Title of the shared legend; \`NULL\` (default) builds one from the
  layers' units. Useful when mapping derived layers that are not catalog
  ids.

## Value

A ggplot object.

## Details

With \`shared_scale = TRUE\` all panels use one colour scale (0-1 layers
are shown x 100 when mixed with 0-100 scores). With \`shared_scale =
FALSE\` each panel is stretched to its own range and the legend reads
"lower ... higher".

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
[`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
[`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
[`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md),
[`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md),
[`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md),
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
  mk <- function(id, f) {
    r <- terra::rast(nrows = 40, ncols = 50, xmin = -2.2e6,
                     xmax = -2.2e6 + 4500, ymin = 1.95e6,
                     ymax = 1.95e6 + 3600, crs = "EPSG:5070")
    terra::values(r) <- f(seq_len(terra::ncell(r)))
    names(r) <- id
    r
  }
  r <- c(mk("water_domain_score", function(i) 40 + i %% 50),
         mk("species_domain_score", function(i) 90 - i %% 40))
  wri_map_grid(r, boundaries = "none")
}

# \donttest{
if (interactive()) {
  wri_map_grid(c("water_status", "water_resistance", "water_resilience"),
               aoi = "Oregon")
}
# }
```
