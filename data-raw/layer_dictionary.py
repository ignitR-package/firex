"""Build inst/extdata/layer_dictionary.csv for firex 0.2.0.

Content comes from wri-public/README.md, the domain READMEs, the domain
score-calculation scripts, and the 2024 WRI supplement (Table S12). Sizes come
from the legacy inst/extdata/metadata.csv.
Run: python -I make_dictionary.py <pkg_root>
"""
import csv, glob, json, os, sys

PKG = sys.argv[1]
ITEMS = sorted(glob.glob(os.path.join(PKG, "inst/stac/c/wri/items/*.json")))
IDS = [json.load(open(p))["id"] for p in ITEMS]

DOMAINS = ["air_quality", "communities", "infrastructure", "livelihoods",
           "natural_habitats", "sense_of_place", "species", "water"]
DLAB = {"air_quality": "Air quality", "communities": "Communities",
        "infrastructure": "Infrastructure", "livelihoods": "Livelihoods",
        "natural_habitats": "Natural habitats", "sense_of_place": "Sense of place",
        "species": "Species", "water": "Water"}
SLAB = {"iconic_places": "Iconic places", "iconic_species": "Iconic species"}
DIMS = ["status", "resistance", "recovery", "resilience"]
DIMLAB = {"status": "status", "resistance": "resistance", "recovery": "recovery",
          "resilience": "resilience", "domain_score": "domain score"}
QUIRK_DIM = {"area_recovery": ("recovery", "area"),
             "traits_recovery": ("recovery", "traits"),
             "traits_resistance": ("resistance", "traits")}


def parse(i):
    if i == "WRI_score":
        return dict(level="index", domain="", subdomain="", dimension="", indicator="")
    dom = next(d for d in sorted(DOMAINS, key=len, reverse=True) if i.startswith(d + "_"))
    rest = i[len(dom) + 1:]
    sub = ""
    if dom == "sense_of_place":
        sub = next(s for s in SLAB if rest.startswith(s + "_"))
        rest = rest[len(sub) + 1:]
    if rest == "domain_score":
        return dict(level="domain", domain=dom, subdomain=sub, dimension="domain_score", indicator="")
    if rest in DIMS:
        return dict(level="dimension", domain=dom, subdomain=sub, dimension=rest, indicator="")
    if rest in QUIRK_DIM:
        d, ind = QUIRK_DIM[rest]
        return dict(level="indicator", domain=dom, subdomain=sub, dimension=d, indicator=ind)
    first, _, tail = rest.partition("_")
    assert first in DIMS, i
    return dict(level="indicator", domain=dom, subdomain=sub, dimension=first, indicator=tail)


