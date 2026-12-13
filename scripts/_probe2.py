import httpx, json
BASE = "https://music.youtube.com/youtubei/v1"
HEADERS = {
    "Content-Type": "application/json",
    "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
}
VID = "m4fb9pEwbrg"
for ver in ["1.20241201.01.00", "1.20240601.00.00", "1.20250101.01.00", "1.20250601.01.00", "1.20250901.01.00", "1.20251201.01.00"]:
    CLIENT = {"clientName": "WEB_REMIX", "clientVersion": ver, "hl": "en", "gl": "US"}
    try:
        r = httpx.post(BASE + "/player?prettyPrint=false", headers=HEADERS, json={"context": {"client": CLIENT}, "videoId": VID}, timeout=30)
        d = r.json()
        st = (d.get("playabilityStatus") or {}).get("status")
        sd = d.get("streamingData") or {}
        ad = sd.get("adaptiveFormats") or []
        audio = [f for f in ad if (f.get("mimeType") or "").startswith("audio/")]
        print(ver, "-> status:", st, "| adaptiveFormats:", len(ad), "| audio:", len(audio), "| keys:", list(sd.keys())[:6])
    except Exception as e:
        print(ver, "-> ERROR:", e)
