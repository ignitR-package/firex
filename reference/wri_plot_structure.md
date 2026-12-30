# The structure of the Wildfire Resilience Index (sunburst)

A sunburst of the index: the inner ring holds the 8 domains (in their
identity colours), the middle ring their status / resistance / recovery
components, and the outer ring the individual indicators. Ring widths
are proportional to the number of indicators.

## Usage

``` r
wri_plot_structure(
  layers = NULL,
  labels = c("all", "domains", "none"),
  title = NULL,
  subtitle = NULL
)
```

## Arguments

- layers:

  Optional layer table to draw (e.g. \`wri_layers(domain = c("water",
  "species"))\`); default = the whole catalog. Needs columns \`id\`,
  \`level\`, \`domain\`, \`dimension\` (and optionally \`subdomain\`,
  \`short_label\`, \`indicator\`, \`experimental\`).

- labels:

  Which labels to draw: \`"all"\` (domains, components and indicators),
  \`"domains"\` or \`"none"\`.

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
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md)

## Examples

``` r
# \donttest{
if (requireNamespace("ggplot2", quietly = TRUE)) {
  wri_plot_structure()
}

# }
```