# ---------------------------------------------------------------------------
# Indicators: id -> (title, short_label, description, source)
# ---------------------------------------------------------------------------
CENSUS = "US Census Bureau American Community Survey (ACS); Statistics Canada Census of Population"
IND = {
    # Air quality -------------------------------------------------------------
    "air_quality_status_aqi_100": (
        "days with AQI above 100", "Days AQI > 100",
        "Number of days in 2024 when the air quality index (AQI) exceeded 100 (unhealthy for sensitive groups), "
        "interpolated between monitoring stations. Scored 0-1 so that fewer bad-air days gives a higher score.",
        "EPA Air Quality System / AirNow daily AQI (US) and Environment and Climate Change Canada monitoring "
        "stations; interpolated to 90 m with inverse distance weighting"),
    "air_quality_status_aqi_300": (
        "days with AQI above 300", "Days AQI > 300",
        "Number of days in 2024 when the air quality index (AQI) exceeded 300 (hazardous), interpolated between "
        "monitoring stations. Scored 0-1 so that fewer hazardous days gives a higher score.",
        "EPA Air Quality System / AirNow daily AQI (US) and Environment and Climate Change Canada monitoring "
        "stations; interpolated to 90 m with inverse distance weighting"),
    "air_quality_resistance_asthma": (
        "adult asthma prevalence", "Asthma prevalence",
        "Share of adults with asthma, a group especially harmed by wildfire smoke. Scored 0-1 so that lower "
        "prevalence gives a higher score.",
        "CDC PLACES / Behavioral Risk Factor Surveillance System (BRFSS) county estimates (US); Statistics Canada "
        "health region estimates (Canada)"),
    "air_quality_resistance_copd": (
        "adult COPD prevalence", "COPD prevalence",
        "Share of adults with chronic obstructive pulmonary disease (COPD), a group especially harmed by wildfire "
        "smoke. Scored 0-1 so that lower prevalence gives a higher score.",
        "CDC PLACES / Behavioral Risk Factor Surveillance System (BRFSS) county estimates (US); Statistics Canada "
        "health region estimates (Canada)"),
    "air_quality_resistance_hospital_density": (
        "hospital access", "Hospital access",
        "Access to acute care, measured as the kernel density of hospital locations. Higher density (better "
        "access) gives a higher score.",
        "HIFLD hospital locations (US); HealthLinkBC (British Columbia); Geomatics Yukon"),
    "air_quality_resistance_vulnerable_populations": (
        "smoke-sensitive age groups", "Vulnerable populations",
        "Share of residents in the age groups most sensitive to smoke (over 65 and under 18). Scored 0-1 so that "
        "a lower share gives a higher score.",
        CENSUS),
    "air_quality_resistance_vulnerable_workers": (
        "outdoor and farm workers", "Vulnerable workers",
        "Density of workers in outdoor occupations with high smoke exposure, especially agricultural and H-2A "
        "visa workers. Scored 0-1 so that fewer exposed workers gives a higher score.",
        "BLS Quarterly Census of Employment and Wages (NAICS), US ACS, National Center for Farmworker Health "
        "(NCFH) / H-2A data; Statistics Canada"),
    # Communities -------------------------------------------------------------
    "communities_resistance_age_65_plus": (
        "residents aged 65 and over", "Residents 65+",
        "Share of residents aged 65 or older, who face more difficulty preparing for and evacuating from fire. "
        "Scored 0-1 so that a lower share gives a higher score.",
        CENSUS),
    "communities_resistance_disability": (
        "residents with a disability", "Disability",
        "Share of residents living with a disability. Scored 0-1 so that a lower share gives a higher score.",
        CENSUS),
    "communities_resistance_no_vehicle": (
        "households without a vehicle", "No-vehicle households",
        "Share of households without access to a vehicle, which makes evacuation harder. Scored 0-1 so that a "
        "lower share gives a higher score.",
        "US Census Bureau American Community Survey (ACS) 2019-2023; Statistics Canada Census where available"),
    "communities_resistance_cwpps": (
        "Community Wildfire Protection Plans", "CWPP coverage",
        "Whether the area is covered by at least one Community Wildfire Protection Plan (CWPP): 1 if covered, "
        "0 if not.",
        "CWPP Data Portal and Library (contiguous US); Alaska plans compiled by the WRI team from multiple sources"),
    "communities_resistance_firewise_communities": (
        "Firewise USA sites", "Firewise sites",
        "Whether the area contains at least one recognised Firewise USA site: 1 if yes, 0 if not.",
        "NFPA Firewise USA site registry"),
    "communities_resistance_volunteer_fire_stations": (
        "volunteer fire stations", "Volunteer fire stations",
        "Volunteer fire stations per person (kernel density of station locations). More stations per capita "
        "gives a higher score.",
        "US Fire Administration (USFA) fire department registry; BC Government and Yukon fire station locations"),
    "communities_resistance_egress": (
        "evacuation routes (egress)", "Egress (communities)",
        "Number of road exits out of each community, a measure of evacuation capacity. More exits gives a "
        "higher score. Shared with the infrastructure domain.",
        "OpenStreetMap road networks (via OSMnx) for US Census designated places and Canadian communities"),
    "communities_recovery_income": (
        "income and poverty", "Income and poverty",
        "Combines the poverty rate (lower is better) and the share of households earning over $200k (higher is "
        "better), both rescaled across the region, as a measure of the means to rebuild.",
        "US Census Bureau ACS 2019-2023; Statistics Canada (Census 2021 and 2022 poverty data)"),
    "communities_recovery_incorporation": (
        "municipal incorporation", "Incorporation",
        "Whether the community is an incorporated municipality, a proxy for local governance capacity to lead "
        "recovery: 1 if incorporated, 0 if not.",
        "US Census TIGER/Line places; Statistics Canada census subdivision types"),
    "communities_recovery_owners": (
        "home ownership", "Home ownership",
        "Share of homes that are owner-occupied, a proxy for the financial capacity to rebuild. Higher ownership "
        "gives a higher score.",
        CENSUS),
    # Infrastructure ----------------------------------------------------------
    "infrastructure_resistance_building_codes": (
        "wildfire building codes", "Building codes",
        "How completely the state or province has adopted wildland-urban interface building codes (scored "
        "against International WUI Code sections). More comprehensive codes give a higher score.",
        "State and provincial building code adoption records compiled for the WRI"),
    "infrastructure_resistance_d_space": (
        "defensible space", "Defensible space",
        "Tree cover within 10 m of buildings, a direct proxy for how easily structures ignite. Less vegetation "
        "next to structures gives a higher score.",
        "Microsoft Building Footprints; ESRI 10 m land cover"),
    "infrastructure_resistance_egress": (
        "evacuation routes (egress)", "Egress (infrastructure)",
        "Number of road exits out of each community, modelled from road network graphs, as a measure of "
        "evacuation capacity. More exits gives a higher score.",
        "OpenStreetMap road networks (via OSMnx); US Census TIGER designated places; Canadian designated places"),
    "infrastructure_resistance_fire_resource_density": (
        "fire resource density", "Fire resources",
        "Kernel density of fire stations and air tanker bases. Closer, denser firefighting resources give a "
        "higher score.",
        "HIFLD fire stations (US); GeoBC and Yukon government fire resource locations"),
    "infrastructure_resistance_wildland_urban_interface": (
        "wildland-urban interface", "Wildland-urban interface",
        "Wildland-urban interface (WUI) class: outside the WUI scores 1, interface 0.5 and intermix 0, so "
        "less exposure gives a higher score.",
        "SILVIS Lab / USFS wildland-urban interface maps (Schug et al. 2023, Nature)"),
    "infrastructure_resistance_wildland_urban_interface_test": (
        "wildland-urban interface (test copy)", "WUI (test layer)",
        "A test version of the wildland-urban interface indicator that was published by mistake. It is not part "
        "of the index; use infrastructure_resistance_wildland_urban_interface instead.",
        "Unknown: leftover test output, not documented in the WRI methods"),
    # Livelihoods -------------------------------------------------------------
    "livelihoods_status_median_income": (
        "median household income", "Median income",
        "Median household income, rescaled across the region so the highest income scores 1 and the lowest 0.",
        CENSUS),
    "livelihoods_status_unemployment": (
        "unemployment rate", "Unemployment",
        "Unemployment rate scored against policy thresholds: 4% or less scores 1 and 10% or more scores 0.",
        CENSUS),
    "livelihoods_status_housing_burden": (
        "housing cost burden", "Housing cost burden",
        "Share of households spending 30% or more of income on housing. Scored 0-1 so that a lower burden gives "
        "a higher score.",
        CENSUS),
    "livelihoods_resistance_job_vulnerability": (
        "jobs vulnerable to fire", "Fire-vulnerable jobs",
        "Share of jobs in industries likely to be disrupted by wildfire (NAICS codes listed in the WRI "
        "supplement). Fewer vulnerable jobs gives a higher score.",
        "BLS Quarterly Census of Employment and Wages (QCEW); Statistics Canada"),
    "livelihoods_recovery_diversity_of_jobs": (
        "diversity of jobs", "Job diversity",
        "Shannon diversity of employment across industries (NAICS codes). A more diverse local economy recovers "
        "faster and scores higher.",
        "BLS Quarterly Census of Employment and Wages (QCEW) / US Census industry data; Statistics Canada"),
    # Sense of place: iconic places --------------------------------------------
    "sense_of_place_iconic_places_status_presence": (
        "presence of iconic places", "Iconic place presence",
        "Where iconic places are: national and provincial parks and nationally significant historic structures, "
        "weighted by designation type.",
        "NPS park boundaries and National Register of Historic Places; Parks Canada; BC Heritage Branch; "
        "Geomatics Yukon"),
    "sense_of_place_iconic_places_resistance_wui": (
        "wildland-urban interface at iconic structures", "WUI (iconic places)",
        "Wildland-urban interface class at iconic structures. Being outside the WUI gives a higher score.",
        "SILVIS Lab / USFS wildland-urban interface maps (Schug et al. 2023); National Register of Historic Places"),
    "sense_of_place_iconic_places_resistance_egress": (
        "evacuation routes at iconic structures", "Egress (iconic places)",
        "Egress (road exit) score of the communities around iconic structures, taken from the infrastructure "
        "domain. More exits gives a higher score.",
        "OpenStreetMap road networks (via the infrastructure egress indicator); National Register of Historic "
        "Places"),
    "sense_of_place_iconic_places_resistance_fire_resource_density": (
        "fire resources near iconic structures", "Fire resources (iconic)",
        "Density of firefighting resources around iconic structures, taken from the infrastructure domain. "
        "Denser resources give a higher score.",
        "HIFLD fire stations (US); GeoBC and Yukon government locations; National Register of Historic Places"),
    "sense_of_place_iconic_places_resistance_structures": (
        "resistance of iconic structures", "Iconic structures",
        "Combined resistance of historic structures, built from their wildland-urban interface, egress and fire "
        "resource scores.",
        "Derived from the iconic places WUI, egress and fire resource indicators"),
    "sense_of_place_iconic_places_resistance_national_parks": (
        "resistance of parks", "Park resistance",
        "Resistance of national and provincial park lands, taken from the natural habitats resistance score "
        "inside park boundaries.",
        "NPS and Parks Canada park boundaries; WRI natural habitats domain"),
    "sense_of_place_iconic_places_recovery_degree_of_protection": (
        "degree of protection", "Degree of protection",
        "Level of formal recognition: places of national significance score 1 and places of regional "
        "significance 0, reflecting the support available to restore them.",
        "NPS National Register of Historic Places; BC Heritage Branch; Geomatics Yukon; NPS and Parks Canada "
        "boundaries"),
    "sense_of_place_iconic_places_recovery_national_parks": (
        "recovery of parks", "Park recovery",
        "Recovery potential of national and provincial park lands, taken from the natural habitats recovery "
        "score inside park boundaries.",
        "NPS and Parks Canada park boundaries; WRI natural habitats domain"),
    # Sense of place: iconic species -------------------------------------------
    "sense_of_place_iconic_species_status_75_extinction_rescaled": (
        "conservation status of iconic species", "Conservation status (iconic)",
        "Extinction risk of the culturally iconic species whose ranges include the cell, from NatureServe "
        "conservation ranks, rescaled 0-1 so that lower risk gives a higher score.",
        "NatureServe global conservation ranks (G-ranks) via the NatureServe API; ranges from GBIF occurrences "
        "and HydroBASINS (fish)"),
    "sense_of_place_iconic_species_traits_resistance": (
        "resistance traits of iconic species", "Resistance traits (iconic)",
        "Average fire-resistance traits of the iconic species present (for example bark thickness for trees). "
        "Higher trait scores mean species better withstand fire.",
        "Trait compilation for the WRI (TRY, BIEN, BBBdb, AmphiBIO, FishBase, with taxonomic gap-filling)"),
    "sense_of_place_iconic_species_traits_recovery": (
        "recovery traits of iconic species", "Recovery traits (iconic)",
        "Average fire-recovery traits of the iconic species present (for example resprouting, serotiny, seed "
        "dispersal). Higher trait scores mean species bounce back faster.",
        "Trait compilation for the WRI (TRY, BIEN, BBBdb, Lamont et al. 2020, AmphiBIO, FishBase)"),
    "sense_of_place_iconic_species_area_recovery": (
        "range size of iconic species", "Range size (iconic)",
        "Range size of the iconic species present, rescaled across species so the largest ranges score 1. Larger "
        "ranges make recovery after fire more likely.",
        "GBIF occurrences (concave-hull ranges), HydroBASINS (fish), Map of Life, IUCN ranges and Little's Atlas "
        "of United States Trees"),
    # Species -----------------------------------------------------------------
    "species_resistance_traits": (
        "resistance traits", "Resistance traits",
        "Average fire-resistance traits of all mapped vertebrate and plant species whose ranges include the "
        "cell. Higher scores mean the local species pool better withstands fire.",
        "IUCN Red List and BirdLife International ranges; AVONET; WRI trait compilation (TRY, BIEN, AmphiBIO, "
        "FishBase)"),
    "species_recovery_traits": (
        "recovery traits", "Recovery traits",
        "Average fire-recovery traits of all mapped species whose ranges include the cell. Higher scores mean "
        "the local species pool recovers faster.",
        "IUCN Red List and BirdLife International ranges; WRI trait compilation"),
    "species_recovery_range_area": (
        "range size", "Range size",
        "Range size of the species present, rescaled across species so the largest ranges score 1. Species "
        "with larger ranges are more likely to recover after fire.",
        "IUCN Red List and BirdLife International range maps"),
    # Water -------------------------------------------------------------------
    "water_status_surface_water_quantity": (
        "streamflow quantity", "Streamflow quantity",
        "Recent streamflow compared with the 30-year (1991-2020) record at gauges, assigned to HydroBASINS "
        "level-8 watersheds. Flow closer to the historical normal gives a higher score.",
        "USGS National Water Information System (NWIS); Water Survey of Canada hydrometric data; HydroBASINS"),
    "water_status_surface_water_timing": (
        "streamflow timing", "Streamflow timing",
        "Stability of the monthly streamflow regime compared with the 30-year (1991-2020) record, by HydroBASINS "
        "level-8 watershed. A more stable, predictable regime gives a higher score.",
        "USGS National Water Information System (NWIS); Water Survey of Canada hydrometric data; HydroBASINS"),
    "water_resistance_drought_plans": (
        "drought plans", "Drought plans",
        "Quality of the state or provincial drought preparedness plan. More comprehensive plans give a higher "
        "score.",
        "Jedd and Smith (2022) water-related hazard planning scores (US); same method applied to BC and Yukon "
        "for the WRI"),
    "water_resistance_water_treatment": (
        "drinking water systems", "Drinking water systems",
        "Reliability of community drinking water systems by county, combining the number of systems and their "
        "Safe Drinking Water Act violations. More, cleaner systems give a higher score.",
        "EPA Safe Drinking Water Information System (SDWIS)"),
}

