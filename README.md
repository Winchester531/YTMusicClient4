# YAYTM — YouTube Music iOS Client (no ads + downloads)

A native SwiftUI client for **YouTube Music** targeting **iOS 15+**. It plays music from the same unofficial Innertube API used by third-party clients, with **no advertisements** and **offline download support**.

> This is an independent, non-commercial client. YouTube Music content belongs to its respective owners; this app simply streams/downloads it for personal use.

## Features

- 🔍 **Search** — search songs, videos, albums and artists (debounced live search)
- 🏠 **Home** — trending / featured tracks surfaced from YouTube Music
- ❤️ **Library** — your liked songs and albums from YouTube Music (requires sign-in)
- 💿 **Liked Songs album** — a dedicated album view for the tracks you've liked on YouTube Music (play all, tap to play)
- 🔐 **Sign-in (optional)** — sign in with Google via music.youtube.com in an in-app window (or paste your cookie as fallback)
- 📥 **Downloads** — save any track's audio stream to the device for offline playback
- 🎵 **Full player** — artwork, progress slider, transport controls (play/pause/next/previous), auto-advance queue
- 🚫 **No ads** — no ad SDKs or banners anywhere in the UI; you control every screen
- 📱 **iOS 15+** — native SwiftUI + AVFoundation, no third-party dependencies

## Project structure

```
YTMusicClient/
├── project.yml                     # XcodeGen config (generates the .xcodeproj)
├── Sources/
│   ├── App.swift                   # @main entry point
│   ├── Info.plist                  # app metadata + ATS exceptions for streams
│   ├── Models/Track.swift          # Track / Artist / Album / SearchResult / DownloadedTrack
│   ├── API/
│   │   ├── YTMusicAPI.swift        # Innertube client (search, watch-playlist, player, library)
│   │   ├── JSONHelpers.swift       # shared JSON walking helpers
│   │   ├── SearchParser.swift      # search result parsing
│   │   ├── WatchPlaylistParser.swift  # queue/track metadata parsing
│   │   ├── DurationParser.swift    # duration + thumbnail extraction
│   │   └── LibraryParser.swift     # liked songs + albums parsing
│   ├── Services/
│   │   ├── PlayerManager.swift     # AVPlayer playback + queue management
│   │   ├── DownloadManager.swift   # offline downloads (Documents/Downloads)
│   │   └── AuthManager.swift       # Google/cookie sign-in (Keychain storage)
│   └── Views/
│       ├── ContentView.swift       # tab bar + mini player + full-screen cover
│       ├── HomeView.swift          # trending content + account button
│       ├── SearchView.swift        # live search
│       ├── LibraryView.swift       # liked songs/albums (signed in) + downloads
│       ├── AccountView.swift       # sign-in sheet (Google web window + cookie fallback)
│       ├── YouTubeMusicAuthView.swift  # in-app window for Google sign-in via music.youtube.com
│       ├── LikedSongsAlbumView.swift   # album view of liked tracks from YouTube Music
│       ├── PlayerView.swift        # full-screen now playing
│       ├── MiniPlayerBar.swift     # mini player above tab bar
│       ├── TrackRowView.swift      # track row with download button
│       ├── SearchResultRow.swift   # search result row
│       ├── AlbumRowView.swift      # library album row (play via search)
│       ├── DownloadedTrackRow.swift# downloaded track row
│       └── AsyncImageView.swift    # async image loader
└── scripts/                        # Python validation scripts (dev only)
```

## How to get an `.ipa` file

You need a Mac with Xcode **or** use the included GitHub Actions workflow (no Mac needed).

