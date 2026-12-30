# Search the WRI layers by keyword

Finds layers whose id, label or description match every word of
\`pattern\` (case-insensitive regular expressions; several words = AND),
ranked by relevance: an exact id first, then label matches, then
description matches.

## Usage

``` r
wri_search(
  pattern,
  fields = c("id", "label", "description"),
  include_experimental = FALSE
)
```

## Arguments

- pattern:

  A single string, e.g. \`"asthma"\`, \`"water resistance"\` or
  \`"egress\|evacuation"\`.

- fields:

  Columns to search. Any of \`"id"\`, \`"label"\`, \`"short_label"\`,
  \`"description"\`, \`"source"\`, \`"domain"\`, \`"subdomain"\`,
  \`"dimension"\`, \`"indicator"\`, \`"units"\`, \`"level"\`.

- include_experimental:

  Logical. Also search experimental layers.

## Value

A \`wri_layers\` data frame of matching layers in rank order (zero rows
when nothing matches).

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
wri_search("asthma")
#> # WRI layers: 2 layers · 462 MB in total
#>   air_quality_resistance_asthma  Air quality — resistance: adult ast...   104 MB
#>   air_quality_resistance         Air quality — resistance                 358 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
wri_search("water resistance")
#> # WRI layers: 5 layers · 526 MB in total
#>   water_resistance                  Water — resistance                    101 MB
#>   water_resistance_water_treatment  Water — resistance: drinking wat...   100 MB
#>   water_resistance_drought_plans    Water — resistance: drought plans      70 MB
#>   water_domain_score                Water — domain score                  155 MB
#>   water_resilience                  Water — resilience                    101 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
wri_search("fire station|fire resource")
#> # WRI layers: 5 layers · 1.1 GB in total
#>   infrastructure_resistance_fire_resource_density
#>                                                   Infrastructure — r...   449 MB
#>   sense_of_place_iconic_places_resistance_fire_resource_density
#>                                                   Sense of place: ic...    65 MB
#>   infrastructure_resistance                       Infrastructure — r...   403 MB
#>   sense_of_place_iconic_places_resistance         Sense of place: ic...    69 MB
#>   sense_of_place_iconic_places_resistance_structures
#>                                                   Sense of place: ic...    65 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
# Which layers use OpenStreetMap?
wri_search("OpenStreetMap", fields = "source")
#> # WRI layers: 12 layers · 2.0 GB in total
#>   communities_domain_score                        Communities — doma...   114 MB
#>   communities_resistance                          Communities — resi...   114 MB
#>   communities_resilience                          Communities — resi...   114 MB
#>   infrastructure_domain_score                     Infrastructure — d...   383 MB
#>   infrastructure_resistance                       Infrastructure — r...   403 MB
#>   infrastructure_resilience                       Infrastructure — r...   381 MB
#>   sense_of_place_iconic_places_domain_score       Sense of place: ic...    69 MB
#>   sense_of_place_iconic_places_resistance         Sense of place: ic...    69 MB
#>   sense_of_place_iconic_places_resilience         Sense of place: ic...    69 MB
#>   communities_resistance_egress                   Communities — resi...    96 MB
#>   infrastructure_resistance_egress                Infrastructure — r...    95 MB
#>   sense_of_place_iconic_places_resistance_egress  Sense of place: ic...    65 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
```