# ---------------------------------------------------------------------------
# Aggregates
# ---------------------------------------------------------------------------
NO_RECOVERY = {"air_quality", "water"}
MASKED_STATUS = {"communities", "infrastructure"}

AGG_SOURCE = {
    "air_quality": "EPA / ECCC AQI monitoring, CDC PLACES / BRFSS, US Census ACS, Statistics Canada, NCFH and HIFLD",
    "communities": "US Census ACS, Statistics Canada, USFA, NFPA Firewise USA, CWPP Data Portal, OpenStreetMap and "
                   "the Global Human Settlement Layer",
    "infrastructure": "OpenStreetMap, Microsoft Building Footprints, ESRI land cover, SILVIS WUI, HIFLD, building "
                      "code records, US Census ACS, Statistics Canada and the Global Human Settlement Layer",
    "livelihoods": "US Census ACS, BLS QCEW and Statistics Canada",
    "natural_habitats": "CEC North America Protected Areas, NLCD / CCRS historical land cover, ESRI 10 m land cover "
                        "2024, NASA MODIS NDVI and NPP (AppEEARS), TerraClimate, USFS TreeMap 2016, SCANFI and the WRI "
                        "trait compilation; rescaled within EPA Level III ecoregions",
    "iconic_places": "NPS, Parks Canada, National Register of Historic Places, BC Heritage Branch, Geomatics Yukon, "
                     "SILVIS WUI, OpenStreetMap and HIFLD",
    "iconic_species": "NatureServe, GBIF, HydroBASINS, Map of Life and the WRI trait compilation",
    "species": "IUCN Red List, BirdLife International, AVONET and the WRI trait compilation",
    "water": "USGS NWIS, Water Survey of Canada, HydroBASINS, Jedd and Smith (2022) drought plan scores and EPA SDWIS",
}

