# Domain colour scales

Fixed identity colours for the 8 WRI domains, matched by domain id
(\`"water"\`) or label (\`"Water"\`). The overall WRI score (\`"wri"\`,
\`"WRI score"\`) is drawn in the text ink. The legend always lists
domains in the WRI order. Use these only where identity matters (charts,
not maps).

## Usage

``` r
scale_colour_wri_domain(..., aesthetics = "colour")

scale_color_wri_domain(..., aesthetics = "colour")

scale_fill_wri_domain(..., aesthetics = "fill")
```

## Arguments

- ...:

  Passed on to \[ggplot2::scale_colour_manual()\] /
  \[ggplot2::scale_fill_manual()\].

- aesthetics:

  Aesthetics the scale applies to.

## Value

A ggplot2 \`Scale\` object.

## See also

Other visualization:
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
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  df <- data.frame(domain = c("water", "species", "communities"),
                   score = c(61, 74, 55))
  ggplot2::ggplot(df, ggplot2::aes(score, domain, colour = domain)) +
    ggplot2::geom_point(size = 3) +
    scale_colour_wri_domain() +
    theme_wri()
}
```
