# Navigate the WRI hierarchy

\`wri_parent()\` gives the layer each layer feeds into (an indicator's
dimension aggregate, a dimension's domain score, a domain score's WRI
score). \`wri_children()\` gives the layers one level down, or every
descendant with \`recursive = TRUE\` - handy for fetching a whole
domain.

## Usage

``` r
wri_children(id, recursive = FALSE, include_experimental = FALSE)

wri_parent(id)
```

## Arguments

- id:

  Layer id(s). Case-insensitive; unknown ids error with suggestions.

- recursive:

  Logical. Return all descendants, not just direct children.

- include_experimental:

  Logical. Include experimental layers.

## Value

\`wri_parent()\`: a character vector the same length as \`id\` (\`NA\`
for \`WRI_score\`). \`wri_children()\`: a character vector of child ids
in catalog order (empty for indicators).

## Details

The hierarchy follows the WRI formulas: a domain score is the mean of
status and resilience; resilience combines resistance and recovery;
status, resistance and recovery average their indicators. Recovery
aggregates are not published, so recovery indicators are children of
resilience. The two sense-of-place sub-domain scores are both children
of \`WRI_score\`.

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
wri_children("water_domain_score")
#> [1] "water_status"     "water_resilience"
wri_children("water_domain_score", recursive = TRUE)
#> [1] "water_status"                        "water_resistance"                   
#> [3] "water_resilience"                    "water_status_surface_water_quantity"
#> [5] "water_status_surface_water_timing"   "water_resistance_drought_plans"     
#> [7] "water_resistance_water_treatment"   
wri_parent("water_resistance_drought_plans")
#> [1] "water_resistance"
wri_parent(c("WRI_score", "species_status"))
#> [1] NA                     "species_domain_score"
```
