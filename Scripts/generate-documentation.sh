#!/bin/sh
# Builds one DocC archive per module and merges them into a single archive.
#
# Usage: Scripts/generate-documentation.sh [output-archive-path]

set -eu

cd "$(dirname "$0")/.."

archives=".build/plugins/Swift-DocC/outputs"
output="${1:-.build/documentation/Forma.doccarchive}"

swift package generate-documentation \
    --target FormaCore \
    --target FormaJSON \
    --target FormaMacros \
    --target Forma

mkdir -p "$(dirname "$output")"
rm -rf "$output"
xcrun docc merge \
    "$archives/Forma.doccarchive" \
    "$archives/FormaCore.doccarchive" \
    "$archives/FormaJSON.doccarchive" \
    "$archives/FormaMacros.doccarchive" \
    --synthesized-landing-page-name Forma \
    --output-path "$output"

echo "Documentation archive: $output"
