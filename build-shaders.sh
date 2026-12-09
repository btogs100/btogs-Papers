#!/bin/sh
# Rebuild compiled shaders (needs Qt's qsb tool or pyside6-qsb). Only needed after editing shader-src/.
set -e
cd "$(dirname "$0")"
QSB=$(command -v qsb || command -v qsb6 || command -v pyside6-qsb || echo /usr/lib/qt6/bin/qsb)
mkdir -p build shaders
for f in shader-src/*.frag; do
  s=$(basename "$f" .frag)
  awk 'FNR==NR{c=c $0 "\n"; next} /\/\/#include common/{printf "%s", c; next} {print}' shader-src/common.glsl "$f" > build/$s.frag
  "$QSB" --qsbversion 64 --glsl "100 es,120,150,330" --hlsl 50 --msl 12 -o shaders/$s.frag.qsb build/$s.frag
done
echo "shaders built"
