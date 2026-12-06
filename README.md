# YouTube Music — iOS Client (no ads + downloads)

A native SwiftUI client for **YouTube Music** targeting **iOS 15+**. It plays music from the same unofficial Innertube API used by third-party clients, with **no advertisements** and **offline download support**.

> This is an independent, non-commercial client. YouTube Music content belongs to its respective owners; this app simply streams/downloads it for personal use.

## Features

- 🔍 **Search** — search songs, videos, albums and artists (debounced live search)
- 🏠 **Home** — trending / featured tracks surfaced from YouTube Music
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
│   │   ├── YTMusicAPI.swift        # Innertube client (search, watch-playlist, player)
│   │   ├── JSONHelpers.swift       # shared JSON walking helpers
│   │   ├── SearchParser.swift      # search result parsing
│   │   ├── WatchPlaylistParser.swift  # queue/track metadata parsing
│   │   └── DurationParser.swift    # duration + thumbnail extraction
│   ├── Services/
│   │   ├── PlayerManager.swift     # AVPlayer playback + queue management
│   │   └── DownloadManager.swift   # offline downloads (Documents/Downloads)
│   └── Views/
│       ├── ContentView.swift       # tab bar + mini player + full-screen cover
│       ├── HomeView.swift          # trending content
│       ├── SearchView.swift        # live search
│       ├── LibraryView.swift       # downloaded tracks (offline)
│       ├── PlayerView.swift        # full-screen now playing
│       ├── MiniPlayerBar.swift     # mini player above tab bar
│       ├── TrackRowView.swift      # track row with download button
│       ├── SearchResultRow.swift   # search result row
│       ├── DownloadedTrackRow.swift# downloaded track row
│       └── AsyncImageView.swift    # async image loader
└── scripts/                        # Python validation scripts (dev only)
```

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

## Notes & limitations

- This is an unofficial client; YouTube may change its API at any time, which can break parsing. The parsers are written defensively and degrade gracefully.
- Streaming URLs expire (~6 hours). If a stream fails mid-playback, the app surfaces an error message — re-tap play to retry.
- No account login is implemented yet; adding OAuth would unlock more reliable streaming for all tracks. This can be added later by reusing `YTMusicAPI` with an auth token.
