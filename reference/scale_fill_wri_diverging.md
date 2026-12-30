# Diverging WRI fill scale

Red (below the midpoint) - neutral gray (at the midpoint) - blue
(above). Limits are symmetric around the midpoint by default, so equal
distances above and below get equally strong colours. Use it for
differences from the West-wide median (see \`wri_relative()\`) or for
correlations.

## Usage

``` r
scale_fill_wri_diverging(
  midpoint = 0,
  limits = NULL,
  ...,
  reverse = FALSE,
  na.value = "transparent",
  aesthetics = "fill"
)
```

## Arguments

- midpoint:

  Value shown as neutral gray (default 0).

- limits:

  Numeric length-2 limits, or \`NULL\` for limits symmetric around
  \`midpoint\` that cover the data.

- ...:

  Passed on to \[ggplot2::scale_fill_gradientn()\].

- reverse:

  Logical; swap the red and blue arms.

- na.value:

  Colour for missing values (default transparent).

- aesthetics:

  Aesthetics the scale applies to.

## Value

A ggplot2 \`Scale\` object.

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
[`scale_fill_wri_d()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_d.md),
[`theme_wri()`](https://ignitr-package.github.io/firex/reference/theme_wri.md),
[`wri_map()`](https://ignitr-package.github.io/firex/reference/wri_map.md),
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
  df <- expand.grid(x = 1:20, y = 1:20)
  df$diff <- (df$x - 8) * 1.5
  ggplot2::ggplot(df, ggplot2::aes(x, y, fill = diff)) +
    ggplot2::geom_raster() +
    scale_fill_wri_diverging(name = "Points vs West median") +
    theme_wri(map = TRUE)
}
```
