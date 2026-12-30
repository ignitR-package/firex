# List the layers in the Wildfire Resilience Index

The starting point for finding data: a tidy table with one row per layer
(82 Cloud-Optimized GeoTIFFs on KNB), describing where it sits in the
index hierarchy, what it measures, its units and its download size.
Filters combine with AND; each filter accepts a vector (OR within it).

## Usage

``` r
wri_layers(
  domain = NULL,
  dimension = NULL,
  level = NULL,
  search = NULL,
  include_experimental = FALSE
)
```

## Arguments

- domain:

  Optional character vector of domains. Accepts ids (\`"air_quality"\`),
  labels (\`"Air quality"\`), any case, unambiguous prefixes (\`"air"\`)
  and the sense-of-place sub-domains (\`"iconic_places"\`, \`"Iconic
  species"\`). See \[wri_domains()\].

- dimension:

  Optional character vector: \`"status"\`, \`"resistance"\`,
  \`"recovery"\`, \`"resilience"\`, \`"domain_score"\` (labels like
  \`"Domain score"\` work too).

- level:

  Optional character vector: \`"index"\`, \`"domain"\`, \`"dimension"\`,
  \`"indicator"\`, or \`"aggregate"\` (= the first three).

- search:

  Optional search text; keeps matching layers ranked by relevance (see
  \[wri_search()\]).

- include_experimental:

  Logical. Include layers that are not part of the index (one leaked
  test layer today). Default \`FALSE\`.

## Value

A data frame of class \`wri_layers\` with columns \`id\`, \`label\`,
\`level\`, \`domain\`, \`subdomain\`, \`dimension\`, \`indicator\`,
\`units\`, \`size_mb\`, \`url\`, \`description\`, \`experimental\`. It
prints as a compact listing grouped by domain; use \`as.data.frame()\`
for the plain table.

## Details

The index hierarchy is: the \*\*WRI score\*\* (level \`"index"\`) is the
mean of eight \*\*domain\*\* scores; each domain score combines
\*\*dimension\*\* aggregates (status, resistance, recovery, resilience);
dimensions average their \*\*indicators\*\*. Domain scores and the WRI
score run 0-100; every other layer runs 0-1; higher always means more
resilient.

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
wri_layers()
#> # WRI layers: 81 layers · 31.6 GB in total
#> # 1 experimental layer hidden (include_experimental = TRUE to show)
#> 
#> Index (1 · 3.5 GB)
#>   WRI_score                                       WRI score               3.5 GB
#> 
#> Air quality (11 · 2.2 GB)
#>   air_quality_domain_score                        Domain score            338 MB
#>   air_quality_status                              Status                  122 MB
#>   air_quality_resistance                          Resistance              358 MB
#>   air_quality_resilience                          Resilience              358 MB
#>   air_quality_status_aqi_100                      Days AQI > 100          122 MB
#>   air_quality_status_aqi_300                      Days AQI > 300           88 MB
#>   air_quality_resistance_asthma                   Asthma prevalence       104 MB
#>   air_quality_resistance_copd                     COPD prevalence         106 MB
#>   air_quality_resistance_hospital_density         Hospital access         455 MB
#>   air_quality_resistance_vulnerable_populations   Vulnerable populat...   107 MB
#>   air_quality_resistance_vulnerable_workers       Vulnerable workers       88 MB
#> 
#> Communities (13 · 1.3 GB)
#>   communities_domain_score                        Domain score            114 MB
#>   communities_resistance                          Resistance              114 MB
#>   communities_resilience                          Resilience              114 MB
#>   communities_resistance_age_65_plus              Residents 65+           107 MB
#>   communities_resistance_cwpps                    CWPP coverage            84 MB
#>   communities_resistance_disability               Disability              106 MB
#>   communities_resistance_egress                   Egress (communities)     96 MB
#>   communities_resistance_firewise_communities     Firewise sites           82 MB
#>   communities_resistance_no_vehicle               No-vehicle households   104 MB
#>   communities_resistance_volunteer_fire_stations  Volunteer fire sta...    88 MB
#>   communities_recovery_income                     Income and poverty      108 MB
#>   communities_recovery_incorporation              Incorporation            90 MB
#>   communities_recovery_owners                     Home ownership          108 MB
#> 
#> Infrastructure (9 · 2.0 GB)
#>   infrastructure_domain_score                     Domain score            383 MB
#>   infrastructure_status                           Status                   84 MB
#>   infrastructure_resistance                       Resistance              403 MB
#>   infrastructure_resilience                       Resilience              381 MB
#>   infrastructure_resistance_building_codes        Building codes           84 MB
#>   infrastructure_resistance_d_space               Defensible space         72 MB
#>   infrastructure_resistance_egress                Egress (infrastruc...    95 MB
#>   infrastructure_resistance_fire_resource_density
#>                                                   Fire resources          449 MB
#>   infrastructure_resistance_wildland_urban_interface
#>                                                   Wildland-urban int...    94 MB
#> 
#> Livelihoods (9 · 885 MB)
#>   livelihoods_domain_score                        Domain score            108 MB
#>   livelihoods_status                              Status                  108 MB
#>   livelihoods_resistance                          Resistance               88 MB
#>   livelihoods_resilience                          Resilience               88 MB
#>   livelihoods_status_housing_burden               Housing cost burden     108 MB
#>   livelihoods_status_median_income                Median income           108 MB
#>   livelihoods_status_unemployment                 Unemployment            101 MB
#>   livelihoods_resistance_job_vulnerability        Fire-vulnerable jobs     88 MB
#>   livelihoods_recovery_diversity_of_jobs          Job diversity            88 MB
#> 
#> Natural habitats (4 · 11.4 GB)
#>   natural_habitats_domain_score                   Domain score            3.6 GB
#>   natural_habitats_status                         Status                  112 MB
#>   natural_habitats_resistance                     Resistance              3.9 GB
#>   natural_habitats_resilience                     Resilience              3.8 GB
#> 
#> Sense of place: iconic places (11 · 731 MB)
#>   sense_of_place_iconic_places_domain_score       Domain score             69 MB
#>   sense_of_place_iconic_places_resistance         Resistance               69 MB
#>   sense_of_place_iconic_places_resilience         Resilience               69 MB
#>   sense_of_place_iconic_places_status_presence    Iconic place presence    66 MB
#>   sense_of_place_iconic_places_resistance_egress  Egress (iconic pla...    65 MB
#>   sense_of_place_iconic_places_resistance_fire_resource_density
#>                                                   Fire resources (ic...    65 MB
#>   sense_of_place_iconic_places_resistance_national_parks
#>                                                   Park resistance          67 MB
#>   sense_of_place_iconic_places_resistance_structures
#>                                                   Iconic structures        65 MB
#>   sense_of_place_iconic_places_resistance_wui     WUI (iconic places)      65 MB
#>   sense_of_place_iconic_places_recovery_degree_of_protection
#>                                                   Degree of protection     65 MB
#>   sense_of_place_iconic_places_recovery_national_parks
#>                                                   Park recovery            67 MB
#> 
#> Sense of place: iconic species (8 · 3.0 GB)
#>   sense_of_place_iconic_species_domain_score      Domain score            360 MB
#>   sense_of_place_iconic_species_status            Status                  322 MB
#>   sense_of_place_iconic_species_resistance        Resistance              413 MB
#>   sense_of_place_iconic_species_resilience        Resilience              389 MB
#>   sense_of_place_iconic_species_status_75_extinction_rescaled
#>                                                   Conservation statu...   322 MB
#>   sense_of_place_iconic_species_traits_resistance
#>                                                   Resistance traits ...   413 MB
#>   sense_of_place_iconic_species_area_recovery     Range size (iconic)     411 MB
#>   sense_of_place_iconic_species_traits_recovery   Recovery traits (i...   387 MB
#> 
#> Species (7 · 5.6 GB)
#>   species_domain_score                            Domain score            782 MB
#>   species_status                                  Status                  695 MB
#>   species_resistance                              Resistance              832 MB
#>   species_resilience                              Resilience              812 MB
#>   species_resistance_traits                       Resistance traits       832 MB
#>   species_recovery_range_area                     Range size              890 MB
#>   species_recovery_traits                         Recovery traits         800 MB
#> 
#> Water (8 · 899 MB)
#>   water_domain_score                              Domain score            155 MB
#>   water_status                                    Status                  132 MB
#>   water_resistance                                Resistance              101 MB
#>   water_resilience                                Resilience              101 MB
#>   water_status_surface_water_quantity             Streamflow quantity     111 MB
#>   water_status_surface_water_timing               Streamflow timing       130 MB
#>   water_resistance_drought_plans                  Drought plans            70 MB
#>   water_resistance_water_treatment                Drinking water sys...   100 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
wri_layers(domain = "water")
#> # WRI layers: 8 layers · 899 MB in total
#> 
#> Water (8 · 899 MB)
#>   water_domain_score                   Domain score                       155 MB
#>   water_status                         Status                             132 MB
#>   water_resistance                     Resistance                         101 MB
#>   water_resilience                     Resilience                         101 MB
#>   water_status_surface_water_quantity  Streamflow quantity                111 MB
#>   water_status_surface_water_timing    Streamflow timing                  130 MB
#>   water_resistance_drought_plans       Drought plans                       70 MB
#>   water_resistance_water_treatment     Drinking water systems             100 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
wri_layers(level = "domain")
#> # WRI layers: 9 layers · 5.9 GB in total
#> 
#> Air quality (1 · 338 MB)
#>   air_quality_domain_score                    Domain score                338 MB
#> 
#> Communities (1 · 114 MB)
#>   communities_domain_score                    Domain score                114 MB
#> 
#> Infrastructure (1 · 383 MB)
#>   infrastructure_domain_score                 Domain score                383 MB
#> 
#> Livelihoods (1 · 108 MB)
#>   livelihoods_domain_score                    Domain score                108 MB
#> 
#> Natural habitats (1 · 3.6 GB)
#>   natural_habitats_domain_score               Domain score                3.6 GB
#> 
#> Sense of place: iconic places (1 · 69 MB)
#>   sense_of_place_iconic_places_domain_score   Domain score                 69 MB
#> 
#> Sense of place: iconic species (1 · 360 MB)
#>   sense_of_place_iconic_species_domain_score  Domain score                360 MB
#> 
#> Species (1 · 782 MB)
#>   species_domain_score                        Domain score                782 MB
#> 
#> Water (1 · 155 MB)
#>   water_domain_score                          Domain score                155 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
wri_layers(domain = "Iconic species", dimension = "resilience")
#> # WRI layers: 1 layer · 389 MB in total
#> 
#> Sense of place: iconic species (1 · 389 MB)
#>   sense_of_place_iconic_species_resilience  Resilience                    389 MB
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
# The plain table
head(as.data.frame(wri_layers(level = "indicator")))
#>                                              id
#> 1                    air_quality_status_aqi_100
#> 2                    air_quality_status_aqi_300
#> 3                 air_quality_resistance_asthma
#> 4                   air_quality_resistance_copd
#> 5       air_quality_resistance_hospital_density
#> 6 air_quality_resistance_vulnerable_populations
#>                                                  label     level      domain
#> 1        Air quality — status: days with AQI above 100 indicator air_quality
#> 2        Air quality — status: days with AQI above 300 indicator air_quality
#> 3    Air quality — resistance: adult asthma prevalence indicator air_quality
#> 4      Air quality — resistance: adult COPD prevalence indicator air_quality
#> 5            Air quality — resistance: hospital access indicator air_quality
#> 6 Air quality — resistance: smoke-sensitive age groups indicator air_quality
#>   subdomain  dimension              indicator         units size_mb
#> 1      <NA>     status                aqi_100 indicator 0–1   122.4
#> 2      <NA>     status                aqi_300 indicator 0–1    88.5
#> 3      <NA> resistance                 asthma indicator 0–1   104.5
#> 4      <NA> resistance                   copd indicator 0–1   105.6
#> 5      <NA> resistance       hospital_density indicator 0–1   454.6
#> 6      <NA> resistance vulnerable_populations indicator 0–1   107.3
#>                                                                                                              url
#> 1                    https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_status_aqi_100.tif
#> 2                    https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_status_aqi_300.tif
#> 3                 https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_resistance_asthma.tif
#> 4                   https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_resistance_copd.tif
#> 5       https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_resistance_hospital_density.tif
#> 6 https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_resistance_vulnerable_populations.tif
#>                                                                                                                                                                                                    description
#> 1 Number of days in 2024 when the air quality index (AQI) exceeded 100 (unhealthy for sensitive groups), interpolated between monitoring stations. Scored 0–1 so that fewer bad-air days gives a higher score.
#> 2                    Number of days in 2024 when the air quality index (AQI) exceeded 300 (hazardous), interpolated between monitoring stations. Scored 0–1 so that fewer hazardous days gives a higher score.
#> 3                                                                          Share of adults with asthma, a group especially harmed by wildfire smoke. Scored 0–1 so that lower prevalence gives a higher score.
#> 4                                    Share of adults with chronic obstructive pulmonary disease (COPD), a group especially harmed by wildfire smoke. Scored 0–1 so that lower prevalence gives a higher score.
#> 5                                                                             Access to acute care, measured as the kernel density of hospital locations. Higher density (better access) gives a higher score.
#> 6                                                                  Share of residents in the age groups most sensitive to smoke (over 65 and under 18). Scored 0–1 so that a lower share gives a higher score.
#>   experimental
#> 1        FALSE
#> 2        FALSE
#> 3        FALSE
#> 4        FALSE
#> 5        FALSE
#> 6        FALSE
```
