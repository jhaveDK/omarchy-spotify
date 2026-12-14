# Spotify for Omarchy

A bar widget for the Omarchy shell that shows what's playing on Spotify and lets you control it without leaving the bar.

- Shows the track title and artist, which scroll while playing when they don't fit. On a vertical bar it shows only the icon.
- Opens a card with album art, a progress bar you can drag to seek, previous/play/next buttons, and shuffle and repeat when the player supports them.
- Works with the native Spotify client, spotifyd, spotify_player, ncspot, and the `open.spotify.com` web app (for example Omarchy's Spotify web app).
- Follows the current Omarchy theme, transparent bars and the UI language (English and Danish are included). Other languages fall back to English.
- Runs inside `omarchy-shell`. It starts no processes, does no network access and doesn't poll while idle. It reads everything from MPRIS on the session bus.

## Requirements

- Omarchy 4.5 or newer (built and tested on 4.6.1)
- One Spotify player that speaks MPRIS: the native `spotify` client, `spotifyd`, `spotify_player`, `ncspot`, or the Spotify web app in a Chromium-based browser

The plugin needs no other dependencies.

## Install

From a git repository:

```bash
omarchy plugin add https://github.com/jhaveDK/omarchy-spotify
omarchy bar put io.github.jhavedk.spotify --section centerEnd
```

From a local copy:

```bash
cp -r omarchy-spotify ~/.config/omarchy/plugins/io.github.jhavedk.spotify
omarchy plugin validate ~/.config/omarchy/plugins/io.github.jhavedk.spotify
omarchy-shell shell rescanPlugins
omarchy bar put io.github.jhavedk.spotify --section centerEnd
```

`defaultSection` is `centerEnd`. You can use any section instead: `left`, `centerBegin`, `center`, `centerEnd`, `tray` or `right`.

## Usage

| Action on the widget | Result |
|---|---|
| Left click | Open or close the card |
| Middle click | Play or pause |
| Right click | Focus Spotify |
| Scroll up / down | Previous / next track |
| Click while Spotify is closed | Start Spotify |

## Settings

Set these in the bar settings, or inline on the widget's entry in `~/.config/omarchy/shell.json`:

| Key | Default | Meaning |
|---|---|---|
| `maxLabelWidth` | `180` | Widest the title gets before it scrolls (40–600) |
| `showArtist` | `true` | Show the artist after the title |
| `showWhenClosed` | `true` | Keep an icon in the bar that starts Spotify when no player is running |
| `launchCommand` | `""` | Command that starts Spotify. When empty, the plugin uses the `spotify` desktop entry |

## How the web app is detected

The browser reports the web app's player as "Chrome" or "Chromium", and nothing in its metadata says Spotify. The plugin recognizes it because the `open.spotify.com` window's title begins with the playing track's title. Once matched, the player stays selected while paused, until that window closes. Media in other tabs and windows is ignored.

## Development

```bash
node --test tests/
omarchy plugin validate .
omarchy agent look plugin .

# qmllint: Quickshell serves the shell root as the `qs` module, so map it first.
# .qmllint.ini carries the same settings omarchy-shell lints itself with.
lintroot=$(mktemp -d) && ln -s "$OMARCHY_PATH/shell" "$lintroot/qs"
/usr/lib/qt6/bin/qmllint -I "$lintroot" -I "$OMARCHY_PATH/shell" *.qml
rm -rf "$lintroot"
```

## Removal

```bash
omarchy plugin remove io.github.jhavedk.spotify   # takes it off the bar and deletes the folder
```

The plugin leaves no files anywhere else.

## License

MIT, see [LICENSE](LICENSE).
