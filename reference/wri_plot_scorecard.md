# Scorecard heatmap of a place profile

A domains x dimensions grid of tiles coloured on the 0-100 WRI ramp,
with the score printed in each tile (white or near-black for contrast).
The small number under each score is the difference from the West-wide
median. Several places become side-by-side panels.

## Usage

``` r
wri_plot_scorecard(profile, show_west = TRUE, title = NULL, subtitle = NULL)
```

## Arguments

- profile:

  A \`wri_profile\` from \[wri_profile()\] (or a data frame with at
  least \`domain\`, \`dimension\` and \`mean\` columns, such as
  \`as.data.frame(profile)\`; a numeric \`scale\` column, as in profile
  output, is divided out first).

- show_west:

  Logical; print the difference from the West-wide median under each
  score.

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
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  prof <- expand.grid(
    domain = c("air_quality", "communities", "water"),
    dimension = c("status", "resistance", "resilience", "domain_score"),
    stringsAsFactors = FALSE
  )
  prof$place <- "Example County"
  prof$mean <- ifelse(prof$dimension == "domain_score",
                      seq(55, 80, length.out = nrow(prof)),
                      seq(0.4, 0.8, length.out = nrow(prof)))
  wri_plot_scorecard(prof)
}
```
