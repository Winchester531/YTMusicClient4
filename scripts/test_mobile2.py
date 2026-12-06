#!/usr/bin/env python3
import json

from ytmusicapi import YTMusic

yt = YTMusic()
yt.as_mobile()
info = yt.get_song("tniN_lI1u54")
sd = info.get("streamingData") or {}
af = sd.get("adaptiveFormats") or []
print(f"total adaptiveFormats: {len(af)}")
for f in af:
    if "audio" in (f.get("mimeType") or ""):
        print(json.dumps(f, indent=2)[:2000])
        break
print()
# also check hls/dash manifests
for key in ("hlsManifestUrl", "dashManifestUrl", "expireAt"):
    print(key, "=", sd.get(key))
print()
# check videoDetails for title/artist
vd = info.get("videoDetails") or {}
print("videoDetails keys:", list(vd.keys()))
print("title:", vd.get("title"))
print("author:", vd.get("author") or vd.get("uploader"))
print("lengthSeconds:", vd.get("lengthSeconds"))
