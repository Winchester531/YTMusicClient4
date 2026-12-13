from ytmusicapi import YTMusic
yt = YTMusic()
try:
    info = yt.get_song("m4fb9pEwbrg")
    print("keys:", list(info.keys())[:30] if isinstance(info, dict) else type(info))
except Exception as e:
    print("get_song failed:", repr(e))
