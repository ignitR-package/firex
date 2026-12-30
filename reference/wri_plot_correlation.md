# Plot a correlation matrix as a lower-triangle heatmap

Shows how strongly WRI layers move together: blue = high together, red =
one is high where the other is low, gray = unrelated. Coefficients are
printed in each tile (for up to 14 layers).

## Usage

``` r
wri_plot_correlation(
  x,
  method = c("spearman", "pearson", "kendall"),
  sample = 1e+05,
  title = NULL,
  subtitle = NULL
)
```

## Arguments

- x:

  A \`wri_correlation\` from \[wri_correlation()\], a numeric
  correlation matrix, or a multi-layer \`SpatRaster\` (correlations are
  computed on a sample of cells).

- method:

  Correlation method when \`x\` is a raster: \`"spearman"\` (default),
  \`"pearson"\` or \`"kendall"\`.

- sample:

  Number of cells sampled when \`x\` is a raster.

- title, subtitle:

  Title / subtitle (\`NULL\` = automatic, \`NA\` = none).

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
[`wri_map_domains()`](https://ignitr-package.github.io/firex/reference/wri_map_domains.md),
[`wri_map_grid()`](https://ignitr-package.github.io/firex/reference/wri_map_grid.md),
[`wri_palette()`](https://ignitr-package.github.io/firex/reference/wri_palette.md),
[`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  m <- stats::cor(datasets::mtcars[, 1:5], method = "spearman")
  wri_plot_correlation(m, subtitle = NA)
}
```
