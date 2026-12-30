# Buffered points from coordinates

Makes circular areas of interest around longitude/latitude points, e.g.
a 5 km circle around a town, a field site or an address you have already
geocoded. Vectorised over all arguments.

## Usage

``` r
wri_point(lon, lat, buffer_km = 1, name = NULL)
```

## Arguments

- lon:

  Numeric longitudes (decimal degrees, WGS84). Alternatively a
  data.frame or matrix with longitude/latitude columns (named lon/lat,
  lng/lat, longitude/latitude or x/y; otherwise the first two columns),
  or a length-2 numeric `c(lon, lat)` when `lat` is missing.

- lat:

  Numeric latitudes.

- buffer_km:

  Circle radius in kilometres (recycled). `0` returns plain points,
  which
  [`wri_extract()`](https://ignitr-package.github.io/firex/reference/wri_extract.md)
  can use for point sampling.

- name:

  Optional feature names (recycled); default `"Point (lon, lat)"`.

## Value

A `SpatVector` (EPSG:4326; polygons, or points when `buffer_km = 0`)
with one feature per point and columns name, type (`"point"`) and
source.

## Details

Circles are computed geodesically (spherical earth, 90 vertices), so a
`buffer_km` of 10 covers about 314 km^2 anywhere in the study area,
including Alaska.

## See also

Other places:
[`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md),
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md),
[`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md),
[`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)

## Examples

``` r
p <- wri_point(-121.6, 39.76, buffer_km = 5, name = "Paradise")
p
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 1, 3  (geometries, attributes)
#> extent      : -121.6585, -121.5415, 39.71503, 39.80497  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :     name  type                   source
#> type        :    <chr> <chr>                    <chr>
#> values      : Paradise point Coordinates; 5 km buffer
terra::expanse(p, unit = "km") # about 78.5 km^2
#> [1] 78.55484

# Vectorised
sites <- wri_point(c(-122.4, -105.3), c(37.8, 40.0), buffer_km = c(2, 10))
sites$name
#> [1] "Point (-122.4000, 37.8000)" "Point (-105.3000, 40.0000)"
```