STATUS_DESC = {
    "air_quality": "Air quality status: the mean of the two smoke-day indicators (days with AQI above 100 and above "
                   "300 in 2024). Higher means fewer bad-air days.",
    "infrastructure": "Where people and structures are, from the Global Human Settlement Layer. Infrastructure "
                      "status is not scored; this layer marks the settled area in which the domain is evaluated.",
    "livelihoods": "Livelihoods status: the mean of median household income, unemployment and housing cost burden "
                   "indicators. Higher means stronger household finances.",
    "natural_habitats": "Natural habitat status: how much natural land cover remains compared with a historical "
                        "baseline, combined with the share of land under formal protection. Higher is better.",
    "iconic_species": "Iconic species status: the conservation-status indicator of the iconic species present "
                      "(NatureServe ranks). Higher means lower extinction risk.",
    "species": "Species status: extinction risk of all mapped vertebrate and plant species in the cell, weighted "
               "by IUCN Red List category. Higher means lower risk.",
    "water": "Water status: the mean of streamflow quantity and timing compared with 30-year records. Higher means "
             "flows closer to normal and more stable.",
}

RESIST_DESC = {
    "air_quality": "Air quality resistance: the mean of five indicators of how well people withstand smoke "
                   "(asthma and COPD prevalence, sensitive age groups, outdoor workers and hospital access).",
    "communities": "Communities resistance: the mean of preparedness (CWPPs, Firewise sites, volunteer fire "
                   "stations, egress) and social vulnerability (age 65+, disability, vehicle access) indicators.",
    "infrastructure": "Infrastructure resistance: the mean of building codes, defensible space, egress, fire "
                      "resource density and wildland-urban interface indicators, within settled areas.",
    "livelihoods": "Livelihoods resistance: based on the share of jobs in fire-vulnerable industries. Higher means "
                   "fewer jobs at risk.",
    "natural_habitats": "Natural habitat resistance: how well vegetation withstands fire, from stand density, NDVI "
                        "heterogeneity, vapor pressure deficit (drought stress) and fire-resistance tree traits.",
    "iconic_places": "Iconic places resistance: the mean of park resistance and the wildland-urban interface, "
                     "egress and fire resource scores of iconic structures.",
    "iconic_species": "Iconic species resistance: the fire-resistance traits of the iconic species present.",
    "species": "Species resistance: the fire-resistance traits of all mapped species present.",
    "water": "Water resistance: the mean of drought plan quality and drinking water system reliability.",
}

