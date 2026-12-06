#!/usr/bin/env python3
"""Validate the YouTube Music Innertube API approach used by the iOS client."""
import json
import re
import sys

import httpx

BASE = "https://music.youtube.com/youtubei/v1"
HEADERS = {
    "Content-Type": "application/json",
    "User-Agent": (
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
    ),
}
CLIENT = {
    "clientName": "WEB_REMIX",
    "clientVersion": "1.20240601.00.00",
    "hl": "en",
    "gl": "US",
}


def search(query):
    r = httpx.post(
        f"{BASE}/search?prettyPrint=false",
        headers=HEADERS,
        json={"context": {"client": CLIENT}, "query": query},
        timeout=30,
    )
    r.raise_for_status()
    return r.json()


def _find_vid(node):
    if isinstance(node, dict):
        if "videoId" in node and isinstance(node["videoId"], str):
            return node["videoId"]
        for v in node.values():
            r = _find_vid(v)
            if r:
                return r
    elif isinstance(node, list):
        for v in node:
            r = _find_vid(v)
            if r:
                return r
    return None


def _find_text(node, key):
    if isinstance(node, dict):
        for k, v in node.items():
            if k == key and isinstance(v, dict):
                txt = v.get("simpleText")
                if not txt:
                    runs = v.get("runs") or []
                    if runs and isinstance(runs[0], dict):
                        txt = runs[0].get("text")
                if txt:
                    return txt
            r = _find_text(v, key)
            if r:
                return r
    elif isinstance(node, list):
        for v in node:
            r = _find_text(v, key)
            if r:
                return r
    return None


def extract_tracks(data):
    tracks = []
    seen = set()

    def walk(node):
        if isinstance(node, dict):
            for key in ("musicResponsiveListItemRenderer", "compactMusicVideoRenderer",
                        "videoRenderer", "gridMusicVideoRenderer"):
                item = node.get(key)
                if isinstance(item, dict):
                    vid = _find_vid(item)
                    title = _find_text(item, "title") or _find_text(item, "headline")
                    if vid and vid not in seen:
                        seen.add(vid)
                        tracks.append({"videoId": vid, "title": title})
            for v in node.values():
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)

    walk(data)
    return tracks[:10]

def get_streams(video_id):
    r = httpx.post(
        f"{BASE}/player?prettyPrint=false",
        headers=HEADERS,
        json={"context": {"client": CLIENT}, "videoId": video_id},
        timeout=30,
    )
    r.raise_for_status()
    d = r.json()
    streams = []
    for fmt in (d.get("streamingData") or {}).get("adaptiveFormats", []):
        if fmt.get("mimeType", "").startswith("audio/") and fmt.get("url"):
            streams.append({
                "mimeType": fmt["mimeType"],
                "bitrate": fmt.get("bitrate"),
                "qualityLabel": fmt.get("qualityLabel"),
                "url": fmt["url"],
            })
    if not streams:
        for key in ("hlsManifestUrl", "dashManifestUrl"):
            url = (d.get("streamingData") or {}).get(key)
            if url:
                streams.append({"mimeType": key, "url": url})
    return d, streams


def main():
    query = sys.argv[1] if len(sys.argv) > 1 else "lofi hip hop radio"
    print(f"== Searching for: {query!r} ==")
    data = search(query)
    tracks = extract_tracks(data)
    if not tracks:
        print("No tracks found. Dumping raw keys...")
        print(json.dumps(data, indent=1)[:2000])
        return 1
    for t in tracks[:5]:
        print(f"  - {t['title']!r} ({t['videoId']})")

    vid = tracks[0]["videoId"]
    print(f"\n== Getting streams for videoId={vid} ==")
    d, streams = get_streams(vid)
    if not streams:
        sd = d.get("streamingData") or {}
        print("No audio streams found. streamingData keys:", list(sd.keys()))
        return 1
    for s in streams[:5]:
        print(f"  - {s.get('mimeType')} bitrate={s.get('bitrate')} label={s.get('qualityLabel')} url_len={len(s.get('url',''))}")

    best = max(streams, key=lambda s: s.get("bitrate") or 0) if any(s.get("bitrate") for s in streams) else streams[0]
    url = best.get("url")
    print(f"\n== Downloading first 64KB of stream ==")
    try:
        with httpx.stream("GET", url, headers={"User-Agent": HEADERS["User-Agent"]}, timeout=30) as r:
            print(f"  status={r.status_code} content-type={r.headers.get('content-type')} len={r.headers.get('content-length')}")
            n = 0
            for chunk in r.iter_bytes():
                n += len(chunk)
                if n >= 65536:
                    break
            print(f"  downloaded {n} bytes (first 64KB capped)")
    except Exception as e:
        print(f"  stream download failed: {e}")
        return 1

    print("\nOK - API approach validated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

