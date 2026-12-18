// YAYTM Web Client - YouTube Music web client
// Uses the same unofficial Innertube API as the native app (music.youtube.com).

const API_BASE = "https://music.youtube.com/youtubei/v1";
const CLIENT_VERSION = "1.20261216.01.00";
const CLIENT_NAME = "WEB_REMIX";

// ---------- State ----------
const state = {
  cookie: localStorage.getItem("yaytm_cookie") || "",
  visitorId: null,
  currentTrack: null,
  queue: [],
  queueIndex: 0,
  isPlaying: false,
  downloads: JSON.parse(localStorage.getItem("yaytm_downloads") || "[]"),
  localTracks: [],
  accentColor: localStorage.getItem("yaytm_accent") || "#f73333",
  autoplay: localStorage.getItem("yaytm_autoplay") !== "false",
  bgPlayback: localStorage.getItem("yaytm_bg_playback") !== "false",
  eqGains: JSON.parse(localStorage.getItem("yaytm_eq") || "[0,0,0,0,0,0,0,0,0,0]"),
  eqPreset: "Flat",
};

// ---------- DOM refs ----------
const $ = (id) => document.getElementById(id);
const audio = $("audio-el");

// ---------- Accent color ----------
function applyAccent() {
  document.documentElement.style.setProperty("--accent", state.accentColor);
  $("accent-color").value = state.accentColor;
  document.querySelectorAll(".preset-color").forEach(el => {
    el.classList.toggle("active", el.dataset.hex === state.accentColor.toLowerCase());
  });
}

// ---------- Innertube API ----------
function contextBody(extra = {}) {
  return {
    context: {
      client: { clientName: CLIENT_NAME, clientVersion: CLIENT_VERSION, hl: "en", gl: "US" },
      user: {},
    },
    ...extra,
  };
}

