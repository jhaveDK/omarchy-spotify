.pragma library

// Pure helpers for picking the Spotify player out of every MPRIS player on
// the session bus. Kept free of QML types so tests/model.test.mjs can run
// them under Node.
//
// Two kinds of Spotify show up over MPRIS:
//   - native clients (spotify, spotifyd, spotify_player, ncspot) that name
//     themselves in their identity, desktop entry or bus name;
//   - the open.spotify.com web app, which plays through the browser and is
//     announced as "Chrome"/"Chromium"/"Firefox" with nothing Spotify in the
//     metadata. It is recognised by its window: the web app's window title
//     begins with the playing track's title.

var NATIVE_PATTERN = /spotify|ncspot/i
var WEBAPP_APP_ID = /open\.spotify\.com/i
var MAX_TEXT = 512

function clip(value) {
  var s = value === undefined || value === null ? "" : String(value)
  return s.length > MAX_TEXT ? s.slice(0, MAX_TEXT) : s
}

// Track metadata is untrusted. The shell's tooltip renders AutoText, which
// would treat "<img src=...>" as rich text and fetch it, so angle brackets
// and ampersands are swapped for look-alikes before text goes there.
function neutralize(value) {
  return clip(value).replace(/</g, "‹").replace(/>/g, "›").replace(/&/g, "＆")
}

function playerKey(player) {
  if (!player) return ""
  return clip(player.dbusName || player.uniqueId || player.identity || "")
}

function isNative(player) {
  if (!player) return false
  return NATIVE_PATTERN.test(String(player.identity || ""))
    || NATIVE_PATTERN.test(String(player.desktopEntry || ""))
    || NATIVE_PATTERN.test(String(player.dbusName || ""))
}

// Titles of every open Spotify web-app window.
function webappTitles(toplevels) {
  var out = []
  if (!toplevels) return out
  for (var i = 0; i < toplevels.length; i++) {
    var t = toplevels[i]
    if (t && WEBAPP_APP_ID.test(String(t.appId || ""))) out.push(clip(t.title))
  }
  return out
}

// The first Spotify web-app window, for focusing it.
function webappWindow(toplevels) {
  if (!toplevels) return null
  for (var i = 0; i < toplevels.length; i++) {
    var t = toplevels[i]
    if (t && WEBAPP_APP_ID.test(String(t.appId || ""))) return t
  }
  return null
}

function titleMatches(windowTitle, trackTitle) {
  var track = String(trackTitle || "").trim()
  if (track === "") return false
  return String(windowTitle || "").trim().indexOf(track) === 0
}

// Whether a browser player is currently playing for the Spotify web app.
// stickyKey keeps a player that was matched before while its window is still
// open: the web app's title stops naming the track when playback is paused.
function isWebapp(player, titles, stickyKey) {
  if (!player || isNative(player) || titles.length === 0) return false
  for (var i = 0; i < titles.length; i++) {
    if (titleMatches(titles[i], player.trackTitle)) return true
  }
  return stickyKey !== "" && playerKey(player) === stickyKey
}

// Pick the player to show: a playing one beats a paused one, and a native
// client beats the web app when both are in the same state.
function pick(players, titles, stickyKey) {
  var best = null
  var bestScore = -1
  for (var i = 0; i < (players ? players.length : 0); i++) {
    var p = players[i]
    var native = isNative(p)
    if (!native && !isWebapp(p, titles, stickyKey || "")) continue
    var score = (p.isPlaying ? 2 : 0) + (native ? 1 : 0)
    if (score > bestScore) { best = p; bestScore = score }
  }
  return best
}

function formatTime(seconds) {
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  var sec = s % 60
  var pad = function(n) { return n < 10 ? "0" + n : String(n) }
  return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : m + ":" + pad(sec)
}
