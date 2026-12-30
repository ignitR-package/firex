# Browse the bundled place names

Lists every state, province, county and city that
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
can find offline, with the exact name it returns.

## Usage

``` r
wri_place_names(
  pattern = NULL,
  type = c("state", "county", "city"),
  states = NULL
)
```

## Arguments

- pattern:

  Optional regular expression (case-insensitive) matched against the
  place names.

- type:

  Which kinds of place to list: any of `"state"` (includes provinces and
  territories), `"county"`, `"city"`.

- states:

  Optional states / provinces to keep (names or abbreviations).

## Value

A data.frame with columns name (what
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md)
returns), type, state (2-letter code), country and population (cities
only).

## See also

Other places:
[`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md),
[`wri_place()`](https://ignitr-package.github.io/firex/reference/wri_place.md),
[`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md),
[`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)

## Examples

``` r
head(wri_place_names(type = "county", states = "MT"))
#>                    name   type state       country population
#> 1 Beaverhead County, MT county    MT United States         NA
#> 2   Big Horn County, MT county    MT United States         NA
#> 3     Blaine County, MT county    MT United States         NA
#> 4 Broadwater County, MT county    MT United States         NA
#> 5     Carbon County, MT county    MT United States         NA
#> 6     Carter County, MT county    MT United States         NA
wri_place_names("^San ")
#>                          name   type state       country population
#> 1       San Benito County, CA county    CA United States         NA
#> 2   San Bernardino County, CA county    CA United States         NA
#> 3        San Diego County, CA county    CA United States         NA
#> 4    San Francisco County, CA county    CA United States         NA
#> 5      San Joaquin County, CA county    CA United States         NA
#> 6  San Luis Obispo County, CA county    CA United States         NA
#> 7        San Mateo County, CA county    CA United States         NA
#> 8         San Juan County, CO county    CO United States         NA
#> 9       San Miguel County, CO county    CO United States         NA
#> 10        San Juan County, NM county    NM United States         NA
#> 11      San Miguel County, NM county    NM United States         NA
#> 12        San Juan County, UT county    UT United States         NA
#> 13        San Juan County, WA county    WA United States         NA
#> 14         San Bernardino, CA   city    CA United States    1745000
#> 15              San Diego, CA   city    CA United States    2916000
#> 16          San Francisco, CA   city    CA United States    3450000
#> 17               San Jose, CA   city    CA United States    1668000
#> 18        San Luis Obispo, CA   city    CA United States      65386
#> 19              San Mateo, CA   city    CA United States     626406
```
