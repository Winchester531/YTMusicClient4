from ytmusicapi import YTMusic
yt = YTMusic()
info = yt.get_song("m4fb9pEwbrg")
sd = info.get("streamingData") or {}
ad = sd.get("adaptiveFormats") or []
audio = [f for f in ad if (f.get("mimeType") or "").startswith("audio/")]
print("playability:", info.get("playabilityStatus", {}).get("status"))
print("adaptiveFormats:", len(ad), "| audio:", len(audio))
for f in audio[:5]: print("  -", f.get("mimeType"), "bitrate=", f.get("bitrate"), "url_len=", len(f.get("url") or ""))
print("hls:", bool(sd.get("hlsManifestUrl")), "dash:", bool(sd.get("dashManifestUrl")))