async function apiPost(endpoint, body) {
  await ensureVisitorId();
  const headers = {
    "Content-Type": "application/json",
    "Accept": "*/*",
    "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
    "Origin": "https://music.youtube.com",
    "X-YouTube-Client-Name": "67",
    "X-YouTube-Client-Version": CLIENT_VERSION,
  };
  if (state.cookie) {
    headers["Cookie"] = state.cookie;
    headers["X-Goog-Authuser"] = "0";
  }
  if (state.visitorId) headers["X-Goog-Visitor-Id"] = state.visitorId;

  const resp = await fetch(`${API_BASE}/${endpoint}?prettyPrint=false`, {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
  if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
  return await resp.json();
}

async function ensureVisitorId() {
  if (state.visitorId) return;
  try {
    const resp = await fetch("https://music.youtube.com", { headers: { "User-Agent": "Mozilla/5.0" } });
    const html = await resp.text();
    const match = html.match(/ytcfg\.set\s*\(\s*(\{.+?\})\s*\)\s*;/);
    if (match) {
      const json = JSON.parse(match[1]);
      if (json.VISITOR_DATA) state.visitorId = json.VISITOR_DATA;
    }
  } catch (e) { /* non-fatal */ }
}

// ---------- Search ----------
async function searchTracks(query) {
  const data = await apiPost("search", contextBody({ query }));
  const results = [];
  const sections = data?.contents?.twoColumnSearchResults?.primaryContents?.sectionListRenderer?.contents || [];
  for (const section of sections) {
    const shelf = section.musicShelfRenderer;
    if (!shelf) continue;
    for (const item of shelf.contents || []) {
      const twoRow = item.musicTwoRowItem || item.musicResponsiveListItem?.flexColumns?.[0]?.musicTwoRowItem;
      if (!twoRow) continue;
      const videoId = twoRow.navigationEndpoint?.watchEndpoint?.videoId;
      const title = twoRow.title?.runs?.[0]?.text || "";
      const artist = twoRow.subtitle?.runs?.[0]?.text || "";
      const thumb = twoRow.thumbnail?.thumbnails?.[0]?.url || "";
      const duration = twoRow.length?.runs?.[0]?.text || "";
      if (videoId && title) results.push({ videoId, title, artist, thumbnail: thumb, duration });
    }
  }
  return results;
}

// ---------- Player ----------
async function getStreamURL(videoId) {
  let body = contextBody({ videoId });
  let data = await apiPost("player", body);
  // PoToken retry: run the JS challenge and retry with the token attached
  const jsChallenge = data?.playbackTracking?.jsChallenge;
  if (jsChallenge) {
    const poToken = await runPoToken(jsChallenge);
    if (poToken) {
      body = contextBody({ videoId });
      body.context.client.poToken = poToken;
      data = await apiPost("player", body);
    }
  }
  const streaming = data?.streamingData;
  if (!streaming) {
    const status = data?.playabilityStatus?.status;
    const reason = data?.playabilityStatus?.reason || "";
    console.warn("Player status:", status, reason);
    return null;
  }
  const formats = streaming.adaptiveFormats || [];
  let best = null;
  for (const fmt of formats) {
    const mime = fmt.mimeType || "";
    if (!mime.startsWith("audio/")) continue;
    if (!fmt.url) continue;
    const bitrate = fmt.bitrate || 0;
    if (!best || bitrate > best.bitrate) best = { url: fmt.url, bitrate };
  }
  if (best) return best.url;
  const urls = streaming.formats || [];
  for (const fmt of urls) {
    const mime = fmt.mimeType || "";
    if (!mime.startsWith("audio/")) continue;
    if (fmt.url) return fmt.url;
  }
  return null;
}

async function runPoToken(jsChallenge) {
  try {
    // Simple eval-based PoToken (no JSCore in browser). The challenge is a self-contained JS function.
    const wrapped = `(function(){ ${jsChallenge} })()`;
    // eslint-disable-next-line no-new-func
    const fn = new Function(`return ${wrapped}`);
    const token = fn();
    return typeof token === "string" ? token : null;
  } catch (e) { return null; }
}

// ---------- Playback ----------
async function playTrack(track, queue = null) {
  if (queue) { state.queue = queue; state.queueIndex = queue.findIndex(t => t.videoId === track.videoId); }
  state.currentTrack = track;
  $("mini-title").textContent = track.title;
  $("mini-artist").textContent = track.artist;
  $("mini-player").classList.remove("hidden");
  updatePlayingRow();

  try {
    const url = await getStreamURL(track.videoId);
    if (!url) {
      // Show a clear message instead of silently failing
      $("mini-artist").textContent = "Sign in required — tap 👤 to sign in";
      $("mini-artist").style.color = "var(--accent)";
      return;
    }
    $("mini-artist").style.color = "";
    audio.src = url;
    await audio.play();
    state.isPlaying = true;
    updatePlayButton();
  } catch (e) {
    console.error("Playback error:", e);
    $("mini-artist").textContent = "Playback error — check connection";
  }
}

function togglePlay() {
  if (!state.currentTrack) return;
  if (state.isPlaying) { audio.pause(); state.isPlaying = false; }
  else { audio.play(); state.isPlaying = true; }
  updatePlayButton();
}

function nextTrack() {
  if (!state.queue.length) return;
  state.queueIndex = (state.queueIndex + 1) % state.queue.length;
  playTrack(state.queue[state.queueIndex]);
}

function prevTrack() {
  if (!state.queue.length) return;
  state.queueIndex = (state.queueIndex - 1 + state.queue.length) % state.queue.length;
  playTrack(state.queue[state.queueIndex]);
}

function updatePlayButton() {
  $("mini-play").textContent = state.isPlaying ? "⏸" : "▶";
}

function updatePlayingRow() {
  document.querySelectorAll(".track-row").forEach(row => {
    row.classList.toggle("playing", row.dataset.videoId === state.currentTrack?.videoId);
  });
}

audio.addEventListener("timeupdate", () => {
  if (audio.duration) $("mini-seek").value = (audio.currentTime / audio.duration) * 100;
});
audio.addEventListener("ended", () => {
  if (state.autoplay) nextTrack();
  else { state.isPlaying = false; updatePlayButton(); }
});
audio.addEventListener("play", () => { state.isPlaying = true; updatePlayButton(); });
audio.addEventListener("pause", () => { state.isPlaying = false; updatePlayButton(); });
$("mini-seek").addEventListener("input", (e) => {
  if (audio.duration) audio.currentTime = (e.target.value / 100) * audio.duration;
});

// ---------- Equalizer (Web Audio API) ----------
const EQ_FREQS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
let audioCtx = null, sourceNode = null, eqNodes = [], analyser = null;

function initEqualizer() {
  if (audioCtx) return;
  audioCtx = new (window.AudioContext || window.webkitAudioContext)();
  sourceNode = audioCtx.createMediaElementSource(audio);
  analyser = audioCtx.createAnalyzer();
  analyser.fftSize = 256;
  eqNodes = EQ_FREQS.map((freq, i) => {
    const filter = audioCtx.createBiquadFilter();
    filter.type = "peaking";
    filter.frequency.value = freq;
    filter.Q.value = 1.0;
    filter.gain.value = state.eqGains[i] || 0;
    return filter;
  });
  let node = sourceNode;
  eqNodes.forEach(f => { node.connect(f); node = f; });
  node.connect(analyser);
  analyser.connect(audioCtx.destination);
}

function setEQBand(i, gain) {
  state.eqGains[i] = gain;
  localStorage.setItem("yaytm_eq", JSON.stringify(state.eqGains));
  if (eqNodes[i]) eqNodes[i].gain.value = gain;
  const el = document.querySelector(`.eq-band[data-i="${i}"] .gain`);
  if (el) el.textContent = `${gain} dB`;
}

function applyEQPreset(name) {
  const presets = {
    "Flat": [0,0,0,0,0,0,0,0,0,0],
    "Bass Boost": [8,6,4,2,0,0,0,0,0,0],
    "Treble Boost": [0,0,0,0,0,2,4,6,8,8],
    "Pop": [4,2,0,-2,-2,0,2,4,4,4],
    "Rock": [5,4,2,0,-1,1,3,5,5,4],
    "Jazz": [4,2,0,1,2,2,1,0,2,4],
    "Classical": [4,3,2,0,-1,-1,0,2,4,5],
    "Electronic": [6,4,2,0,-2,0,2,4,6,6],
  };
  const gains = presets[name] || presets["Flat"];
  state.eqPreset = name;
  state.eqGains = gains;
  localStorage.setItem("yaytm_eq", JSON.stringify(gains));
  eqNodes.forEach((f, i) => { f.gain.value = gains[i]; });
  renderEQBands();
  document.querySelectorAll(".eq-preset").forEach(el => el.classList.toggle("active", el.dataset.preset === name));
}

function renderEQBands() {
  const container = $("eq-bands");
  container.innerHTML = "";
  EQ_FREQS.forEach((freq, i) => {
    const band = document.createElement("div");
    band.className = "eq-band";
    band.dataset.i = i;
    band.innerHTML = `
      <label>${freq >= 1000 ? (freq/1000) + "k" : freq}</label>
      <input type="range" min="-12" max="12" step="1" value="${state.eqGains[i]}">
      <div class="gain">${state.eqGains[i]} dB</div>
    `;
    band.querySelector("input").addEventListener("input", (e) => setEQBand(i, parseFloat(e.target.value)));
    container.appendChild(band);
  });
}

// ---------- Downloads ----------
async function downloadTrack(track) {
  if (state.downloads.some(d => d.videoId === track.videoId)) return;
  const url = await getStreamURL(track.videoId);
  if (!url) return;
  try {
    const resp = await fetch(url);
    const blob = await resp.blob();
    const entry = { videoId: track.videoId, title: track.title, artist: track.artist, thumbnail: track.thumbnail, blob: null, size: blob.size, downloadedAt: Date.now() };
    // Store blob in IndexedDB for persistence
    await saveBlobToDB(track.videoId, blob);
    entry.blob = track.videoId;
    state.downloads.push(entry);
    localStorage.setItem("yaytm_downloads", JSON.stringify(state.downloads));
    renderDownloads();
    updateDownloadButtons();
  } catch (e) { console.error("Download failed:", e); }
}

async function saveBlobToDB(videoId, blob) {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open("yaytm-db", 1);
    req.onupgradeneeded = () => req.result.createObjectStore("blobs");
    req.onsuccess = () => {
      const tx = req.result.transaction("blobs", "readwrite");
      tx.objectStore("blobs").put(blob, videoId);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    };
    req.onerror = () => reject(req.error);
  });
}

