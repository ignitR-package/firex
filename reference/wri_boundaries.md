# Bundled state, province and county boundaries

Returns the administrative boundaries that ship with firex, so maps and
summaries work offline. `level = "state"` gives the 14 admin-1 units of
the WRI study area (12 western US states, British Columbia and Yukon);
`level = "county"` gives every county or county-equivalent in the 12 US
states (including Alaska boroughs and census areas); `level = "city"`
gives the bundled populated places (points).

## Usage

``` r
wri_boundaries(level = c("state", "county", "city"), states = NULL)
```

## Arguments

- level:

  One of `"state"` (admin-1 units), `"county"` (US counties) or `"city"`
  (populated places, points).

- states:

  Optional character vector of states / provinces to keep, by name or
  abbreviation, case-insensitive (e.g.
  `c("CA", "oregon", "British Columbia")`). Canada has no county level
  in the bundled data.

## Value

A `SpatVector` in EPSG:4326. Columns for `"state"`: name, abbrev,
country, type. For `"county"`: name, namelsad, state, state_abbrev,
geoid. For `"city"`: name, state_abbrev, country, pop_max.

## Details

Sources (public domain): US Census Bureau cartographic boundary files
2023 at 1:20,000,000; Natural Earth 10m admin-1 states/provinces and
populated places. Polygons are simplified (about 1 km) and suitable for
mapping and summarising 90 m rasters, not for legal or cadastral use.

## See also

Other places:
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md),
[`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md),
[`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md),
[`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)

## Examples

``` r
states <- wri_boundaries("state")
states
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 14, 4  (geometries, attributes)
#> extent      : -179.1743, 179.7739, 31.33224, 71.35256  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :             name abbrev       country     type
#> type        :            <chr>  <chr>         <chr>    <chr>
#> values      :           Alaska     AK United States    State
#>                        Arizona     AZ United States    State
#>               British Columbia     BC        Canada Province
#>               ...
pnw <- wri_boundaries("county", states = c("OR", "Washington"))
nrow(pnw)
#> [1] 75
terra::plot(pnw)

```
