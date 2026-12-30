# Distribution of WRI values (histogram)

Shows how values are spread across an area: bars are the share of the
area in each value range, coloured on the WRI ramp; the dark line marks
the median of the area and the gray line the West-wide median. Several
layers (or several places via \`by\`) become small multiples.

## Usage

``` r
wri_plot_distribution(
  x,
  by = NULL,
  bins = 30,
  show_west = TRUE,
  max_cells = 5e+05,
  title = NULL,
  subtitle = NULL
)
```

## Arguments

- x:

  A \`SpatRaster\` (one or more layers) or a numeric vector.

- by:

  Optional places to split by: a \`SpatVector\`/\`sf\` of polygons or
  place names (see \[wri_place()\]). One panel per place.

- bins:

  Approximate number of bars.

- show_west:

  Logical; mark the West-wide median of WRI layers.

- max_cells:

  Maximum cells read per layer (larger rasters are averaged or sampled
  first).

- title, subtitle:

  Title / subtitle (\`NULL\` = automatic, \`NA\` = none).

## Value

A ggplot object.

## Details

Cells of the WRI grid all have the same area (EPSG:5070 is an equal-area
projection), so the share of cells is the share of area.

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
[`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md),
[`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md),
[`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  r <- terra::rast(nrows = 60, ncols = 80, xmin = -2.2e6,
                   xmax = -2.2e6 + 7200, ymin = 1.95e6,
                   ymax = 1.95e6 + 5400, crs = "EPSG:5070")
  terra::values(r) <- stats::rnorm(terra::ncell(r), 70, 6)
  names(r) <- "WRI_score"
  wri_plot_distribution(r, show_west = FALSE)
}
```