async function getBlobFromDB(videoId) {
  return new Promise((resolve) => {
    const req = indexedDB.open("yaytm-db", 1);
    req.onsuccess = () => {
      const tx = req.result.transaction("blobs", "readonly");
      const get = tx.objectStore("blobs").get(videoId);
      get.onsuccess = () => resolve(get.result || null);
      get.onerror = () => resolve(null);
    };
    req.onerror = () => resolve(null);
  });
}

async function playDownloadedTrack(entry) {
  const blob = await getBlobFromDB(entry.videoId);
  if (!blob) return;
  const url = URL.createObjectURL(blob);
  const track = { videoId: entry.videoId, title: entry.title, artist: entry.artist, thumbnail: entry.thumbnail };
  state.currentTrack = track;
  $("mini-title").textContent = track.title;
  $("mini-artist").textContent = track.artist;
  $("mini-player").classList.remove("hidden");
  audio.src = url;
  await audio.play();
  state.isPlaying = true;
  updatePlayButton();
}

function renderDownloads() {
  const list = $("downloads-list");
  list.innerHTML = "";
  if (!state.downloads.length) {
    list.innerHTML = "<p style='color:var(--text-2);text-align:center;padding:20px'>No downloads yet. Tap the ⬇ button on any track.</p>";
    return;
  }
  state.downloads.forEach(entry => {
    const row = document.createElement("div");
    row.className = "track-row";
    row.dataset.videoId = entry.videoId;
    row.innerHTML = `
      <img class="track-art" src="${entry.thumbnail || ''}" alt="">
      <div class="track-info">
        <div class="track-title">${escapeHtml(entry.title)}</div>
        <div class="track-artist">${escapeHtml(entry.artist)}</div>
      </div>
      <button class="track-download" title="Delete">🗑</button>
    `;
    row.querySelector(".track-download").addEventListener("click", async (e) => {
      e.stopPropagation();
      state.downloads = state.downloads.filter(d => d.videoId !== entry.videoId);
      localStorage.setItem("yaytm_downloads", JSON.stringify(state.downloads));
      renderDownloads();
      updateDownloadButtons();
    });
    row.addEventListener("click", () => playDownloadedTrack(entry));
    list.appendChild(row);
  });
}

