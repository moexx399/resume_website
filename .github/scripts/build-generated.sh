#!/usr/bin/env bash
# Build the PDF resume and the link preview image from the page, with Chrome.
# Usage: build-generated.sh OUTPUT_DIR
set -euo pipefail

out=$(realpath "$1")
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

port=8931
python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 &
server=$!
trap 'kill "$server"' EXIT
curl -sS --retry 10 --retry-connrefused --retry-delay 1 -o /dev/null "http://127.0.0.1:$port/"

chrome() { "${CHROME:-google-chrome}" --headless=new --no-sandbox --disable-gpu --hide-scrollbars "$@"; }

chrome --no-pdf-header-footer --print-to-pdf="$out/Brandon-Moe-Resume.pdf" "http://127.0.0.1:$port/index.html"
chrome --window-size=1200,630 --screenshot="$out/og.png" "http://127.0.0.1:$port/.github/og-image.html"
