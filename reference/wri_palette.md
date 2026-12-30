# WRI colour palettes

Returns the colours firex uses for maps and charts, so your own plots
can match the package style.

## Usage

``` r
wri_palette(
  name = c("wri", "diverging", "domains", "viridis", "mako", "inferno", "classes",
    "bivariate"),
  n = NULL,
  reverse = FALSE
)
```

## Arguments

- name:

  Palette name, one of \`"wri"\`, \`"diverging"\`, \`"domains"\`,
  \`"viridis"\`, \`"mako"\`, \`"inferno"\`, \`"classes"\`,
  \`"bivariate"\`.

- n:

  Number of colours. \`NULL\` returns the palette's native steps (13 for
  \`"wri"\`, 9 for \`"diverging"\`, 8 for \`"domains"\`, 5 for
  \`"classes"\`, 9 for the hcl palettes and \`"bivariate"\`). Sequential
  and diverging palettes are interpolated in Lab space for other \`n\`;
  \`"domains"\` returns the first \`n\` slots.

- reverse:

  Logical; reverse the colour order.

## Value

A character vector of hex colours (named by domain id for \`"domains"\`
and by class for \`"bivariate"\`).

## Details

\* \`"wri"\` (default): sequential blue ramp, light = low resilience,
dark = high resilience. Use it for any score or indicator. \*
\`"diverging"\`: red (below a reference, e.g. the West-wide median)
through a neutral gray midpoint to blue (above). Use it for differences.
\* \`"domains"\`: one fixed colour per WRI domain (named by domain id).
Domain colours mark identity in charts; they are never cycled, so asking
for more than 8 is an error. \* \`"classes"\`: 5 ordinal steps of the
blue ramp for classified maps. \* \`"viridis"\`, \`"mako"\`,
\`"inferno"\`: perceptually uniform alternatives from
\[grDevices::hcl.colors()\] (dark = low, as in their originals). \*
\`"bivariate"\`: the 3 x 3 blue x orange scheme used by
\[wri_map_bivariate()\], named \`"\<x class\>-\<y class\>"\`.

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
[`wri_plot_compare()`](https://ignitr-package.github.io/firex/reference/wri_plot_compare.md),
[`wri_plot_correlation()`](https://ignitr-package.github.io/firex/reference/wri_plot_correlation.md),
[`wri_plot_distribution()`](https://ignitr-package.github.io/firex/reference/wri_plot_distribution.md),
[`wri_plot_profile()`](https://ignitr-package.github.io/firex/reference/wri_plot_profile.md),
[`wri_plot_scorecard()`](https://ignitr-package.github.io/firex/reference/wri_plot_scorecard.md),
[`wri_plot_structure()`](https://ignitr-package.github.io/firex/reference/wri_plot_structure.md)

## Examples

``` r
wri_palette()
#>  [1] "#cce3fd" "#b6d5f8" "#9dc8f7" "#84b9f3" "#6aabf1" "#519ced" "#338ced"
#>  [8] "#257de0" "#2370cd" "#1b64be" "#1757ac" "#0f4a96" "#0e3d7e"
wri_palette("diverging", n = 7)
#> [1] "#8B1E20" "#CD4D49" "#F19A92" "#EEEEEE" "#86B9F3" "#357ED7" "#0E4A96"
wri_palette("domains")
#>      air_quality      communities   infrastructure      livelihoods 
#>        "#257de0"        "#f47230"        "#00b894"        "#f2a600" 
#> natural_habitats   sense_of_place          species            water 
#>        "#ee7fac"        "#008a17"        "#6a4ce2"        "#ec4647" 
wri_palette("domains")[["water"]]
#> [1] "#ec4647"

# show a palette
pal <- wri_palette("wri", n = 9)
graphics::barplot(rep(1, 9), col = pal, border = NA, axes = FALSE)
```
