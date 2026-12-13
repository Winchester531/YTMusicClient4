import httpx, json, re
BASE = "https://music.youtube.com/youtubei/v1"
HEADERS = {
    "Content-Type": "application/json",
    "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
}
CLIENT = {"clientName": "WEB_REMIX", "clientVersion": "1.20241201.01.00", "hl": "en", "gl": "US"}

r = httpx.post(BASE + "/search?prettyPrint=false", headers=HEADERS, json={"context": {"client": CLIENT}, "query": "lofi hip hop radio"}, timeout=30)
print("search status:", r.status_code)
d = r.json()
vids = re.findall(r'"videoId"\s*:\s*"([^"]+)"', json.dumps(d))
print("vids:", vids[:5])
if not vids:
    print(json.dumps(d, indent=1)[:3000])
    raise SystemExit(1)
vid = vids[0]
r2 = httpx.post(BASE + "/player?prettyPrint=false", headers=HEADERS, json={"context": {"client": CLIENT}, "videoId": vid}, timeout=30)
print("player status:", r2.status_code)
d2 = r2.json()
print("playabilityStatus:", json.dumps(d2.get("playabilityStatus"))[:500])
sd = d2.get("streamingData") or {}
print("streamingData keys:", list(sd.keys()))
for fmt in (sd.get("adaptiveFormats") or [])[:20]:
    print("  adaptive:", fmt.get("mimeType"), "bitrate=", fmt.get("bitrate"), "url_len=", len(fmt.get("url") or ""), "hasUrl=", bool(fmt.get("url")))
print("formats (non-adaptive):", len(sd.get("formats") or []))
for fmt in (sd.get("formats") or [])[:5]:
    print("  plain:", fmt.get("mimeType"), "url_len=", len(fmt.get("url") or ""))
print("hlsManifestUrl:", bool(sd.get("hlsManifestUrl")), "dashManifestUrl:", bool(sd.get("dashManifestUrl")))
