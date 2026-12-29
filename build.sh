#!/bin/bash
# Builds everything for the ZX Spectrum Next and packs it into aoc26.zip.
# Needs pasta80 (or set PASTA80=/path/to/pasta80), python3 and zip.
# Only files named here get into the ZIP, so no puzzle inputs.

set -euo pipefail
cd "$(dirname "$0")"

PASTA80=${PASTA80:-pasta80}
ZIP=$PWD/aoc26.zip
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
OUT=$TMP/aoc26
mkdir "$OUT"

build() {
  local name=$1; shift
  echo "$name"
  rm -rf "$name.run"
  if ! "$PASTA80" --next --dir --start 24576 "$@" "$name.pas" > "$TMP/log" 2>&1 ||
     [ ! -s "$name.run/bin" ] || [ ! -s "$name.run/run.bas" ]; then
    cat "$TMP/log"
    echo "Building $name failed."
    exit 1
  fi
  mkdir "$OUT/$name.run"
  cp "$name.run/bin" "$name.run/run.bas" "$OUT/$name.run/"
}

for day in 01 02 03 04 05 06 07 08 09 10p1 11 12; do
  build "day$day"
done
build day10p2 --end '$DFFF'    # keeps $E000-$FFFF free for paging
build movie
build carols

echo "music"
python3 music.py --reg "$OUT" > /dev/null

cp README.txt credits.txt intro.scr intro.l2 day07.py setup.bas "$OUT/"

cp LICENSE "$OUT/LICENSE.txt"

rm -f "$ZIP"
(cd "$TMP" && zip -qrX "$ZIP" aoc26)
echo
ls -lh "$ZIP"
