# Compare places domain by domain

A Cleveland dot plot: one row per domain, one dot per place, a gray
connector spanning the places and a gray tick at the West-wide median.
Up to three places share one panel (colours from the first three
categorical slots, which stay distinguishable for colour-blind readers);
more places become small multiples.

## Usage

``` r
wri_plot_compare(
  comparison,
  dimension = "domain_score",
  show_west = TRUE,
  full_scale = FALSE,
  title = NULL,
  subtitle = NULL
)
```

## Arguments

- comparison:

  A \`wri_comparison\` from \[wri_compare()\] (or a profile data frame
  with several places).

- dimension:

  Which dimension to compare: \`"domain_score"\` (default),
  \`"status"\`, \`"resistance"\`, \`"recovery"\` or \`"resilience"\`.

- show_west:

  Logical; draw West-wide medians (gray ticks) and stems from them.

- full_scale:

  Logical; \`TRUE\` draws the full 0-100 axis with stems from 0 (classic
  lollipop); \`FALSE\` (default) zooms to the data so small differences
  are visible.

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
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  cmp <- expand.grid(place = c("County A", "County B"),
                     domain = c("wri", "air_quality", "water", "species"),
                     stringsAsFactors = FALSE)
  cmp$dimension <- "domain_score"
  cmp$mean <- c(70, 74, 76, 71, 60, 68, 82, 79)
  cmp$west_median <- rep(c(73, 75, 70, 77), each = 2)
  wri_plot_compare(cmp)
}

# \donttest{
if (interactive()) {
  plot(wri_compare(c("Butte County, CA", "Boulder County, CO")))
}
# }
```