RESIL_EXTRA = {
    "air_quality": "Air quality has no recovery dimension, so resilience equals resistance.",
    "water": "Water has no recovery dimension in the 2024 snapshot, so resilience equals resistance.",
    "communities": "Recovery comes from home ownership, income and poverty, and municipal incorporation.",
    "infrastructure": "Recovery comes from home ownership, median income and municipal incorporation.",
    "livelihoods": "Recovery comes from the diversity of local jobs.",
    "natural_habitats": "Recovery comes from recovery tree traits, stand diversity, precipitation relative to "
                        "normal and net primary productivity.",
    "iconic_places": "Recovery comes from the degree of protection and park recovery.",
    "iconic_species": "Recovery is the mean of recovery traits and range size of the iconic species present.",
    "species": "Recovery is the mean of recovery traits and range size of the species present.",
}

DOMAIN_EXTRA = {
    "air_quality": "Air quality has no recovery dimension, so resilience equals resistance.",
    "water": "Water has no recovery dimension, so resilience equals resistance.",
    "communities": "Communities status is only the populated-area mask (Global Human Settlement Layer), so the "
                   "score is resilience x 100 inside populated areas.",
    "infrastructure": "Infrastructure status is only the settled-area mask (Global Human Settlement Layer), so the "
                      "score is resilience x 100 inside settled areas.",
    "natural_habitats": "Indicators are rescaled within EPA Level III ecoregions and the domain covers natural areas.",
    "iconic_places": "In the WRI, sense of place is the mean of the iconic places and iconic species scores.",
    "iconic_species": "In the WRI, sense of place is the mean of the iconic places and iconic species scores.",
}


