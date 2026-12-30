# Plot a place profile (report card) as a lollipop chart

One row per domain, sorted by score: the dot is the place's mean score,
the gray tick is the West-wide median and the stem shows the gap between
them. The overall WRI score is the dark vertical line. Several
dimensions (status, resistance, resilience ...) become side-by-side
panels on one 0-100 axis (0-1 dimensions are multiplied by 100).

## Usage

``` r
wri_plot_profile(
  profile,
  show_west = TRUE,
  full_scale = FALSE,
  title = NULL,
  subtitle = NULL
)
```

## Arguments

- profile:

  A \`wri_profile\` from \[wri_profile()\] (or a data frame with at
  least \`domain\`, \`dimension\` and \`mean\` columns, such as
  \`as.data.frame(profile)\`; a numeric \`scale\` column, as in profile
  output, is divided out first).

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
[`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  prof <- data.frame(
    place = "Example County",
    domain = c("wri", "air_quality", "communities", "water", "species"),
    dimension = "domain_score",
    id = c("WRI_score", "air_quality_domain_score",
           "communities_domain_score", "water_domain_score",
           "species_domain_score"),
    mean = c(71, 76, 58, 66, 80),
    west_median = c(73, 75, 62, 70, 77)
  )
  wri_plot_profile(prof)
}

# \donttest{
if (interactive()) {
  plot(wri_profile("Butte County, CA"))
}
# }
```
