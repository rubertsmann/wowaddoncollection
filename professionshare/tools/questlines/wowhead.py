"""Fetching Wowhead pages for the quest line scraper: a file cache and polite pacing.

Every page is fetched at most once per cache lifetime; a second run reads `.cache/`. Between two real requests the
fetcher waits `PACE_SECONDS`, so a full run is slow on purpose. Stdlib only.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import time
import urllib.request

PACE_SECONDS = float(os.environ.get("QUESTLINES_PACE", "6"))
USER_AGENT = "Mozilla/5.0 (compatible; questline-scraper)"
CACHE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache")

_last_request = 0.0


class Blocked(RuntimeError):
    """Wowhead answered with a bot challenge instead of the page. Stop the run; try again later, never work around it."""


def _is_challenge(status: int, headers, html: str) -> bool:
    return status == 202 or headers.get("x-amzn-waf-action") is not None or len(html) < 5000


def cache_path(url: str, cache_dir: str = CACHE_DIR) -> str:
    digest = hashlib.sha1(url.encode("utf-8")).hexdigest()[:16]
    slug = re.sub(r"[^a-z0-9]+", "-", url.lower().split("wowhead.com", 1)[-1]).strip("-")[:60]
    return os.path.join(cache_dir, f"{slug}-{digest}.html")


# A visible browser session (browser.BrowserSession) when the scraper runs with --browser; None: plain urllib.
browser = None


def _default_ready(html: str) -> bool:
    return len(html) >= 5000 and "WH.markup.printHtml" in html


def fetch(url: str, refresh: bool = False, cache_dir: str = CACHE_DIR, ready=None) -> str:
    """The page's HTML, from the cache when present (unless refresh). `ready(html)` says the real page is there."""
    global _last_request
    path = cache_path(url, cache_dir)
    if not refresh and os.path.exists(path):
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    wait = PACE_SECONDS - (time.monotonic() - _last_request)
    if wait > 0:
        time.sleep(wait)
    if browser is not None:
        html = browser.get(url, ready or _default_ready)
        _last_request = time.monotonic()
        return _store(path, cache_dir, html)
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        html = response.read().decode("utf-8", errors="replace")
        status, headers = response.status, response.headers
    _last_request = time.monotonic()
    if _is_challenge(status, headers, html):
        raise Blocked(f"{url}: HTTP {status}, {len(html)} bytes (bot challenge); nothing cached")
    return _store(path, cache_dir, html)


def _store(path: str, cache_dir: str, html: str) -> str:
    os.makedirs(cache_dir, exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(html)
    return html


_PRINT_HTML = re.compile(r"WH\.markup\.printHtml\(\s*")


def markup_blocks(html: str) -> list[str]:
    """Every Wowhead markup string passed to WH.markup.printHtml("...") in the page, in page order."""
    decoder = json.JSONDecoder()
    blocks = []
    for match in _PRINT_HTML.finditer(html):
        start = match.end()
        if start >= len(html) or html[start] != '"':
            continue
        try:
            text, _ = decoder.raw_decode(html, start)
        except ValueError:
            continue
        if isinstance(text, str):
            blocks.append(text)
    return blocks


def guide_markup(html: str) -> str:
    """The guide body: the longest markup block of the page."""
    blocks = markup_blocks(html)
    if not blocks:
        raise ValueError("no WH.markup.printHtml block found: the page layout changed or the fetch was blocked")
    return max(blocks, key=len)
