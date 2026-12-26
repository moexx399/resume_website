#!/usr/bin/env python3
"""Check index.html: local files exist, nothing loads from other sites, no scripts, small enough."""
import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SITE = "https://resume.brandon-moe.com/"
MAX_BYTES = 300_000
errors = []


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.loads, self.links, self.metas, self.ids, self.levels = [], [], {}, set(), []
        self.json_ld, self.in_json_ld = "", False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            if a["id"] in self.ids:
                errors.append(f"duplicate id {a['id']}")
            self.ids.add(a["id"])
        if "style" in a or tag == "style":
            errors.append(f"inline style on <{tag}>, which the content security policy blocks")
        if re.fullmatch("h[1-6]", tag):
            self.levels.append(int(tag[1]))
        if tag == "meta":
            self.metas[a.get("name") or a.get("property") or a.get("http-equiv")] = a.get("content")
        elif tag == "script":
            self.in_json_ld = a.get("type") == "application/ld+json"
            if not self.in_json_ld:
                errors.append("the page has a script")
        elif tag == "a":
            self.links.append(a.get("href", ""))
        elif tag == "link" and a.get("rel") != "canonical":
            self.loads.append(a["href"])
        elif "src" in a:
            self.loads.append(a["src"])

    def handle_endtag(self, tag):
        if tag == "script":
            self.in_json_ld = False

    def handle_data(self, data):
        if self.in_json_ld:
            self.json_ld += data


html = (ROOT / "index.html").read_text()
page = Page()
page.feed(html)

person = json.loads(page.json_ld)
if "Content-Security-Policy" not in page.metas:
    errors.append("no content security policy")
if page.levels[0] != 1 or page.levels.count(1) != 1 or any(b - a > 1 for a, b in zip(page.levels, page.levels[1:])):
    errors.append(f"wrong heading order: {page.levels}")

# Relative paths also work under https://moexx399.github.io/resume_website/.
local = set(page.loads) | {link for link in page.links if not re.match(r"https://|mailto:|#", link)}
for url in (page.metas["og:image"], person["image"]):
    if url.startswith(SITE):
        local.add(url.removeprefix(SITE))
    else:
        errors.append(f"{url} is not on {SITE}")
for path in sorted(local):
    if not path.startswith("assets/"):
        errors.append(f"{path} is not a relative path under assets/")
    elif not (ROOT / path).is_file():
        errors.append(f"{path} does not exist")
for link in page.links:
    if link.startswith("#") and link[1:] not in page.ids:
        errors.append(f"{link} has no target")

size = len(html.encode()) + sum((ROOT / p).stat().st_size for p in set(page.loads) if (ROOT / p).is_file())
print(f"page weight before compression: {size} bytes")
if size > MAX_BYTES:
    errors.append(f"the page is larger than {MAX_BYTES} bytes")

for error in errors:
    print(f"::error::{error}")
sys.exit(bool(errors))
