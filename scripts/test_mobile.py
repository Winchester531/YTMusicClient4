#!/usr/bin/env python3
import json

from ytmusicapi import YTMusic

yt = YTMusic()
yt.as_mobile()
print("== as_mobile search ==")
results = yt.search("lofi hip hop radio", limit=5)
for r in results:
    print(f"  - {r.get('title')!r} | id={r.get('videoId') or r.get('browseId')} type={r.get('resultType')}")

track = None
for r in results:
    if r.get("videoId") and r.get("resultType") == "song":
        track = r
        break
if not track:
    for r in results:
        if r.get("videoId"):
            track = r
            break

if track:
    vid = track["videoId"]
    print(f"\n== get_song (mobile) for {vid} ==")
    try:
        info = yt.get_song(vid)
        print("keys:", list(info.keys()) if isinstance(info, dict) else type(info))
        sd = info.get("streamingData") or {}
        af = sd.get("adaptiveFormats") or []
        print("adaptiveFormats:", len(af))
        for f in af:
            if "audio" in (f.get("mimeType") or ""):
                print(f"  {f['mimeType']} bitrate={f.get('bitrate')} url_len={len(f.get('url',''))}")
        if not af:
            # try other keys
            print("streamingData keys:", list(sd.keys()))
    except Exception as e:
        import traceback
        traceback.print_exc()
else:
    print("No track with videoId found")
