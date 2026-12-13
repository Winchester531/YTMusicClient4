from ytmusicapi import YTMusic
yt = YTMusic()
try:
    info = yt.get_song_info("m4fb9pEwbrg")
    print("keys:", list(info.keys())[:20] if isinstance(info, dict) else type(info))
except Exception as e:
    print("get_song_info failed:", e)
