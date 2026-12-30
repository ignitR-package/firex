# Print the structure of the Wildfire Resilience Index

Draws the index as a tree - WRI score, domain scores, dimensions and
indicators - with each layer's short name and id, so you can see at a
glance what feeds into what. Uses box-drawing characters on UTF-8
consoles and plain ASCII elsewhere.

## Usage

``` r
wri_tree(domain = NULL, include_experimental = FALSE)
```

## Arguments

- domain:

  Optional domain (or sense-of-place sub-domain) to show only that
  branch, e.g. \`"water"\` or \`"Iconic species"\`.

- include_experimental:

  Logical. Include experimental layers.

## Value

Invisibly, a data frame of the tree's edges with columns \`parent\`,
\`child\` and \`level\` (the child's level).

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md)

## Examples

``` r
wri_tree("water")
#> └── Water  [water_domain_score]
#>     ├── Status  [water_status]
#>     │   ├── Streamflow quantity  [water_status_surface_water_quantity]
#>     │   └── Streamflow timing  [water_status_surface_water_timing]
#>     └── Resilience  [water_resilience]
#>         └── Resistance  [water_resistance]
#>             ├── Drought plans  [water_resistance_drought_plans]
#>             └── Drinking water systems  [water_resistance_water_treatment]
#> 
#> 8 layers (4 indicators). Details: wri_describe("<id>").
wri_tree("sense of place")
#> └── Sense of place  (mean of the two sub-domains)
#>     ├── Iconic places  [sense_of_place_iconic_places_domain_score]
#>     │   ├── Resilience  [sense_of_place_iconic_places_resilience]
#>     │   │   ├── Resistance  [sense_of_place_iconic_places_resistance]
#>     │   │   │   ├── Egress (iconic places)  [sense_of_place_iconic_places_resistance_egress]
#>     │   │   │   ├── Fire resources (iconic)  [sense_of_place_iconic_places_resistance_fire_resource_density]
#>     │   │   │   ├── Park resistance  [sense_of_place_iconic_places_resistance_national_parks]
#>     │   │   │   ├── Iconic structures  [sense_of_place_iconic_places_resistance_structures]
#>     │   │   │   └── WUI (iconic places)  [sense_of_place_iconic_places_resistance_wui]
#>     │   │   ├── Degree of protection  [sense_of_place_iconic_places_recovery_degree_of_protection]
#>     │   │   └── Park recovery  [sense_of_place_iconic_places_recovery_national_parks]
#>     │   └── Iconic place presence  [sense_of_place_iconic_places_status_presence]
#>     └── Iconic species  [sense_of_place_iconic_species_domain_score]
#>         ├── Status  [sense_of_place_iconic_species_status]
#>         │   └── Conservation status (iconic)  [sense_of_place_iconic_species_status_75_extinction_rescaled]
#>         └── Resilience  [sense_of_place_iconic_species_resilience]
#>             ├── Resistance  [sense_of_place_iconic_species_resistance]
#>             │   └── Resistance traits (iconic)  [sense_of_place_iconic_species_traits_resistance]
#>             ├── Range size (iconic)  [sense_of_place_iconic_species_area_recovery]
#>             └── Recovery traits (iconic)  [sense_of_place_iconic_species_traits_recovery]
#> 
#> 19 layers (12 indicators). Details: wri_describe("<id>").
edges <- wri_tree()
#> WRI score  [WRI_score]
#> ├── Air quality  [air_quality_domain_score]
#> │   ├── Status  [air_quality_status]
#> │   │   ├── Days AQI > 100  [air_quality_status_aqi_100]
#> │   │   └── Days AQI > 300  [air_quality_status_aqi_300]
#> │   └── Resilience  [air_quality_resilience]
#> │       └── Resistance  [air_quality_resistance]
#> │           ├── Asthma prevalence  [air_quality_resistance_asthma]
#> │           ├── COPD prevalence  [air_quality_resistance_copd]
#> │           ├── Hospital access  [air_quality_resistance_hospital_density]
#> │           ├── Vulnerable populations  [air_quality_resistance_vulnerable_populations]
#> │           └── Vulnerable workers  [air_quality_resistance_vulnerable_workers]
#> ├── Communities  [communities_domain_score]
#> │   └── Resilience  [communities_resilience]
#> │       ├── Resistance  [communities_resistance]
#> │       │   ├── Residents 65+  [communities_resistance_age_65_plus]
#> │       │   ├── CWPP coverage  [communities_resistance_cwpps]
#> │       │   ├── Disability  [communities_resistance_disability]
#> │       │   ├── Egress (communities)  [communities_resistance_egress]
#> │       │   ├── Firewise sites  [communities_resistance_firewise_communities]
#> │       │   ├── No-vehicle households  [communities_resistance_no_vehicle]
#> │       │   └── Volunteer fire stations  [communities_resistance_volunteer_fire_stations]
#> │       ├── Income and poverty  [communities_recovery_income]
#> │       ├── Incorporation  [communities_recovery_incorporation]
#> │       └── Home ownership  [communities_recovery_owners]
#> ├── Infrastructure  [infrastructure_domain_score]
#> │   ├── Status  [infrastructure_status]
#> │   └── Resilience  [infrastructure_resilience]
#> │       └── Resistance  [infrastructure_resistance]
#> │           ├── Building codes  [infrastructure_resistance_building_codes]
#> │           ├── Defensible space  [infrastructure_resistance_d_space]
#> │           ├── Egress (infrastructure)  [infrastructure_resistance_egress]
#> │           ├── Fire resources  [infrastructure_resistance_fire_resource_density]
#> │           └── Wildland-urban interface  [infrastructure_resistance_wildland_urban_interface]
#> ├── Livelihoods  [livelihoods_domain_score]
#> │   ├── Status  [livelihoods_status]
#> │   │   ├── Housing cost burden  [livelihoods_status_housing_burden]
#> │   │   ├── Median income  [livelihoods_status_median_income]
#> │   │   └── Unemployment  [livelihoods_status_unemployment]
#> │   └── Resilience  [livelihoods_resilience]
#> │       ├── Resistance  [livelihoods_resistance]
#> │       │   └── Fire-vulnerable jobs  [livelihoods_resistance_job_vulnerability]
#> │       └── Job diversity  [livelihoods_recovery_diversity_of_jobs]
#> ├── Natural habitats  [natural_habitats_domain_score]
#> │   ├── Status  [natural_habitats_status]
#> │   └── Resilience  [natural_habitats_resilience]
#> │       └── Resistance  [natural_habitats_resistance]
#> ├── Sense of place  (mean of the two sub-domains)
#> │   ├── Iconic places  [sense_of_place_iconic_places_domain_score]
#> │   │   ├── Resilience  [sense_of_place_iconic_places_resilience]
#> │   │   │   ├── Resistance  [sense_of_place_iconic_places_resistance]
#> │   │   │   │   ├── Egress (iconic places)  [sense_of_place_iconic_places_resistance_egress]
#> │   │   │   │   ├── Fire resources (iconic)  [sense_of_place_iconic_places_resistance_fire_resource_density]
#> │   │   │   │   ├── Park resistance  [sense_of_place_iconic_places_resistance_national_parks]
#> │   │   │   │   ├── Iconic structures  [sense_of_place_iconic_places_resistance_structures]
#> │   │   │   │   └── WUI (iconic places)  [sense_of_place_iconic_places_resistance_wui]
#> │   │   │   ├── Degree of protection  [sense_of_place_iconic_places_recovery_degree_of_protection]
#> │   │   │   └── Park recovery  [sense_of_place_iconic_places_recovery_national_parks]
#> │   │   └── Iconic place presence  [sense_of_place_iconic_places_status_presence]
#> │   └── Iconic species  [sense_of_place_iconic_species_domain_score]
#> │       ├── Status  [sense_of_place_iconic_species_status]
#> │       │   └── Conservation status (iconic)  [sense_of_place_iconic_species_status_75_extinction_rescaled]
#> │       └── Resilience  [sense_of_place_iconic_species_resilience]
#> │           ├── Resistance  [sense_of_place_iconic_species_resistance]
#> │           │   └── Resistance traits (iconic)  [sense_of_place_iconic_species_traits_resistance]
#> │           ├── Range size (iconic)  [sense_of_place_iconic_species_area_recovery]
#> │           └── Recovery traits (iconic)  [sense_of_place_iconic_species_traits_recovery]
#> ├── Species  [species_domain_score]
#> │   ├── Status  [species_status]
#> │   └── Resilience  [species_resilience]
#> │       ├── Resistance  [species_resistance]
#> │       │   └── Resistance traits  [species_resistance_traits]
#> │       ├── Range size  [species_recovery_range_area]
#> │       └── Recovery traits  [species_recovery_traits]
#> └── Water  [water_domain_score]
#>     ├── Status  [water_status]
#>     │   ├── Streamflow quantity  [water_status_surface_water_quantity]
#>     │   └── Streamflow timing  [water_status_surface_water_timing]
#>     └── Resilience  [water_resilience]
#>         └── Resistance  [water_resistance]
#>             ├── Drought plans  [water_resistance_drought_plans]
#>             └── Drinking water systems  [water_resistance_water_treatment]
#> 
#> 81 layers (46 indicators). Details: wri_describe("<id>").
table(edges$level)
#> 
#> dimension    domain indicator 
#>        25         9        46 
```
