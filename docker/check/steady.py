"""Asks the project something about ten times a second, and says what was not answered: whether an update can be noticed.

    python3 docker/check/steady.py <seconds>      with the notes and the function smoke.py made
"""

from __future__ import annotations

import collections
import os
import sys
import time
import urllib.error
import urllib.request

URL, KEY = os.environ.get("URL", "http://localhost"), os.environ["SECRET_KEY"]


def ask(method: str, path: str, body: bytes | None = None) -> str:
    request = urllib.request.Request(URL + path, body, {"apikey": KEY, "content-type": "application/json"}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=20) as reply:
            reply.read()
            return str(reply.status)
    except urllib.error.HTTPError as error:
        return str(error.code)
    except OSError as error:
        return type(error).__name__


seen = {"data api": collections.Counter(), "functions": collections.Counter()}
until = time.monotonic() + float(sys.argv[1])
while time.monotonic() < until:
    seen["data api"][ask("GET", "/rest/v1/notes?limit=1")] += 1
    seen["functions"][ask("POST", "/functions/v1/note", b"{}")] += 1
    time.sleep(0.05)
for name, answers in seen.items():
    print(f"{name}: {sum(answers.values()) - answers['200']} failed of {sum(answers.values())} {dict(answers)}")
