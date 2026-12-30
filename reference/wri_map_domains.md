# Map all WRI domain scores at once

Fetches the domain scores and the overall WRI score for an area and maps
them as small multiples on one shared colour scale (fixed domain order,
WRI score last). The scale stretches to the values in view so
differences are visible; pass \`limits = "full"\` for the whole 0-100
range. Sense of place is the mean of its two sub-domain scores (iconic
places, iconic species), as in the WRI formula.

## Usage

``` r
wri_map_domains(aoi = NULL, res = "auto", ..., aoi_crs = NULL)
```

## Arguments

- aoi:

  Area of interest (see \[wri_map()\]); \`NULL\` = the whole study area.

- res:

  Resolution passed to \[wri_get()\] (default \`"auto"\`).

- ...:

  Further arguments passed to \[wri_map_grid()\] (e.g. \`title\`,
  \`limits\`, \`palette\`, \`boundaries\`).

- aoi_crs:

  CRS of a numeric \`aoi\` bounding box.

## Value

A ggplot object.

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
[`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
[`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
[`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md),
[`wri_map_bivariate()`](https://ignitr-package.github.io/firex/reference/wri_map_bivariate.md),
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
# \donttest{
if (interactive()) {
  wri_map_domains()
  wri_map_domains("Montana")
}
# }
```
