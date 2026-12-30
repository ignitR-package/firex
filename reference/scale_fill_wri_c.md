# Continuous WRI fill scale

A ggplot2 fill scale using a firex palette - the sequential blue
\`"wri"\` ramp by default (light = low resilience, dark = high).

## Usage

``` r
scale_fill_wri_c(
  palette = "wri",
  limits = NULL,
  ...,
  reverse = FALSE,
  na.value = "transparent",
  aesthetics = "fill"
)
```

## Arguments

- palette:

  Palette name passed to \[wri_palette()\]: \`"wri"\`, \`"viridis"\`,
  \`"mako"\`, \`"inferno"\` or \`"diverging"\`.

- limits:

  Numeric length-2 limits, or \`NULL\` to use the data range. Use \`c(0,
  100)\` for scores and \`c(0, 1)\` for indicators to make maps
  comparable.

- ...:

  Passed on to \[ggplot2::scale_fill_gradientn()\] (for example
  \`name\`, \`breaks\`, \`labels\`, \`guide\`).

- reverse:

  Logical; reverse the palette.

- na.value:

  Colour for missing values (default transparent).

- aesthetics:

  Aesthetics the scale applies to.

## Value

A ggplot2 \`Scale\` object.

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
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
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  df <- expand.grid(x = 1:20, y = 1:20)
  df$value <- df$x * 5
  ggplot2::ggplot(df, ggplot2::aes(x, y, fill = value)) +
    ggplot2::geom_raster() +
    scale_fill_wri_c(limits = c(0, 100)) +
    theme_wri(map = TRUE)
}
```
