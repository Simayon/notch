#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname -- "$0")/.."

qt_runner=${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}
qt_compiler=${QMLCACHEGEN:-/usr/lib/qt6/qmlcachegen}

node --test --test-isolation=none test/*.test.mjs
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$qt_runner" -import "$PWD/test/imports" -input test/qml

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
for source in ./*.qml; do
  "$qt_compiler" --only-bytecode --resource-path "/${source#./}" -o "$scratch/${source#./}c" "$source"
done
for script in scripts/*.sh; do
  bash -n "$script"
done

if command -v omarchy >/dev/null; then
  omarchy plugin validate "$PWD"
fi
