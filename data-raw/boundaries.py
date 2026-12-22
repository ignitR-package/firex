"""Build inst/extdata/wri_boundaries.gpkg — the boundaries firex bundles.

Layers (all EPSG:4326, simplified for size):
  admin1  — the 14 WRI study-area units: 12 US states (AK, AZ, CA, CO, ID, MT,
            NV, NM, OR, UT, WA, WY) + British Columbia + Yukon.
            fields: name, abbrev, country, type
  admin2  — every county / county-equivalent (incl. Alaska boroughs and
            census areas) in the 12 states.
            fields: name, namelsad, state, state_abbrev, geoid
  cities  — populated places inside the 14 units (Natural Earth), for offline
            place-name lookup. fields: name, state_abbrev, country, pop_max

Sources (public domain):
  * US Census Bureau cartographic boundary files 2023, 1:20,000,000
    (cb_2023_us_state_20m, cb_2023_us_county_20m)
  * Natural Earth 10m admin-1 states/provinces and populated places (v5.x)

The study-area membership was measured on 2026-12-09 by intersecting each
unit with valid WRI_score cells (every listed unit holds >= 2.8% of the index
area; no other state or province intersects it).

Run from the package root:
  python3 data-raw/boundaries.py <dir-with-unzipped-sources>
"""
import os, sys
import geopandas as gpd
import pandas as pd

SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.local/firex-build/boundaries")
PKG = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(PKG, "inst", "extdata", "wri_boundaries.gpkg")

US = ["AK", "AZ", "CA", "CO", "ID", "MT", "NV", "NM", "OR", "UT", "WA", "WY"]
CA_PROV = {"British Columbia": "BC", "Yukon": "YT"}

st = gpd.read_file(os.path.join(SRC, "cb_2023_us_state_20m/cb_2023_us_state_20m.shp")).to_crs(4326)
st = st[st.STUSPS.isin(US)]
us1 = gpd.GeoDataFrame(dict(name=st.NAME, abbrev=st.STUSPS, country="United States",
                            type="State"), geometry=st.geometry.values, crs=4326)

ne = gpd.read_file(os.path.join(SRC, "ne_10m_admin_1_states_provinces/ne_10m_admin_1_states_provinces.shp")).to_crs(4326)
ne = ne[(ne.adm0_a3 == "CAN") & ne.name.isin(CA_PROV.keys())]
ca1 = gpd.GeoDataFrame(dict(name=ne.name.values, abbrev=[CA_PROV[n] for n in ne.name],
                            country="Canada",
                            type=["Province" if n == "British Columbia" else "Territory" for n in ne.name]),
                       geometry=ne.geometry.values, crs=4326)
# Natural Earth 10m coastlines are far more detailed than the 20m Census files;
# simplify Canada to a comparable level (~1 km).
ca1["geometry"] = ca1.geometry.simplify(0.01, preserve_topology=True)
admin1 = pd.concat([us1, ca1], ignore_index=True).sort_values("name").reset_index(drop=True)

co = gpd.read_file(os.path.join(SRC, "cb_2023_us_county_20m/cb_2023_us_county_20m.shp")).to_crs(4326)
co = co[co.STUSPS.isin(US)]
admin2 = gpd.GeoDataFrame(dict(name=co.NAME.values, namelsad=co.NAMELSAD.values,
                               state=co.STATE_NAME.values, state_abbrev=co.STUSPS.values,
                               geoid=co.GEOID.values),
                          geometry=co.geometry.values, crs=4326)
admin2 = admin2.sort_values(["state_abbrev", "name"]).reset_index(drop=True)

pp = gpd.read_file(os.path.join(SRC, "ne_10m_populated_places_simple/ne_10m_populated_places_simple.shp")).to_crs(4326)
joined = gpd.sjoin(pp, admin1[["abbrev", "country", "geometry"]], predicate="within", how="inner")
cities = gpd.GeoDataFrame(dict(name=joined.name.values, state_abbrev=joined.abbrev.values,
                               country=joined.country.values,
                               pop_max=joined.pop_max.astype("int64").values),
                          geometry=joined.geometry.values, crs=4326)
cities = cities.sort_values(["state_abbrev", "name"]).reset_index(drop=True)

if os.path.exists(OUT):
    os.remove(OUT)
for name, gdf in [("admin1", admin1), ("admin2", admin2), ("cities", cities)]:
    gdf.to_file(OUT, layer=name, driver="GPKG")
print(f"admin1={len(admin1)} admin2={len(admin2)} cities={len(cities)} -> {OUT} "
      f"({os.path.getsize(OUT)/1e6:.2f} MB)")
