# Describe a WRI layer

Prints a readable "card" for one or more layers: what the layer
measures, where it sits in the index (WRI score \> domain \> dimension
\> indicator), how it is calculated, its data sources, units, file size
and URL.

## Usage

``` r
wri_describe(id)
```

## Arguments

- id:

  Layer id(s), e.g. \`"water_resistance"\`. Case-insensitive. Unknown
  ids error with "Did you mean" suggestions. A \[wri_layers()\] table is
  also accepted.

## Value

The catalog row(s) for \`id\` as a data frame, invisibly (columns as in
\[wri_layers()\] plus \`short_label\`, \`source\` and
\`higher_is_better\`).

## See also

Other discover:
[`print.wri_layers()`](https://ignitr-package.github.io/firex/reference/print.wri_layers.md),
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
wri_describe("WRI_score")
#> Wildfire Resilience Index score
#> ───────────────────────────────
#>   id         WRI_score
#>   path       WRI score
#>   level      index · score 0–100 (higher = more resilient)
#>   file       3.5 GB Cloud-Optimized GeoTIFF · 90 m · EPSG:5070
#> 
#>   What it measures
#>     The headline Wildfire Resilience Index, 0–100: the unweighted mean of the
#>     eight domain scores, with sense of place first averaged from its iconic
#>     places and iconic species scores. Higher means more resilient to wildfire.
#> 
#>   How it is calculated
#>     WRI = mean of the 8 domain scores (0–100). Sense of place enters as the
#>     mean of its iconic places and iconic species scores.
#> 
#>   Source
#>     Derived from the eight WRI domain scores (NCEAS Wildfire Resilience Index,
#>     2024 snapshot)
#> 
#>   children   air_quality_domain_score, communities_domain_score,
#>              infrastructure_domain_score, livelihoods_domain_score,
#>              natural_habitats_domain_score,
#>              sense_of_place_iconic_places_domain_score,
#>              sense_of_place_iconic_species_domain_score, species_domain_score,
#>              water_domain_score
#>   url        https://knb.ecoinformatics.org/data/wri-data-processing/cogs/WRI_score.tif
#>   next       wri_get("WRI_score", aoi = <place>)
wri_describe("air_quality_resistance_asthma")
#> Air quality — resistance: adult asthma prevalence
#> ─────────────────────────────────────────────────
#>   id         air_quality_resistance_asthma
#>   path       WRI score › Air quality › Resilience › Resistance › Asthma
#>              prevalence
#>   level      indicator · indicator 0–1 (higher = more resilient)
#>   file       104 MB Cloud-Optimized GeoTIFF · 90 m · EPSG:5070
#> 
#>   What it measures
#>     Share of adults with asthma, a group especially harmed by wildfire smoke.
#>     Scored 0–1 so that lower prevalence gives a higher score.
#> 
#>   How it is calculated
#>     A rescaled 0–1 resistance indicator (higher = more resilient); averaged
#>     with the other air quality resistance indicators into
#>     air_quality_resistance.
#> 
#>   Source
#>     CDC PLACES / Behavioral Risk Factor Surveillance System (BRFSS) county
#>     estimates (US); Statistics Canada health region estimates (Canada)
#> 
#>   url        https://knb.ecoinformatics.org/data/wri-data-processing/cogs/air_quality_resistance_asthma.tif
#>   next       wri_get("air_quality_resistance_asthma", aoi = <place>)
info <- wri_describe("water_resistance")
#> Water — resistance
#> ────────────────────
#>   id         water_resistance
#>   path       WRI score › Water › Resilience › Resistance
#>   level      dimension · indicator 0–1 (higher = more resilient)
#>   file       101 MB Cloud-Optimized GeoTIFF · 90 m · EPSG:5070
#> 
#>   What it measures
#>     Water resistance: the mean of drought plan quality and drinking water
#>     system reliability.
#> 
#>   How it is calculated
#>     Mean of its 2 indicators (missing values ignored):
#>     water_resistance_drought_plans, water_resistance_water_treatment.
#> 
#>   Source
#>     Derived from the water indicators (USGS NWIS, Water Survey of Canada,
#>     HydroBASINS, Jedd and Smith (2022) drought plan scores and EPA SDWIS)
#> 
#>   children   water_resistance_drought_plans, water_resistance_water_treatment
#>   url        https://knb.ecoinformatics.org/data/wri-data-processing/cogs/water_resistance.tif
#>   next       wri_get("water_resistance", aoi = <place>)
info$source
#> [1] "Derived from the water indicators (USGS NWIS, Water Survey of Canada, HydroBASINS, Jedd and Smith (2022) drought plan scores and EPA SDWIS)"
```
