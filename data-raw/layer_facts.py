"""Measure per-layer facts that firex ships in inst/extdata/.

Produces two CSVs (run from the package root):

* inst/extdata/overview_health.csv
    id, factor, res_m, valid_frac, rel_to_wri, rel_to_native
  Valid-cell fraction of every internal COG overview (factors 2..128),
  relative to WRI_score at the same level and to the layer's own native
  coverage. KNB overviews were built with NaN-propagating averaging, so for
  many layers coverage erodes at each level; firex uses this table to avoid
  eroded overviews.

* inst/extdata/wri_benchmarks.csv
    id, n, mean, sd, min, q10, q25, median, q75, q90, max, native_valid_rel
  West-wide distribution of native (90 m) values, estimated from a fixed
  cluster sample of 512 x 512 native blocks (seeded) drawn from blocks that are
  mostly inside the study area. Values are clamped to the layer's valid range.

Method notes: Python + rasterio was used because it was available on the
build machine; the logic is simple and mirrors what terra would do.
Run:  python3 data-raw/layer_facts.py  (needs rasterio, numpy, network)
"""
import csv, glob, json, os, sys
import numpy as np
import rasterio
from rasterio.env import Env
from rasterio.windows import Window

PKG = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = sorted(glob.glob(os.path.join(PKG, "inst/stac/c/wri/items/*.json")))
N_BLOCKS = int(os.environ.get("FIREX_N_BLOCKS", "48"))
SEED = 20261209
GDAL_ENV = dict(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                GDAL_HTTP_MULTIRANGE="YES",
                GDAL_HTTP_MERGE_CONSECUTIVE_RANGES="YES",
                GDAL_HTTP_MAX_RETRY="5", GDAL_HTTP_RETRY_DELAY="2",
                VSI_CACHE="TRUE")


def hrefs():
    out = []
    for p in ITEMS:
        it = json.load(open(p))
        out.append((it["id"], it["assets"]["data"]["href"]))
    return out


def valid_range(layer_id):
    return (0.0, 100.0) if layer_id.endswith("domain_score") or layer_id == "WRI_score" else (0.0, 1.0)


def overview_fracs(href):
    fr = {}
    with rasterio.open("/vsicurl/" + href) as r:
        n_ov = len(r.overviews(1))
    for lvl in range(n_ov):
        with rasterio.open("/vsicurl/" + href, overview_level=lvl) as r:
            if r.width * r.height > 30e6:  # skip the 2x/4x levels (too big to scan)
                continue
            a = r.read(1)
            fr[2 ** (lvl + 1)] = float(np.isfinite(a).mean())
    return fr


def pick_blocks(wri_href):
    """Choose native 512-blocks whose coarse (128x) WRI coverage is >= 80%."""
    with rasterio.open("/vsicurl/" + wri_href, overview_level=6) as r:
        a = np.isfinite(r.read(1))
        f = 128
    with rasterio.open("/vsicurl/" + wri_href) as r:
        H, W = r.height, r.width
    bs = 512
    cand = []
    for by in range(H // bs):
        for bx in range(W // bs):
            y0, x0 = by * bs // f, bx * bs // f
            sub = a[y0:y0 + bs // f, x0:x0 + bs // f]
            if sub.size and sub.mean() >= 0.8:
                cand.append((by, bx))
    rng = np.random.default_rng(SEED)
    idx = rng.choice(len(cand), size=min(N_BLOCKS, len(cand)), replace=False)
    return [cand[i] for i in sorted(idx)], len(cand)


def block_values(href, blocks):
    vals = []
    n_tot = 0
    with rasterio.open("/vsicurl/" + href) as r:
        for by, bx in blocks:
            a = r.read(1, window=Window(bx * 512, by * 512, 512, 512))
            n_tot += a.size
            v = a[np.isfinite(a)]
            vals.append(v)
    v = np.concatenate(vals) if vals else np.array([])
    return v, n_tot


def main():
    layers = hrefs()
    wri_href = dict(layers)["WRI_score"]
    with Env(**GDAL_ENV):
        blocks, n_cand = pick_blocks(wri_href)
        print(f"sampling {len(blocks)} of {n_cand} candidate blocks", file=sys.stderr)
        wri_ov = overview_fracs(wri_href)
        wri_vals, wri_tot = block_values(wri_href, blocks)
        wri_native = wri_vals.size / wri_tot

        health_rows, bench_rows = [], []
        for k, (lid, href) in enumerate(layers):
            print(f"[{k+1}/{len(layers)}] {lid}", file=sys.stderr, flush=True)
            try:
                ov = overview_fracs(href) if lid != "WRI_score" else wri_ov
                v, tot = block_values(href, blocks) if lid != "WRI_score" else (wri_vals, wri_tot)
            except Exception as e:  # keep going; record the failure
                print(f"   FAILED: {e}", file=sys.stderr)
                continue
            native = v.size / tot
            lo, hi = valid_range(lid)
            v = np.clip(v, lo, hi)
            # NOTE: rel_to_native below is measured against WRI_score's own
            # overviews (wri_ov), which are NaN-eroded too, so for WRI_score it
            # is 1 at every level by construction, and every layer sharing its
            # NaN mask (species*, water*, iconic_species*) also scores ~1 and
            # is marked "usable" although it loses cells at coasts and other
            # NaN edges. When re-measuring, compare each overview level with
            # the layer's OWN native cells aggregated with na.rm (nanmean) at
            # the same factor instead. firex >= 0.2.0 only reads overviews for
            # reads over options(firex.max_read_cells) (R/get_layer.R).
            for f, frac in sorted(ov.items()):
                health_rows.append(dict(
                    id=lid, factor=f, res_m=90 * f, valid_frac=round(frac, 5),
                    rel_to_wri=round(frac / wri_ov[f], 4) if wri_ov.get(f) else "",
                    rel_to_native=round(frac / wri_ov[f] / (native / wri_native), 4)
                    if wri_ov.get(f) and native > 0 else ""))
            if v.size:
                q = np.quantile(v, [0.1, 0.25, 0.5, 0.75, 0.9])
                bench_rows.append(dict(
                    id=lid, n=int(v.size), mean=round(float(v.mean()), 5),
                    sd=round(float(v.std(ddof=1)), 5), min=round(float(v.min()), 5),
                    q10=round(float(q[0]), 5), q25=round(float(q[1]), 5),
                    median=round(float(q[2]), 5), q75=round(float(q[3]), 5),
                    q90=round(float(q[4]), 5), max=round(float(v.max()), 5),
                    native_valid_rel=round(native / wri_native, 4)))
            else:
                bench_rows.append(dict(id=lid, n=0, native_valid_rel=0))

    out = os.path.join(PKG, "inst", "extdata")
    with open(os.path.join(out, "overview_health.csv"), "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(health_rows[0].keys()))
        w.writeheader(); w.writerows(health_rows)
    keys = ["id", "n", "mean", "sd", "min", "q10", "q25", "median", "q75", "q90", "max", "native_valid_rel"]
    with open(os.path.join(out, "wri_benchmarks.csv"), "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=keys, restval="")
        w.writeheader(); w.writerows(bench_rows)
    print("done", file=sys.stderr)


if __name__ == "__main__":
    main()
