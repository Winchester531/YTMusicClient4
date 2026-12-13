from ytmusicapi import YTMusic
yt = YTMusic()
print([m for m in dir(yt) if not m.startswith("_")])
