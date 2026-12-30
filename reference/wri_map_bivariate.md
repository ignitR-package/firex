# Bivariate map of two WRI layers

Colours every cell by its class on two layers at once, e.g. where
communities score low but natural habitats score high. Each layer is cut
into \`n\` quantile classes (terciles for \`n = 3\`) within the mapped
area, and the 3 x 3 colour key is drawn beside the map.

## Usage

``` r
wri_map_bivariate(
  x,
  y,
  n = 3,
  labels = NULL,
  aoi = NULL,
  palette = c("BlueOr", "DkBlue"),
  title = NULL,
  subtitle = NULL,
  boundaries = c("auto", "state", "county", "none"),
  max_cells = 1e+06,
  res = "auto",
  aoi_crs = NULL
)
```

## Arguments

- x, y:

  Layer ids or single-layer \`SpatRaster\`s. \`y\` is resampled to the
  grid of \`x\` when they differ.

- n:

  Number of classes per layer: 2, 3 (default) or 4 (4 only with
  \`"BlueOr"\`).

- labels:

  Optional character vector of length 2: short names for \`x\` and \`y\`
  used in the key and title.

- aoi:

  Area of interest (see \[wri_map()\]).

- palette:

  \`"BlueOr"\` (default) or \`"DkBlue"\`.

- title, subtitle:

  Plot title / subtitle (\`NULL\` = automatic).

- boundaries:

  \`"auto"\`, \`"state"\`, \`"county"\` or \`"none"\`.

- max_cells:

  Maximum raster cells drawn (at least 10,000).

- res:

  Resolution used when fetching ids.

- aoi_crs:

  CRS of a numeric \`aoi\` bounding box.

## Value

A ggplot object.

## Details

The default palette \`"BlueOr"\` is the published blue x orange scheme
from the biscale R package (built with Joshua Stevens' blending method;
it had the best colour-vision-deficiency separation of the published 3 x
3 schemes we tested). \`"DkBlue"\` is Joshua Stevens' original pink x
blue scheme
(\<https://www.joshuastevens.net/cartography/make-a-bivariate-choropleth-map/\>).

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
[`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
[`scale_fill_wri_diverging()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_diverging.md),
[`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md),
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
  mk <- function(id, f) {
    r <- terra::rast(nrows = 40, ncols = 50, xmin = -2.2e6,
                     xmax = -2.2e6 + 4500, ymin = 1.95e6,
                     ymax = 1.95e6 + 3600, crs = "EPSG:5070")
    terra::values(r) <- f(seq_len(terra::ncell(r)))
    names(r) <- id
    r
  }
  a <- mk("communities_domain_score", function(i) (i %% 50) * 2)
  b <- mk("natural_habitats_domain_score", function(i) (i %/% 50) * 2.5)
  wri_map_bivariate(a, b, boundaries = "none")
}

# \donttest{
if (interactive()) {
  wri_map_bivariate("communities_domain_score", "natural_habitats_domain_score",
                    aoi = "California")
}
# }
```
