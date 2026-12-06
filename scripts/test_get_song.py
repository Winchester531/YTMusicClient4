#!/usr/bin/env python3
import json

from ytmusicapi import YTMusic

yt = YTMusic()
vid = "gVpXyua2txE"  # a real song videoId from search results
print(f"== get_song for {vid} ==")
try:
    info = yt.get_song(vid)
    print("keys:", list(info.keys()) if isinstance(info, dict) else type(info))
    # look for stream urls
    def find_streams(node, path=""):
        found = []
        if isinstance(node, dict):
            for k, v in node.items():
                p = f"{path}.{k}"
                if "url" in k.lower() and isinstance(v, str) and ("googlevideo" in v or "http" in v):
                    found.append((p, v[:120]))
                elif isinstance(v, (dict, list)):
                    found += find_streams(v, p)
        elif isinstance(node, list):
            for i, v in enumerate(node):
                found += find_streams(v, f"{path}[{i}]")
        return found
    streams = find_streams(info)
    print(f"found {len(streams)} url-like values:")
    for p, u in streams[:10]:
        print(f"  {p} -> {u}")
except Exception as e:
    import traceback
    traceback.print_exc()
