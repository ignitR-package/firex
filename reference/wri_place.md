# Turn place names into polygons

The friendly front door to every firex function that takes an area of
interest. Type a state, province, county or city the way you would say
it; firex finds it in its bundled boundaries (offline) and, if it is not
there, asks OpenStreetMap.

## Usage

``` r
wri_place(
  name,
  type = c("auto", "state", "county", "city", "geocode"),
  geocode = TRUE,
  quiet = FALSE,
  timeout = 20
)
```

## Arguments

- name:

  Character vector of place names. One feature is returned per element,
  in order.

- type:

  What to look for: `"auto"` (default; state, then county, then city,
  then geocoder), `"state"` (admin-1 units only, including BC and
  Yukon), `"county"`, `"city"`, or `"geocode"` (skip the bundled data
  and ask OpenStreetMap directly). The bundled states and counties are
  complete for the study area, so `"state"` and `"county"` never fall
  back to the geocoder; `"auto"` and `"city"` do (when
  `geocode = TRUE`).

- geocode:

  Logical. If `TRUE` (default), names not found in the bundled
  boundaries are geocoded online with OpenStreetMap Nominatim. If
  `FALSE`, unknown names are an error with spelling suggestions.

- quiet:

  Logical. If `TRUE`, suppress informational messages.

- timeout:

  Seconds to wait for each Nominatim request (a positive number).

## Value

A `SpatVector` of polygons in EPSG:4326 with one feature per element of
`name` and columns:

- `name`: canonical name, e.g. `"Butte County, CA"`, `"California"`,
  `"Reno, NV"`; for geocoded places, the text you supplied.

- `type`: `"state"`, `"province"`, `"territory"`, `"county"`, `"city"`
  or `"geocoded"`.

- `source`: where the geometry came from.

## Matching rules

Matching ignores case, accents, punctuation and extra spaces.

- **States / provinces**: full name, postal code or common abbreviation:
  `"California"`, `"CA"`, `"Calif."`, `"british columbia"`, `"BC"`,
  `"Yukon Territory"`, `"Washington State"`.

- **Counties** (incl. Alaska boroughs and census areas): with or without
  the suffix ("County", "Co", "Borough", "Census Area", "Parish",
  "Municipality", "City and Borough") and with the state given by name
  or abbreviation, after a comma or not: `"Butte County, CA"`,
  `"Butte, California"`, `"butte county california"`, `"butte co ca"`,
  `"Matanuska-Susitna Borough"`. A county name that exists in several
  states (e.g. `"Lake County"`) is an error that lists the candidates;
  add the state. A trailing "Co" without a comma may be the suffix or
  Colorado, so `"Lake Co"` is ambiguous too; `"Lake Co, CO"`,
  `"Lake, CO"` and `"Lake Colorado"` mean Colorado.

- **Cities** from the bundled Natural Earth populated places become a
  circle of radius 10 km around the city point (type `"city"`), e.g.
  `"Reno"`, `"Vancouver, BC"`, `"city of Sacramento"`. When a name is
  both a county and a city (`"Sacramento"`), the county wins in
  `type = "auto"`; a message says so (use `type = "city"` for the city).
  When several cities share a name and no state is given, the most
  populous one is used (with a message).

- **Anything else** is sent to OpenStreetMap Nominatim when
  `geocode = TRUE`: national forests, towns, parks, neighbourhoods, ...
  (`"Paradise, CA"`, `"Yosemite National Park"`).

## Online geocoding

Geocoding is an online, opt-out feature: with `geocode = TRUE` (default)
names that are not bundled are looked up with the free OpenStreetMap
Nominatim service (`https://nominatim.openstreetmap.org`, limited to the
US and Canada). firex follows the Nominatim usage policy: it identifies
itself with a descriptive User-Agent, sends at most one request per
second and caches answers for the session. Point (and line) results are
buffered by 1 km. Geocoded shapes are (c) OpenStreetMap contributors,
ODbL. Set `geocode = FALSE` to stay offline; set
`options(firex.nominatim_url = ...)` to use your own Nominatim server.

## See also

Other places:
[`wri_boundaries()`](https://ignitr-package.github.io/firex/reference/wri_boundaries.md),
[`wri_place_names()`](https://ignitr-package.github.io/firex/reference/wri_place_names.md),
[`wri_point()`](https://ignitr-package.github.io/firex/reference/wri_point.md),
[`wri_study_area()`](https://ignitr-package.github.io/firex/reference/wri_study_area.md)

## Examples

``` r
wri_place("Butte County, CA")
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 1, 3  (geometries, attributes)
#> extent      : -122.0465, -121.0767, 39.29562, 40.1519  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :             name   type                            source
#> type        :            <chr>  <chr>                             <chr>
#> values      : Butte County, CA county US Census Bureau cartographic bo~
wri_place(c("Oregon", "butte co ca", "BC", "Reno"))
#> class       : SpatVector
#> geometry    : polygons
#> dimensions  : 4, 3  (geometries, attributes)
#> extent      : -139.0602, -114.0375, 39.29562, 60.00006  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (EPSG:4326)
#> names       :             name     type                            source
#> type        :            <chr>    <chr>                             <chr>
#> values      :           Oregon    state US Census Bureau cartographic bo~
#>               Butte County, CA   county US Census Bureau cartographic bo~
#>               British Columbia province Natural Earth 10m admin-1 (publi~
#>               ...

# Ambiguous county names list the candidates
try(wri_place("Lake County", geocode = FALSE))
#> Error : 'Lake County' matches 4 places: Lake County, CA; Lake County, CO; Lake County, MT; Lake County, OR.
#> Add the state, e.g. wri_place("Lake County, CA").

# \donttest{
if (interactive()) {
  # Not bundled: geocoded with OpenStreetMap Nominatim (online)
  paradise <- wri_place("Paradise, CA")
  terra::plot(paradise)
}
# }
```
