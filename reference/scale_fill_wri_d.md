# Discrete (classified) WRI fill scale

For classified maps and ordered categories (e.g. the output of
\`wri_classify()\`). Colours come from the ordinal blue ramp, so the
first (lowest) class is light and the last is dark; every class stays
visible on a white background.

## Usage

``` r
scale_fill_wri_d(
  palette = "wri",
  ...,
  reverse = FALSE,
  na.value = .wri_ink$na,
  aesthetics = "fill"
)
```

## Arguments

- palette:

  \`"wri"\` (ordinal blue steps), \`"diverging"\`, \`"viridis"\`,
  \`"mako"\` or \`"inferno"\`.

- ...:

  Passed on to \[ggplot2::discrete_scale()\] (for example \`name\`,
  \`labels\`, \`drop\`, \`guide\`).

- reverse:

  Logical; reverse the colour order.

- na.value:

  Colour for missing values.

- aesthetics:

  Aesthetics the scale applies to.

## Value

A ggplot2 \`Scale\` object.

## See also

Other visualization:
[`scale_colour_wri_domain()`](https://ignitr-package.github.io/firex/reference/scale_colour_wri_domain.md),
[`scale_fill_wri_c()`](https://ignitr-package.github.io/firex/reference/scale_fill_wri_c.md),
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
  df <- data.frame(
    class = factor(c("Very low", "Low", "Moderate", "High", "Very high"),
                   levels = c("Very low", "Low", "Moderate", "High",
                              "Very high")),
    n = c(5, 12, 30, 22, 8)
  )
  ggplot2::ggplot(df, ggplot2::aes(class, n, fill = class)) +
    ggplot2::geom_col(width = 0.7) +
    scale_fill_wri_d() +
    theme_wri()
}
```
