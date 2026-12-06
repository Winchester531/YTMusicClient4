#!/usr/bin/env python3
from ytmusicapi import YTMusic

yt = YTMusic()
methods = [m for m in dir(yt) if not m.startswith('_')]
print("METHODS:", methods)
