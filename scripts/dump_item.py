#!/usr/bin/env python3
import json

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

items = []

def walk(node):
    if isinstance(node, dict):
        for key in ("musicResponsiveListItemRenderer", "compactMusicVideoRenderer",
                    "gridMusicVideoRenderer", "videoRenderer"):
            item = node.get(key)
            if isinstance(item, dict):
                items.append(item)
        for v in node.values():
            walk(v)
    elif isinstance(node, list):
        for v in node:
            walk(v)

walk(d)
print(f"found {len(items)} items")
if items:
    print(json.dumps(items[0], indent=2)[:6000])
