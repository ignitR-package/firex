#!/usr/bin/env bash
# Rebuild the WRI COGs with NaN-aware overviews (for the data team, on Aurora).
#
# Why: the hosted COGs' internal overviews were built with NaN-propagating
# averaging — one NaN in a 2x2 window poisons the parent cell — so for about
# half of the 82 layers coverage erodes at every level (e.g.
# communities_domain_score: 74% valid at 90 m, 7% at 1.4 km, 0% at >= 5.8 km).
# Whole-West previews of those layers are therefore blank or speckled unless a
# client downloads the full-resolution file. See inst/extdata/overview_health.csv.
#
# Fix: re-encode each COG, declaring NaN as nodata so GDAL's AVERAGE
# resampling skips it, and regenerate the overviews from scratch. Values at
# native resolution are copied bit-for-bit (no resampling of level 0).
#
# Usage:  data-raw/rebuild_cog_overviews.sh <input_dir> <output_dir>
# Then spot-check with:  python3 data-raw/layer_facts.py  (after pointing the
# STAC hrefs at the new files) — rel_to_native should be >= 0.95 everywhere.
# Upload the output files to KNB under the same names to replace the old ones.
set -euo pipefail
IN="${1:?input dir with the 82 .tif COGs}"
OUT="${2:?output dir}"
mkdir -p "$OUT"
export GDAL_CACHEMAX=4096
for f in "$IN"/*.tif; do
  name=$(basename "$f")
  echo "== $name"
  gdal_translate "$f" "$OUT/$name" \
    -of COG -a_nodata nan \
    -co COMPRESS=LZW -co PREDICTOR=YES -co BLOCKSIZE=512 \
    -co RESAMPLING=AVERAGE -co OVERVIEWS=IGNORE_EXISTING \
    -co NUM_THREADS=ALL_CPUS -co BIGTIFF=IF_SAFER -co STATISTICS=YES
done
echo "done: $(ls "$OUT"/*.tif | wc -l) files in $OUT"
