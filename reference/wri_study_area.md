# Outline of the WRI study area

The 14 admin-1 units covered by the Wildfire Resilience Index (Alaska,
Arizona, California, Colorado, Idaho, Montana, Nevada, New Mexico,
Oregon, Utah, Washington, Wyoming, British Columbia and Yukon),
dissolved into a single outline. Handy as a map backdrop or for checking
whether a place is covered.

## Usage

``` r
wri_study_area()
```

## Value

A one-feature `SpatVector` (EPSG:4326) with columns name, type
(`"study_area"`), source and n_units (14).

## See also

Other places:
[`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md),
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md),
[`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md),
[`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md)

## Examples

``` r
sa <- wri_study_area()
sa
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 1, 4  (geometries, attributes)
#> extent      : -179.1743, 179.7739, 31.33224, 71.35256  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :           name       type                    source n_units
#> type        :          <chr>      <chr>                     <chr>   <num>
#> values      : WRI study area study_area US Census Bureau cartogr~      14
terra::plot(sa)

```
