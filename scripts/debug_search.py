#!/usr/bin/env python3
import json
import re

import httpx

BASE = "https://music.youtube.com/youtubei/v1"
HEADERS = {
    "Content-Type": "application/json",
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
        "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    ),
}
CLIENT = {
    "clientName": "WEB_REMIX",
    "clientVersion": "1.20240601.00.00",
    "hl": "en",
    "gl": "US",
}

r = httpx.post(
    f"{BASE}/search?prettyPrint=false",
    headers=HEADERS,
    json={"context": {"client": CLIENT}, "query": "lofi hip hop radio"},
    timeout=30,
)
d = r.json()
s = json.dumps(d)
print("videoId count:", len(re.findall(r'"videoId"\s*:\s*"[^"]+"', s)))
for key in ("musicResponsiveListItemRenderer", "compactMusicVideoRenderer",
            "gridMusicVideoRenderer", "videoRenderer", "musicCardShelfRenderer",
            "radioRenderer", "playlistRenderer"):
    print(f"{key} count:", s.count(key))
print()
# find first musicResponsiveListItemRenderer block and dump it
m = re.search(r'"musicResponsiveListItemRenderer"\s*:\s*\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}', s)
if m:
    print(m.group(0)[:3000])
else:
    # fallback: dump first 4000 chars of contents section
    i = s.find('"contents"')
    print(s[i:i+4000])
