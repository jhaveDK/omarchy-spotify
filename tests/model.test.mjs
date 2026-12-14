// Run: node --test tests/
// Loads SpotifyModel.js (a QML .pragma library) as plain JavaScript.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const src = readFileSync(new URL("../SpotifyModel.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const M = new Function(src + "; return { clip, neutralize, playerKey, isNative, webappTitles, webappWindow, titleMatches, isWebapp, pick, formatTime }")()

const chrome = (title, playing = true, bus = "org.mpris.MediaPlayer2.chromium.instance1") =>
  ({ identity: "Chrome", desktopEntry: "google-chrome", dbusName: bus, trackTitle: title, isPlaying: playing })
const native = (playing = false) =>
  ({ identity: "Spotify", desktopEntry: "spotify", dbusName: "org.mpris.MediaPlayer2.spotify", trackTitle: "Song", isPlaying: playing })
const webWin = (title) => ({ appId: "chrome-open.spotify.com__-Default", title })

test("native clients are recognised", () => {
  assert.ok(M.isNative(native()))
  assert.ok(M.isNative({ identity: "ncspot" }))
  assert.ok(M.isNative({ dbusName: "org.mpris.MediaPlayer2.spotifyd" }))
  assert.ok(!M.isNative(chrome("x")))
})

test("web app player is matched by window title", () => {
  const titles = M.webappTitles([webWin("Heal the World • Michael Jackson"), { appId: "firefox", title: "Heal the World" }])
  assert.deepEqual(titles, ["Heal the World • Michael Jackson"])
  assert.ok(M.pick([chrome("Heal the World")], titles, ""))
  assert.equal(M.pick([chrome("Some YouTube video")], titles, ""), null)
})

test("no web window means no browser player", () => {
  assert.equal(M.pick([chrome("Heal the World")], [], "org.mpris.MediaPlayer2.chromium.instance1"), null)
})

test("paused web player stays selected via sticky key", () => {
  const p = chrome("Heal the World", false)
  assert.equal(M.pick([p], ["Spotify – Web Player"], p.dbusName), p)
})

test("playing beats paused, native beats web at equal state", () => {
  const web = chrome("A")
  const nat = native(false)
  assert.equal(M.pick([nat, web], ["A • B"], ""), web)
  const nat2 = native(true)
  assert.equal(M.pick([web, nat2], ["A • B"], ""), nat2)
})

test("empty track title never matches", () => {
  assert.ok(!M.titleMatches("Anything", ""))
})

test("markup-shaped metadata is neutralized for the tooltip", () => {
  const out = M.neutralize('<img src="https://example.invalid/tracker">&amp;')
  assert.ok(!/[<>&]/.test(out))
})

test("long strings are clipped", () => {
  assert.equal(M.clip("x".repeat(5000)).length, 512)
})

test("time formatting", () => {
  assert.equal(M.formatTime(0), "0:00")
  assert.equal(M.formatTime(385.75), "6:25")
  assert.equal(M.formatTime(3725), "1:02:05")
  assert.equal(M.formatTime(NaN), "0:00")
})
