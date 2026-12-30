# Bundled data in `inst/extdata/`

This file documents where each bundled file comes from, its licence, and how
to rebuild it. The build scripts live in `data-raw/`. That folder is in the
GitHub repository but is not part of the installed package.

| File | Used by | Built by |
|---|---|---|
| `wri_boundaries.gpkg` | `wri_place()`, `wri_boundaries()`, `wri_study_area()`, `wri_place_names()`, map reference lines | `data-raw/boundaries.py` |
| `layer_dictionary.csv` | `wri_layers()`, `wri_search()`, `wri_describe()`, `wri_tree()`, labels in every plot | `data-raw/layer_dictionary.py` |
| `wri_benchmarks.csv` | `wri_benchmarks()`, `wri_profile()`, `wri_relative()`, West medians in plots | `data-raw/layer_facts.py` |
| `overview_health.csv` | `get_layer()` / `wri_get()` coarse reads (which overviews are safe) | `data-raw/layer_facts.py` |
| `metadata.csv` | legacy file from firex 0.1 (per-file metadata, sizes) | firex 0.1 |

## `wri_boundaries.gpkg`

A GeoPackage in EPSG:4326 with three layers. Polygons are simplified to
about 1 km. They are fine for mapping and summarizing 90 m rasters, but not
for legal or cadastral use.

| Layer | Features | Fields | Source |
|---|---|---|---|
| `admin1` | 14: the 12 study-area states (AK, AZ, CA, CO, ID, MT, NV, NM, OR, UT, WA, WY), British Columbia and Yukon | `name`, `abbrev`, `country`, `type` | US states: US Census Bureau cartographic boundary file `cb_2023_us_state_20m`. Canada: Natural Earth 10m admin-1 states/provinces, simplified with a 0.01° tolerance |
| `admin2` | 444 counties and county-equivalents in the 12 states, including Alaska boroughs and census areas | `name`, `namelsad`, `state`, `state_abbrev`, `geoid` | US Census Bureau cartographic boundary file `cb_2023_us_county_20m` |
| `cities` | 305 populated places inside the 14 units | `name`, `state_abbrev`, `country`, `pop_max` | Natural Earth 10m populated places (simple), spatially joined to `admin1` |

**Licences.** US Census Bureau cartographic boundary files are US Government
works in the public domain
(<https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html>).
Natural Earth data are in the public domain
(<https://www.naturalearthdata.com/about/terms-of-use/>). No attribution is
required, but firex credits both in `DESCRIPTION`, the README and
`?wri_boundaries`.

**Study-area membership.** On 2026-12-09, each candidate state and province
was intersected with the valid `WRI_score` cells. Every listed unit holds at
least 2.8% of the index area, and no other state or province intersects the
index. Alaska is about 22% of the index area and British Columbia about 15%.

**Rebuild.**

1. Download and unzip `cb_2023_us_state_20m`, `cb_2023_us_county_20m`,
   `ne_10m_admin_1_states_provinces` and `ne_10m_populated_places_simple`
   into one folder.
2. From the package root, run
   `python3 data-raw/boundaries.py <that-folder>`. It needs geopandas.

The script overwrites `inst/extdata/wri_boundaries.gpkg` and prints the
feature counts and file size.

**Geocoded places are not bundled.** Names that are not in this file can be
looked up online by `wri_place()` with OpenStreetMap Nominatim. Those shapes
are © OpenStreetMap contributors, ODbL. Nominatim is only used when
`geocode = TRUE`, at most 1 request per second, and with a User-Agent that
identifies firex.

## `layer_dictionary.csv`

One row per WRI layer (82). Columns: `id`, `label`, `short_label`, `level`,
`domain`, `subdomain`, `dimension`, `indicator`, `description`, `source`,
`units`, `higher_is_better`, `experimental`, `size_mb`.

* `level`, `domain`, `subdomain`, `dimension` and `indicator` are parsed from
  the layer id by `data-raw/layer_dictionary.py`, which also fixes the
  catalog's quirks: `WRI_score` is the index; sense-of-place layers sit under
  `sense_of_place` with sub-domain `iconic_places` or `iconic_species`; the
  three iconic-species indicators named `*_<dimension>` get their dimension
  from the suffix.
* `label`, `short_label`, `description` and `source` were written from the
  public WRI documentation: the `wri-public` README and domain READMEs, the
  domain score-calculation scripts, and the 2024 WRI supplement (Table S12).
* `size_mb` comes from the legacy `metadata.csv`. The 82 files total about
  31.7 GB.
* `experimental` is `TRUE` only for
  `infrastructure_resistance_wildland_urban_interface_test`, a test layer
  that leaked into the hosted collection. firex hides it by default.

**The descriptions and sources have not yet been reviewed by the WRI data
team.** They are summaries for orientation, not the authoritative
methodology. Please send corrections to the maintainer or open an issue.

Rebuild with `python3 -I data-raw/layer_dictionary.py <package-root>`.

## `wri_benchmarks.csv`

The West-wide distribution of every layer, used for "compared with the West"
in profiles, relative maps and plots. Columns: `id`, `n` (cells sampled with
data), `mean`, `sd`, `min`, `q10`, `q25`, `median`, `q75`, `q90`, `max`,
`native_valid_rel` (the layer's native coverage relative to `WRI_score` in
the sampled blocks).

**Method.**

1. Pick native 512 × 512 blocks that are at least 80% covered by `WRI_score`
   at the coarsest overview.
2. Draw a seeded random sample of 48 of them (seed `20261209`), about 12.6
   million cells.
3. Read the native 90 m values of every layer in those blocks over HTTP.
4. Clamp values to the layer's valid range (0–100 for `WRI_score` and
   `*_domain_score`, 0–1 otherwise) and summarize.

The overviews are not used, because many of them are NaN-eroded (see below).
Because the sample is clustered in blocks, the statistics are estimates.
They describe the typical West well, but extreme quantiles are approximate.

## `overview_health.csv`

Columns: `id`, `factor` (overview decimation: 16, 32, 64 or 128), `res_m`
(cell size in metres), `valid_frac` (share of the overview's cells with data),
`rel_to_wri` (`valid_frac` divided by `WRI_score`'s at the same level), and
`rel_to_native` (`rel_to_wri` divided by the layer's native coverage relative
to `WRI_score`).

The hosted COGs' internal overviews were built with NaN-propagating
averaging, so one missing cell in a 2×2 window blanks the coarser cell. For
58 of the 82 layers, at least one measured level keeps less than 90% of the
layer's native coverage. firex treats a level as usable when
`rel_to_native >= 0.9`. Factors 2, 4 and 8 are too large to scan cheaply and
were not measured. firex treats them as usable when a coarser level of the
same layer is usable, because erosion only grows as cells get coarser.

Both CSVs are written by `python3 data-raw/layer_facts.py`, run from the
package root. It needs rasterio, numpy and network access to KNB, and was last
run on 2026-12-09 against the hosted COGs. After the data team rebuilds the
overviews with `data-raw/rebuild_cog_overviews.sh`, rerun it. Every
`rel_to_native` should then be at least 0.95, and firex will use the overviews
for every layer without code changes.
