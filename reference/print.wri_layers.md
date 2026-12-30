# Print a WRI layer listing

Compact listing grouped by domain (or ranked, for search results), with
each layer's id, a short description and its download size.

## Usage

``` r
# S3 method for class 'wri_layers'
print(x, n = NULL, ...)
```

## Arguments

- x:

  A \`wri_layers\` object.

- n:

  Maximum number of layers to print (default all).

- ...:

  Ignored.

## Value

\`x\`, invisibly.

## See also

Other discover:
[`wri_check_availability()`](https://ignitr-package.github.io/firex/reference/wri_check_availability.md),
[`wri_children()`](https://ignitr-package.github.io/firex/reference/wri_children.md),
[`wri_describe()`](https://ignitr-package.github.io/firex/reference/wri_describe.md),
[`wri_domains()`](https://ignitr-package.github.io/firex/reference/wri_domains.md),
[`wri_layers()`](https://ignitr-package.github.io/firex/reference/wri_layers.md),
[`wri_search()`](https://ignitr-package.github.io/firex/reference/wri_search.md),
[`wri_tree()`](https://ignitr-package.github.io/firex/reference/wri_tree.md)

## Examples

``` r
print(wri_layers(domain = "water"))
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
print(wri_layers(), n = 5)
#> # WRI layers: 81 layers · 31.6 GB in total
#> # 1 experimental layer hidden (include_experimental = TRUE to show)
#> 
#> Index (1 · 3.5 GB)
#>   WRI_score                 WRI score                                     3.5 GB
#> 
#> Air quality (4 · 1.2 GB)
#>   air_quality_domain_score  Domain score                                  338 MB
#>   air_quality_status        Status                                        122 MB
#>   air_quality_resistance    Resistance                                    358 MB
#>   air_quality_resilience    Resilience                                    358 MB
#> # ... and 76 more (print(x, n = Inf) to see all)
#> 
#> # wri_describe("<id>") explains a layer; wri_get(<ids>, aoi) fetches it.
```
