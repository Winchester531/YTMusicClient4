# YAYTM — YouTube Music Web Client

A native-quality **web client** for YouTube Music. No ads, downloads, equalizer, background playback — all in the browser.

> This is an independent, non-commercial client. YouTube Music content belongs to its respective owners; this app simply streams/downloads it for personal use.

## Features

- 🔍 **Search** — live search for songs, artists, albums (debounced)
- ▶️ **Playback** — streams from YouTube Music via the unofficial Innertube API
- ⬇ **Downloads** — save tracks for offline listening (IndexedDB)
- 🎛 **Equalizer** — 10-band EQ (31Hz–16kHz) via Web Audio API, 8 presets
- 🎨 **Accent color** — custom color picker + 10 presets
- 📁 **Local folder playback** — pick a folder, play mp3/m4a/aac/wav/flac/ogg/caf/opus
- 👤 **Account login** — Google Sign-in via cookie (same as native app)
- 🔄 **Background playback** — Service Worker keeps audio playing in background
- 📱 **PWA** — install on iPhone/Android as a native app (Add to Home Screen)
- 🚫 **No ads** — no ad SDKs or banners anywhere in the UI

## How to use

1. Open the app (GitHub Pages or local)
2. Tap **Sign in with Google** — opens music.youtube.com in a new tab
3. Sign in with your Google account on the page
4. Copy your `__Secure-3PAPISID` cookie and paste it in the app
5. Search and play tracks

## How to deploy

The app is deployed to GitHub Pages via the `Deploy Web Client` workflow.

To enable:
1. Go to repo **Settings** → **Pages**
2. Set **Source** to **GitHub Actions**
3. Push to `main` — the workflow deploys the `web/` folder automatically

The app will be available at `https://winchester531.github.io/YTMusicClient4/`

## How to run locally

```bash
cd web
python -m http.server 8080
# open http://localhost:8080
```

## Project structure

```
web/
  index.html      — app shell (tabs, mini player, settings, account)
  style.css       — dark theme, accent color via CSS variable
  app.js          — Innertube API, playback, downloads, EQ, folder playback
  sw.js           — Service Worker (offline cache + background playback)
  manifest.json   — PWA manifest
  icon.svg        — app icon
```

## Notes & limitations

- This is an unofficial client; YouTube may change its API at any time.
- Streaming URLs expire (~6 hours). If a stream fails mid-playback, re-tap play to retry.
- Sign-in uses cookie auth (not full OAuth). The `__Secure-3PAPISID` cookie is long-lived but may expire; if sign-in stops working, sign in again.
