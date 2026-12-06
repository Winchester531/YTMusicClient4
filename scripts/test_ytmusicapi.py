#!/usr/bin/env python3
import json

from ytmusicapi import YTMusic

yt = YTMusic()
print("== Search ==")
results = yt.search("lofi hip hop radio", limit=5)
for r in results:
    print(f"  - {r.get('title')!r} | id={r.get('videoId') or r.get('browseId')} type={r.get('resultType')}")

# find first track with a videoId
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
    print(f"\n== Streams for {vid} ==")
    try:
        streams = yt.get_song_info(vid, limit=1)
        # get_song_info returns dict with 'streamingData'? let's inspect keys
        print("keys:", list(tracks.keys()) if (tracks := streams) else None)
    except Exception as e:
        print("get_song_info failed:", e)
    try:
        info = yt.get_watch_playlist(vid)
        print("watch playlist keys:", list(info.keys()) if isinstance(info, dict) else type(info))
    except Exception as e:
        print("get_watch_playlist failed:", e)
else:
    print("No track with videoId found in search results")