function updateDownloadButtons() {
  document.querySelectorAll(".track-download[data-video-id]").forEach(btn => {
    const vid = btn.dataset.videoId;
    btn.classList.toggle("downloaded", state.downloads.some(d => d.videoId === vid));
    btn.textContent = state.downloads.some(d => d.videoId === vid) ? "✓" : "⬇";
  });
}

// ---------- Local folder playback ----------
async function pickFolder() {
  if (!window.showDirectoryPicker) {
    alert("Folder picker not supported in this browser. Use Chrome/Edge on Android or desktop.");
    return;
  }
  try {
    const dir = await window.showDirectoryPicker();
    const tracks = [];
    for await (const [name, handle] of dir.entries()) {
      if (handle.kind === "file" && /\.(mp3|m4a|aac|wav|flac|ogg|caf|opus)$/i.test(name)) {
        const file = await handle.getFile();
        tracks.push({ videoId: `local-${name}`, title: name.replace(/\.[^.]+$/, ""), artist: "Local file", thumbnail: "", file });
      }
    }
    state.localTracks = tracks;
    renderLocalTracks();
  } catch (e) { /* user cancelled */ }
}

function renderLocalTracks() {
  const list = $("local-list");
  list.innerHTML = "";
  if (!state.localTracks.length) {
    list.innerHTML = "<p style='color:var(--text-2);text-align:center;padding:20px'>No local files. Tap 📁 Pick folder.</p>";
    return;
  }
  state.localTracks.forEach(track => {
    const row = document.createElement("div");
    row.className = "track-row";
    row.dataset.videoId = track.videoId;
    row.innerHTML = `
      <div class="track-art" style="display:flex;align-items:center;justify-content:center;font-size:24px">📁</div>
      <div class="track-info">
        <div class="track-title">${escapeHtml(track.title)}</div>
        <div class="track-artist">${escapeHtml(track.artist)}</div>
      </div>
    `;
    row.addEventListener("click", () => playLocalTrack(track));
    list.appendChild(row);
  });
}