### Option A — GitHub Actions (recommended, no Mac required)
1. Create a new repository on [github.com](https://github.com/new) (e.g. `YTMusicClient`) and push this project to it:
   ```bash
   cd YTMusicClient
   git remote add origin https://github.com/<your-username>/YTMusicClient.git
   git push -u origin main
   ```
2. Open the repo on GitHub → **Actions** tab → the `Build IPA` workflow runs automatically (or click **Run workflow**).
3. When it finishes, open the run → scroll to **Artifacts** → download `YTMusicClient-ipa` (contains `YTMusicClient.ipa`).
4. Install on your iPhone via AltStore / Sideloadly / a tool that sideloads unsigned apps, or re-sign with your own Apple Developer certificate.

> The CI build is **unsigned** (no Apple certificates needed) so it works out of the box. To get a signed `.ipa` for direct device install, add your signing certificate + provisioning profile as GitHub secrets and switch the workflow to use them — see "Signing" below.

### Option B — Build on a Mac with Xcode (signed)
1. Install [Xcode](https://developer.apple.com/xcode/) and `brew install xcodegen`.
2. ```bash
   cd YTMusicClient
   xcodegen generate
   open YTMusicClient.xcodeproj
   ```
3. In Xcode: select the **YTMusicClient** scheme → `Product → Archive`.
4. Organizer window → **Distribute App** → choose Ad Hoc / Development (needs your Apple ID) → export produces a signed `.ipa`.

### Signing for device install (optional, Option A upgrade)
To make the CI-built `.ipa` directly installable on your iPhone, add these as GitHub repository secrets:
- `CERTIFICATE_P12` — base64 of your distribution certificate (`base64 -i cert.p12 | pbcopy`)
- `CERTIFICATE_PASSWORD` — the password for that .p12
- `PROVISIONING_PROFILE` — base64 of your provisioning profile
Then in `build-ipa.yml`, replace the unsigned build step with a signed one (e.g. using `xcodebuild -exportArchive` with an exportOptions.plist) and set `CODE_SIGN_IDENTITY` / `PROVISIONING_PROFILE_SPECIFIER` accordingly.

## How to build on a Mac

You need **Xcode** and **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** installed.

1. Install XcodeGen (if you don't have it):
   ```bash
   brew install xcodegen
   # or: sudo gem install xcodegen
   ```
2. From the project folder, generate the Xcode project:
   ```bash
   cd YTMusicClient
   xcodegen generate
   ```
3. Open the generated project in Xcode:
   ```bash
   open YTMusicClient.xcodeproj
   ```
4. Select your iPhone (or simulator) as the run destination and press **Run** (⌘R).
5. On first launch, allow the app to use the network (it fetches streams from `music.youtube.com`).

> If you don't have XcodeGen, you can also create a new iOS App project in Xcode manually and drag the `Sources/` folder into it (check "Copy items if needed"), then set the deployment target to **iOS 15.0** and add an Info.plist with the keys from `Sources/Info.plist`.

## How playback works

- **Search & metadata** use YouTube Music's unofficial Innertube API (`WEB_REMIX` client) — no account required for search and watch-playlist metadata.
- **Streaming URLs** come from the `player` endpoint. Depending on YouTube's bot detection, some tracks may require sign-in; when that happens the app shows a clear error message instead of crashing. On most residential connections / real devices this works without auth for many tracks.
- **Downloads** fetch the same stream URL and save it to `Documents/Downloads` (persisted across launches). Downloaded tracks play offline via AVFoundation.

## Signing in (optional, unlocks library + reliable playback)

YouTube Music increasingly requires an authenticated session for full playback and for the user's library. To sign in with Google:

1. In the app, tap your profile icon (top right on Home) → **Account**.
2. Tap **Sign in with Google** — this opens [music.youtube.com](https://music.youtube.com) in an in-app window.
3. Sign in with your Google account on the site. The app detects the session automatically and signs you in.

Alternatively, paste a cookie manually (fallback): open music.youtube.com in a browser → press **F12** (or Cmd+Option+I on Mac) → Application/Storage tab → Cookies for `music.youtube.com` → copy the value of `__Secure-3PAPISID` (or paste the full cookie header — the app extracts what it needs) → Account → **Sign in with cookie**.

The session is stored securely in the iOS Keychain and is only sent to `music.youtube.com` — never to any third party. You can sign out at any time from the same sheet.

> Signing in unlocks: reliable playback of all tracks, your **Liked Songs** playlist, and your library **Albums** (shown on the Library tab). Without sign-in, search and many tracks still work; some may be blocked by YouTube's bot detection.

## Notes & limitations

- This is an unofficial client; YouTube may change its API at any time, which can break parsing. The parsers are written defensively and degrade gracefully.
- Streaming URLs expire (~6 hours). If a stream fails mid-playback, the app surfaces an error message — re-tap play to retry.
- Sign-in uses cookie auth (not full OAuth). The `__Secure-3PAPISID` cookie is long-lived but may expire; if sign-in stops working, sign in again via the Google window or paste a fresh cookie from your browser.
