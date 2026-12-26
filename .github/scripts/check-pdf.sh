#!/usr/bin/env bash
# Check a freshly built PDF, then check that the committed one has the same text.
# Usage: check-pdf.sh BUILT_PDF COMMITTED_PDF
set -euo pipefail

fail() { echo "FAIL: $*" >&2; exit 1; }

echo "== text of the built PDF"
pdftotext -nopgbrk "$1" - | tee built.txt

pages=$(pdfinfo "$1" | awk '/^Pages:/ {print $2}')
echo "== $pages pages"
[ "$pages" -le 2 ] || fail "the PDF has $pages pages, at most 2 are allowed"

# Headings must come out in the order they have on the page.
last=0
while read -r heading; do
    line=$(grep -nxF -m1 -- "$heading" built.txt | cut -d: -f1) || fail "no line \"$heading\" in the PDF text"
    [ "$line" -gt "$last" ] || fail "\"$heading\" is out of order in the PDF text"
    last=$line
done < <(grep -oP '<h2[^>]*>\K[^<]+' index.html)
grep -qF 'brandon@brandon-moe.com' built.txt || fail "no email address in the PDF text"

[ -f "$2" ] || fail "$2 is missing: commit the one from this run's \"generated\" artifact"
# Compare words, not lines: another Chrome version may wrap lines differently.
pdftotext -nopgbrk "$2" committed.txt
diff <(tr -s '[:space:]' '\n' <committed.txt) <(tr -s '[:space:]' '\n' <built.txt) ||
    fail "$2 is out of date: replace it with the one from this run's \"generated\" artifact"
echo "The committed PDF matches the page"
