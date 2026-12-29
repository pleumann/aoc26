#!/bin/bash
# Builds everything for the ZX Spectrum Next and packs it into aoc26.zip.
# Needs pasta80 (or set PASTA80=/path/to/pasta80), python3 and zip.
# Puzzle inputs in the folder "inputs" (day01.txt to day12.txt) are included.
# Use ./build.sh --release to leave them out, they must not be published.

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
python3 music.py --reg "$OUT/carols.run" > /dev/null

cp credits.txt intro.scr intro.l2 "$OUT/movie.run/"

# Sends the solver for day 7 to the Pi Zero
mkdir "$OUT/setup.run"
cp setup.bas "$OUT/setup.run/run.bas"
cp gauss.py "$OUT/setup.run/"

cp README.txt "$OUT/"
cp LICENSE "$OUT/LICENSE.txt"

INPUTS=
if [ "${1:-}" != "--release" ]; then
  for day in 01 02 03 04 05 06 07 08 09 10 11 12; do
    if [ -f "inputs/day$day.txt" ]; then
      for dir in "$OUT/day$day"*.run; do cp "inputs/day$day.txt" "$dir/"; done
      INPUTS="$INPUTS $day"
    fi
  done
fi

rm -f "$ZIP"
(cd "$TMP" && zip -qrX "$ZIP" aoc26)
echo
ls -lh "$ZIP"
if [ -n "$INPUTS" ]; then
  echo "Contains your inputs for day$INPUTS, so please do not publish it."
fi