def key(p):
    return p["subdomain"] or p["domain"]


def owner_label(p):
    if p["subdomain"]:
        return "Sense of place: " + SLAB[p["subdomain"]].lower()
    return DLAB[p["domain"]]


def short_owner(p):
    return SLAB[p["subdomain"]] if p["subdomain"] else DLAB[p["domain"]]


def size_mb(raw):
    raw = raw.strip()
    if raw.upper().endswith("K"):
        return round(float(raw[:-1]) * 1000, 2)
    return round(float(raw), 2)


sizes = {}
with open(os.path.join(PKG, "inst/extdata/metadata.csv")) as fh:
    for r in csv.DictReader(fh):
        sizes[r["filename"][:-4]] = size_mb(r["file_size_mb"])

# Measured COG sizes on KNB (HEAD Content-Length, MB = 1e6 bytes). The legacy
# metadata.csv sizes describe the pre-COG files and overstate most layers.
import urllib.request, concurrent.futures as cf


def remote_mb(i):
    req = urllib.request.Request(
        "https://knb.ecoinformatics.org/data/wri-data-processing/cogs/%s.tif" % i,
        method="HEAD", headers={"User-Agent": "firex-build"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return i, round(int(resp.headers["Content-Length"]) / 1e6, 1)
    except Exception:
        return i, None


with cf.ThreadPoolExecutor(8) as ex:
    for i, mb in ex.map(remote_mb, IDS):
        if mb is not None:
            sizes[i] = mb
        else:
            print("WARNING: HEAD failed, using legacy size for", i)

rows = []
for i in IDS:
    p = parse(i)
    k = key(p) if p["level"] != "index" else None
    if p["level"] == "index":
        label, short = "Wildfire Resilience Index score", "WRI score"
        desc = ("The headline Wildfire Resilience Index, 0-100: the unweighted mean of the eight domain scores, "
                "with sense of place first averaged from its iconic places and iconic species scores. Higher means "
                "more resilient to wildfire.")
        src = "Derived from the eight WRI domain scores (NCEAS Wildfire Resilience Index, 2024 snapshot)"
        units = "score 0–100"
    elif p["level"] == "domain":
        label = owner_label(p) + " — domain score"
        short = short_owner(p)
        what = ("Iconic places sub-domain" if p["subdomain"] == "iconic_places" else
                "Iconic species sub-domain" if p["subdomain"] == "iconic_species" else
                DLAB[p["domain"]] + " domain")
        desc = (what + " score, 0-100: the mean of status and resilience, times 100. Higher means more resilient. "
                + DOMAIN_EXTRA.get(k, "")).strip()
        src = "Derived from the " + owner_label(p).lower() + " status and resilience layers (" + AGG_SOURCE[k] + ")"
        units = "score 0–100"
    elif p["level"] == "dimension":
        d = p["dimension"]
        label = owner_label(p) + " — " + DIMLAB[d]
        short = short_owner(p) + " " + DIMLAB[d]
        if d == "status":
            desc = STATUS_DESC[k]
        elif d == "resistance":
            desc = RESIST_DESC[k]
        elif d == "resilience":
            desc = ("Resilience, 0-1: 1 - (1 - resistance) x (1 - recovery), so strength in either resistance or "
                    "recovery confers resilience; where only one is available it is used alone. "
                    + RESIL_EXTRA[k])
        else:
            raise ValueError(i)
        desc = desc.replace("x 100", "× 100")
        src = "Derived from the " + owner_label(p).lower() + " indicators (" + AGG_SOURCE[k] + ")"
        if i == "infrastructure_status":
            src = "Global Human Settlement Layer (built-up / settlement presence)"
        units = "indicator 0–1"
    else:
        title, short, desc, src = IND[i]
        label = owner_label(p) + " — " + DIMLAB[p["dimension"]] + ": " + title
        units = "indicator 0–1"
    desc = desc.replace(" 0-1", " 0–1").replace(" 0-100", " 0–100").replace("1991-2020", "1991–2020")
    desc = desc.replace("resilience x 100", "resilience × 100").replace(") x (", ") × (")
    desc = desc.replace("1 - (1 - resistance)", "1 − (1 − resistance)").replace("(1 - recovery)", "(1 − recovery)")
    src = src.replace("2019-2023", "2019–2023")
    assert len(short) <= 28, (i, short, len(short))
    rows.append(dict(id=i, label=label, short_label=short, level=p["level"], domain=p["domain"],
                     subdomain=p["subdomain"], dimension=p["dimension"], indicator=p["indicator"],
                     description=desc, source=src, units=units, higher_is_better="TRUE",
                     experimental="TRUE" if i.endswith("_test") else "FALSE", size_mb=sizes[i]))

assert len(rows) == 82 and len({r["id"] for r in rows}) == 82
missing = [i for i in IND if i not in IDS]
assert not missing, missing
out = os.path.join(PKG, "inst/extdata/layer_dictionary.csv")
with open(out, "w", newline="", encoding="utf-8") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()), quoting=csv.QUOTE_MINIMAL, lineterminator="\n")
    w.writeheader()
    for r in rows:
        w.writerow(r)
print("wrote", out, len(rows))
