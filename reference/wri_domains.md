# The eight WRI domains

A small reference table of the domains that make up the index, with the
colour firex uses for each domain in plots, and how many layers each
has.

## Usage

``` r
wri_domains()
```

## Value

A data frame with columns \`domain\` (id), \`label\`, \`description\`,
\`color\` (hex, matching \`wri_palette("domains")\`), \`n_layers\`
(published layers, excluding experimental ones), \`n_indicators\`, and
\`subdomains\` (comma-separated sub-domain ids, \`NA\` when there are
none).

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
wri_domains()
#>             domain            label
#> 1      air_quality      Air quality
#> 2      communities      Communities
#> 3   infrastructure   Infrastructure
#> 4      livelihoods      Livelihoods
#> 5 natural_habitats Natural habitats
#> 6   sense_of_place   Sense of place
#> 7          species          Species
#> 8            water            Water
#>                                                                                                                                                                                             description
#> 1                       Exposure to wildfire smoke (days with poor air quality) and how vulnerable residents are to it: respiratory illness, sensitive age groups, outdoor workers and hospital access.
#> 2  Social and institutional capacity to prepare for and withstand fire: wildfire plans, Firewise sites, volunteer fire stations, evacuation routes and social vulnerability, plus the means to recover.
#> 3 The built environment's capacity to resist ignition and support evacuation, firefighting and rebuilding: building codes, defensible space, egress roads, fire resources and wildland-urban interface.
#> 4                                  Economic vulnerability of households to wildfire disruption: income, unemployment, housing cost burden, fire-vulnerable jobs and the diversity of the local economy.
#> 5      Ecological condition of natural vegetation and its capacity to resist and recover from fire: remaining natural cover, protection, stand structure, drought stress, productivity and tree traits.
#> 6                               Places and species people value: iconic places (parks and historic structures) and culturally iconic species, scored as two sub-domains that are averaged in the index.
#> 7                                                                           Landscape-wide resilience of all mapped vertebrate and plant species: extinction risk, fire-response traits and range size.
#> 8                                                Condition of streamflow and the preparedness of water management: streamflow quantity and timing, drought plans and drinking water system reliability.
#>     color n_layers n_indicators                    subdomains
#> 1 #257de0       11            7                          <NA>
#> 2 #f47230       13           10                          <NA>
#> 3 #00b894        9            5                          <NA>
#> 4 #f2a600        9            5                          <NA>
#> 5 #ee7fac        4            0                          <NA>
#> 6 #008a17       19           12 iconic_places, iconic_species
#> 7 #6a4ce2        7            3                          <NA>
#> 8 #ec4647        8            4                          <NA>
wri_domains()[, c("label", "n_layers", "n_indicators")]
#>              label n_layers n_indicators
#> 1      Air quality       11            7
#> 2      Communities       13           10
#> 3   Infrastructure        9            5
#> 4      Livelihoods        9            5
#> 5 Natural habitats        4            0
#> 6   Sense of place       19           12
#> 7          Species        7            3
#> 8            Water        8            4
```
