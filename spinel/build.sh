#!/bin/sh
# build.sh - compiles altospin, bench and autotype (../autotype.rb) with Spinel
#   SPINEL=~/spinel/spinel sh build.sh    (default ../../spinel/spinel)
set -e
cd "$(dirname "$0")"
SPINEL=${SPINEL:-../../spinel/spinel}
"$SPINEL" altospin.rb -o altospin 2>&1 | grep -v -i "udis" || true
"$SPINEL" bench.rb -o bench 2>&1 | grep -v -i "udis" || true
"$SPINEL" ../autotype.rb -o autotype 2>&1 | grep -v -i "udis" || true
ls -l altospin bench autotype
