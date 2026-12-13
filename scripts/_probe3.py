import httpx, json, re, time
BASE = "https://music.youtube.com/youtubei/v1"
HEADERS = {
    "Content-Type": "application/json",
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:88.0) Gecko/20100101 Firefox/88.0",
}
VID = "m4fb9pEwbrg"
# fetch visitor id from homepage like ytmusicapi does
r = httpx.get("https://music.youtube.com", headers=HEADERS, timeout=30)
m = re.findall(r"ytcfg\.set\s*\(\s*({.+?})\s*\)\s*;", r.text)
visitor_id = ""
if m:
    ytcfg = json.loads(m[0])
    visitor_id = ytcfg.get("VISITOR_DATA") or ""
print("visitor id len:", len(visitor_id))
CLIENT = {"clientName": "WEB_REMIX", "clientVersion": "1." + time.strftime("%Y%m%d", time.gmtime()) + ".01.00"}
print("using clientVersion:", CLIENT["clientVersion"])
H = dict(HEADERS)
if visitor_id: H["X-Goog-Visitor-Id"] = visitor_id
r2 = httpx.post(BASE + "/player?alt=json&key=AIzaSyC9XL3ZjWddXya6X74dJoCTL-WEYFDNX30", headers=H, json={"context": {"client": CLIENT}, "videoId": VID}, timeout=30)
print("status:", r2.status_code)
d = r2.json()
st = (d.get("playabilityStatus") or {}).get("status")
sd = d.get("streamingData") or {}
ad = sd.get("adaptiveFormats") or []
audio = [f for f in ad if (f.get("mimeType") or "").startswith("audio/")]
print("playability:", st, "| adaptiveFormats:", len(ad), "| audio:", len(audio))
for f in audio[:5]: print("  -", f.get("mimeType"), "bitrate=", f.get("bitrate"), "url_len=", len(f.get("url") or ""))