async function playLocalTrack(track) {
  const url = URL.createObjectURL(track.file);
  state.currentTrack = track;
  $("mini-title").textContent = track.title;
  $("mini-artist").textContent = track.artist;
  $("mini-player").classList.remove("hidden");
  audio.src = url;
  await audio.play();
  state.isPlaying = true;
  updatePlayButton();
  updatePlayingRow();
}

// ---------- Rendering ----------
function escapeHtml(s) {
  const div = document.createElement("div");
  div.textContent = s;
  return div.innerHTML;
}

function renderTrackList(container, tracks, showDownload = true) {
  container.innerHTML = "";
  if (!tracks.length) {
    container.innerHTML = "<p style='color:var(--text-2);text-align:center;padding:20px'>No results.</p>";
    return;
  }
  tracks.forEach(track => {
    const row = document.createElement("div");
    row.className = "track-row";
    row.dataset.videoId = track.videoId;
    row.innerHTML = `
      <img class="track-art" src="${track.thumbnail || ''}" alt="">
      <div class="track-info">
        <div class="track-title">${escapeHtml(track.title)}</div>
        <div class="track-artist">${escapeHtml(track.artist)}</div>
      </div>
      ${track.duration ? `<div class="track-dur">${escapeHtml(track.duration)}</div>` : ""}
      ${showDownload ? `<button class="track-download" data-video-id="${track.videoId}" title="Download">⬇</button>` : ""}
    `;
    row.addEventListener("click", () => playTrack(track, tracks));
    if (showDownload) {
      const btn = row.querySelector(".track-download");
      btn.addEventListener("click", (e) => { e.stopPropagation(); downloadTrack(track); });
    }
    container.appendChild(row);
  });
  updateDownloadButtons();
}

// ---------- Tabs ----------
document.querySelectorAll(".tab").forEach(tab => {
  tab.addEventListener("click", () => {
    document.querySelectorAll(".tab").forEach(t => t.classList.remove("active"));
    tab.classList.add("active");
    document.querySelectorAll(".tab-panel").forEach(p => p.classList.remove("active"));
    $(`tab-${tab.dataset.tab}`).classList.add("active");
    if (tab.dataset.tab === "equalizer") initEqualizer();
  });
});

// ---------- Search ----------
let searchTimeout = null;
$("search-input").addEventListener("input", (e) => {
  clearTimeout(searchTimeout);
  const q = e.target.value.trim();
  if (!q) { $("search-results").innerHTML = ""; return; }
  searchTimeout = setTimeout(async () => {
    try {
      const results = await searchTracks(q);
      renderTrackList($("search-results"), results);
    } catch (e) { console.error(e); }
  }, 400);
});

// ---------- Home ----------
async function loadHome() {
  try {
    const results = await searchTracks("trending");
    renderTrackList($("home-list"), results.slice(0, 20));
  } catch (e) { console.error(e); }
}

