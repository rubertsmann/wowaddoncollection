"""A visible browser for the scraper: Wowhead's bot check is solved by the person at the screen, never by code.

`scrape.py ... --browser` opens the installed Chrome (Playwright, `pip install playwright`) with its own profile in
`.cache/browser-profile`, so a passed check is kept for the next pages and the next run. For each page the scraper
waits until the real page is there (`ready`); while a check is shown it waits for the person to solve it.
"""

from __future__ import annotations

import os
import time

PROFILE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache", "browser-profile")
WAIT_FOR_PERSON_SECONDS = 300
POLL_SECONDS = 1.0
GOTO_ATTEMPTS = 3


class BrowserSession:
    def __init__(self, channel: str = "chrome"):
        from playwright.sync_api import sync_playwright  # only needed with --browser

        self._playwright = sync_playwright().start()
        self._context = self._playwright.chromium.launch_persistent_context(
            PROFILE_DIR, channel=channel, headless=False, viewport={"width": 1100, "height": 800})
        self._page = self._context.pages[0] if self._context.pages else self._context.new_page()

    def get(self, url: str, ready) -> str:
        """The page's HTML once `ready(html)` is true; waits for the person while a bot check is shown."""
        self._open(url)
        deadline = time.monotonic() + WAIT_FOR_PERSON_SECONDS
        told = False
        while True:
            try:
                html = self._page.content()
            except Exception:  # the check reloads the page while we read it
                html = ""
            if ready(html):
                return html
            if time.monotonic() > deadline:
                raise TimeoutError(f"{url}: page not ready after {WAIT_FOR_PERSON_SECONDS} s")
            if not told:
                print(f"  waiting for {url}: if the browser shows a bot check, please solve it there", flush=True)
                told = True
            time.sleep(POLL_SECONDS)

    def _open(self, url: str) -> None:
        """Navigate; an aborted load (a redirect or the check reloading the page) is tried again a few times."""
        for attempt in range(GOTO_ATTEMPTS):
            try:
                self._page.goto(url, wait_until="domcontentloaded", timeout=60000)
                return
            except Exception as error:  # playwright.Error; the page may still finish loading
                print(f"  load of {url} interrupted ({str(error).splitlines()[0]}), attempt {attempt + 1}", flush=True)
                time.sleep(3)

    def close(self) -> None:
        self._context.close()
        self._playwright.stop()