// ---------- Settings ----------
$("settings-btn").addEventListener("click", () => $("settings-sheet").classList.remove("hidden"));
$("close-settings").addEventListener("click", () => $("settings-sheet").classList.add("hidden"));
$("accent-color").addEventListener("input", (e) => { state.accentColor = e.target.value; localStorage.setItem("yaytm_accent", state.accentColor); applyAccent(); });
$("bg-playback").addEventListener("change", (e) => { state.bgPlayback = e.target.checked; localStorage.setItem("yaytm_bg_playback", state.bgPlayback); });
$("autoplay").addEventListener("change", (e) => { state.autoplay = e.target.checked; localStorage.setItem("yaytm_autoplay", state.autoplay); });

// Preset colors
const presetColors = ["#f73333", "#ff8a00", "#ffd60a", "#34c759", "#00c7be", "#0a84ff", "#5e5ce6", "#bf5af2", "#ff375f", "#ffffff"];
const presetContainer = $("preset-colors");
presetColors.forEach(hex => {
  const btn = document.createElement("button");
  btn.className = "preset-color";
  btn.style.background = hex;
  btn.dataset.hex = hex.toLowerCase();
  btn.addEventListener("click", () => { state.accentColor = hex; localStorage.setItem("yaytm_accent", hex); applyAccent(); });
  presetContainer.appendChild(btn);
});

// ---------- Account ----------
$("account-btn").addEventListener("click", () => {
  $("account-status").textContent = state.cookie ? "Signed in" : "Not signed in";
  $("account-sheet").classList.remove("hidden");
});
$("close-account").addEventListener("click", () => $("account-sheet").classList.add("hidden"));
$("signout-btn").addEventListener("click", () => {
  state.cookie = "";
  localStorage.removeItem("yaytm_cookie");
  $("account-sheet").classList.add("hidden");
  $("signin-gate").classList.remove("hidden");
  $("main-app").classList.add("hidden");
});

// ---------- Sign-in ----------
$("signin-btn").addEventListener("click", () => {
  // Open music.youtube.com in a new tab so the user can sign in with Google
  window.open("https://music.youtube.com", "_blank");
  $("signin-status").innerHTML = "Sign in on the page that opened, then paste your cookie below.<br><br><textarea id=\"cookie-input\" rows=\"3\" placeholder=\"Paste __Secure-3PAPISID=...\" style=\"width:100%;padding:8px;border-radius:8px;border:1px solid var(--border);background:var(--bg-3);color:var(--text);font-size:13px\"></textarea><br><br><button id=\"cookie-submit\" class=\"btn-primary\">Save cookie</button>";
  $("cookie-submit").addEventListener("click", () => {
    const cookie = $("cookie-input").value.trim();
    if (cookie) {
      state.cookie = cookie;
      localStorage.setItem("yaytm_cookie", cookie);
      $("signin-gate").classList.add("hidden");
      $("main-app").classList.remove("hidden");
      loadHome();
    }
  });
});

// ---------- EQ presets ----------
const eqPresets = ["Flat", "Bass Boost", "Treble Boost", "Pop", "Rock", "Jazz", "Classical", "Electronic"];
const eqPresetContainer = $("eq-presets");
eqPresets.forEach(name => {
  const btn = document.createElement("button");
  btn.className = "eq-preset";
  btn.dataset.preset = name;
  btn.textContent = name;
  btn.addEventListener("click", () => applyEQPreset(name));
  eqPresetContainer.appendChild(btn);
});
$("eq-reset").addEventListener("click", () => applyEQPreset("Flat"));

// ---------- Folder picker ----------
$("pick-folder-btn").addEventListener("click", pickFolder);

// ---------- Mini player ----------
$("mini-play").addEventListener("click", togglePlay);

// ---------- Init ----------
function init() {
  applyAccent();
  $("bg-playback").checked = state.bgPlayback;
  $("autoplay").checked = state.autoplay;
  renderEQBands();
  renderDownloads();
  if (state.cookie) {
    $("signin-gate").classList.add("hidden");
    $("main-app").classList.remove("hidden");
    loadHome();
  }
}

// Register service worker for background playback + offline
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js").catch(() => {});
}

init();
