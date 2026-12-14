import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SpotifyModel.js" as SpotifyModel

// Spotify in the bar: what's playing, with play/pause on middle click, skip on
// scroll, and a card with art, progress and controls on left click. Works with
// the native client, spotifyd, spotify_player, ncspot and the
// open.spotify.com web app. Everything comes from MPRIS on the session bus;
// the plugin starts no processes and polls nothing while idle.
BarWidget {
  id: root
  moduleName: "io.github.jhavedk.spotify"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Settings (shell.json inline entry, see manifest barWidget.schema).
  readonly property int maxLabelWidth: Math.max(40, Math.min(600, Number(setting("maxLabelWidth", 180)) || 180))
  readonly property bool showArtist: setting("showArtist", true) !== false
  readonly property bool showWhenClosed: setting("showWhenClosed", true) !== false
  readonly property string launchCommand: String(setting("launchCommand", "") || "")

  // Player selection.
  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var toplevels: ToplevelManager.toplevels ? ToplevelManager.toplevels.values : []
  readonly property var webTitles: SpotifyModel.webappTitles(toplevels)
  property string stickyKey: ""
  // Matched by window title alone; never depends on stickyKey.
  readonly property var titleMatch: SpotifyModel.pick(players, webTitles, "")
  readonly property var player: SpotifyModel.pick(players, webTitles, stickyKey)

  // Remember a web-app player once its window title has matched, so it stays
  // selected while paused; forget it when the window closes.
  onTitleMatchChanged: if (titleMatch && !SpotifyModel.isNative(titleMatch)) stickyKey = SpotifyModel.playerKey(titleMatch)
  onWebTitlesChanged: if (webTitles.length === 0) stickyKey = ""
  Component.onCompleted: titleMatchChanged()

  readonly property bool hasPlayer: player !== null
  readonly property bool hasTrack: hasPlayer && (player.trackTitle || player.trackArtist) ? true : false
  readonly property bool isPlaying: hasPlayer && player.isPlaying
  readonly property string title: hasPlayer ? SpotifyModel.clip(player.trackTitle) : ""
  readonly property string artist: hasPlayer ? SpotifyModel.clip(player.trackArtist) : ""
  readonly property string album: hasPlayer ? SpotifyModel.clip(player.trackAlbum) : ""
  readonly property string label: title + (showArtist && artist ? "  ·  " + artist : "")

  readonly property bool shown: hasPlayer || showWhenClosed
  readonly property bool acceptsUnderFullscreen: true

  property bool popupOpen: false
  function close() { popupOpen = false }

  // Glyphs (Nerd Font, Material Design set).
  readonly property string glyphSpotify: "\u{F04C7}"
  readonly property string glyphPlay: "\u{F040A}"
  readonly property string glyphPause: "\u{F03E4}"
  readonly property string glyphPrevious: "\u{F04AE}"
  readonly property string glyphNext: "\u{F04AD}"
  readonly property string glyphShuffle: "\u{F049D}"
  readonly property string glyphShuffleOff: "\u{F049E}"
  readonly property string glyphRepeat: "\u{F0456}"
  readonly property string glyphRepeatOff: "\u{F0457}"
  readonly property string glyphRepeatOnce: "\u{F0458}"
  readonly property string glyphOpen: "\u{F03CC}"

  readonly property real padding: Style.space(7)

  visible: shown
  implicitWidth: !shown ? 0 : (vertical ? barSize : content.implicitWidth + padding * 2)
  implicitHeight: !shown ? 0 : (vertical ? glyph.implicitHeight + padding * 2 : barSize)

  function openSpotify() {
    if (player && player.canRaise) { player.raise(); return }
    var win = SpotifyModel.webappWindow(toplevels)
    if (win) { win.activate(); return }
    if (launchCommand !== "") { if (bar) bar.run(launchCommand); return }
    var entry = DesktopEntries.byId("spotify") || DesktopEntries.byId("Spotify")
      || DesktopEntries.heuristicLookup("spotify")
    if (entry) entry.execute()
    else Quickshell.execDetached(["omarchy-notification-send", "Spotify", strings.t("notInstalled")])
  }

  function togglePlaying() {
    if (player && (player.canTogglePlaying || player.canPlay || player.canPause)) player.togglePlaying()
  }

  function tooltipText() {
    if (!hasPlayer) return strings.t("tooltip.launch")
    if (!hasTrack) return strings.t("tooltip.idle")
    return SpotifyModel.neutralize(title + (artist ? " — " + artist : ""))
  }

  // Bar content. On a vertical bar only the glyph fits.
  Row {
    id: content
    spacing: Style.space(6)
    anchors.verticalCenter: parent.verticalCenter
    x: root.vertical ? (parent.width - width) / 2
      : root.fixedEdge === "start" ? root.padding
      : root.fixedEdge === "end" ? parent.width - width - root.padding
      : (parent.width - width) / 2

    Text {
      id: glyph
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: root.hasPlayer && root.isPlaying && root.vertical ? root.glyphPause : root.glyphSpotify
      // Dimmed while nothing is playing; the bar fades its own foreground,
      // so only the dimming animates here.
      property real dim: root.isPlaying ? 1 : 1.5
      color: Qt.darker(root.bar ? root.bar.barForeground : Commons.Color.foreground, dim)
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
      Behavior on dim {
        enabled: !root.bar || root.bar.foregroundAnimationEnabled
        NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
      }
    }

    Item {
      id: scrollClip
      visible: !root.vertical && root.hasTrack && root.title !== ""
      width: visible ? Math.min(Style.space(root.maxLabelWidth), labelText.implicitWidth) : 0
      height: glyph.height
      clip: true
      anchors.verticalCenter: parent.verticalCenter

      Text {
        id: labelText
        textFormat: Text.PlainText
        text: root.label
        color: root.bar ? root.bar.barForeground : Commons.Color.foreground
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter

        readonly property bool needsScroll: implicitWidth > scrollClip.width

        // Scrolling redraws the bar every frame, so it runs only while the
        // track plays on a bar that can actually be seen.
        NumberAnimation on x {
          id: scrollAnim
          running: labelText.needsScroll && root.isPlaying && root.visible && !!root.bar
            && !root.bar.barHidden && !root.bar.sessionLocked && !root.underFullscreen
            && !root.popupOpen && !root.vertical && !Style.reduceMotion
          onRunningChanged: if (!running) labelText.x = 0
          loops: Animation.Infinite
          duration: Style.duration(Math.max(6000, labelText.implicitWidth * 25))
          from: scrollClip.width
          to: -labelText.implicitWidth
          easing.type: Easing.Linear
        }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

    onClicked: function(mouse) {
      if (!root.hasPlayer) {
        root.openSpotify()
      } else if (mouse.button === Qt.MiddleButton) {
        root.togglePlaying()
      } else if (mouse.button === Qt.RightButton) {
        root.openSpotify()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
    onWheel: function(wheel) {
      if (!root.player) return
      if (wheel.angleDelta.y > 0 && root.player.canGoPrevious) root.player.previous()
      else if (wheel.angleDelta.y < 0 && root.player.canGoNext) root.player.next()
    }
    onEntered: if (root.bar) root.bar.showTooltip(root, root.tooltipText())
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  // MPRIS does not push position updates; ask for one each second, only
  // while the card is open and the track is playing.
  Timer {
    interval: 1000
    repeat: true
    running: root.popupOpen && root.isPlaying && root.player.positionSupported
    onTriggered: if (root.player) root.player.positionChanged()
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen && root.hasPlayer
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
    readonly property string fontName: root.bar ? root.bar.fontFamily : Style.font.family

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Row {
        width: parent.width
        spacing: Style.space(10)

        BorderSurface {
          id: artFrame
          width: Style.space(72)
          height: Style.space(72)
          radius: Style.spacing.labelGap
          color: Style.normalFillFor(popup.fg, Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", popup.fg, Commons.Color.accent)

          // Decoded at drawn size and only while the card shows.
          SizedImage {
            id: art
            anchors.fill: parent
            anchors.margins: Style.space(2)
            crop: true
            cache: false
            url: popup.visible && root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""
            visible: String(url) !== ""
          }

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            text: root.glyphSpotify
            color: popup.fg
            font.family: popup.fontName
            font.pixelSize: Style.font.displayLarge
          }
        }

        Column {
          width: parent.width - artFrame.width - parent.spacing
          spacing: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.title || strings.t("nothingPlaying")
            color: popup.fg
            font.family: popup.fontName
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            width: parent.width
            visible: text !== ""
            text: root.artist
            color: Qt.darker(popup.fg, 1.3)
            font.family: popup.fontName
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            width: parent.width
            visible: text !== ""
            text: root.album
            color: Qt.darker(popup.fg, 1.6)
            font.family: popup.fontName
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }
      }

      // Progress, seekable when the player allows it.
      Column {
        width: parent.width
        spacing: Style.space(2)
        visible: root.hasPlayer && root.player.lengthSupported && root.player.length > 0

        PanelSlider {
          id: progress
          width: parent.width
          bar: root.bar
          minimum: 0
          maximum: root.hasPlayer ? Math.max(1, root.player.length) : 1
          step: 1
          value: root.hasPlayer && root.player.positionSupported ? root.player.position : 0
          enabled: root.hasPlayer && root.player.canSeek
          onReleased: function(value) { if (root.player && root.player.canSeek) root.player.position = value }
        }

        Item {
          width: parent.width
          height: elapsed.implicitHeight
          // Elapsed sits under the start of the bar, total under the end,
          // in either reading direction.
          LayoutMirroring.enabled: false

          Text {
            id: elapsed
            textFormat: Text.PlainText
            anchors.left: parent.left
            text: SpotifyModel.formatTime(progress.liveValue)
            color: Qt.darker(popup.fg, 1.5)
            font.family: popup.fontName
            font.pixelSize: Style.font.caption
          }
          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: SpotifyModel.formatTime(progress.maximum)
            color: Qt.darker(popup.fg, 1.5)
            font.family: popup.fontName
            font.pixelSize: Style.font.caption
          }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(6)
        // Transport controls keep previous, play, next in every language.
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        Button {
          visible: root.hasPlayer && root.player.shuffleSupported
          iconText: root.hasPlayer && root.player.shuffle ? root.glyphShuffle : root.glyphShuffleOff
          tooltipText: strings.t("shuffle")
          active: root.hasPlayer && root.player.shuffle
          foreground: popup.fg
          onClicked: if (root.player) root.player.shuffle = !root.player.shuffle
        }

        Button {
          iconText: root.glyphPrevious
          tooltipText: strings.t("previous")
          foreground: popup.fg
          enabled: root.hasPlayer && root.player.canGoPrevious
          opacity: enabled ? 1 : 0.4
          onClicked: if (root.player) root.player.previous()
        }

        Button {
          iconText: root.isPlaying ? root.glyphPause : root.glyphPlay
          tooltipText: root.isPlaying ? strings.t("pause") : strings.t("play")
          foreground: popup.fg
          iconSize: Style.font.iconLarge
          horizontalPadding: Style.spacing.panelGap
          enabled: root.hasPlayer && (root.player.canTogglePlaying || root.player.canPlay || root.player.canPause)
          opacity: enabled ? 1 : 0.4
          onClicked: root.togglePlaying()
        }

        Button {
          iconText: root.glyphNext
          tooltipText: strings.t("next")
          foreground: popup.fg
          enabled: root.hasPlayer && root.player.canGoNext
          opacity: enabled ? 1 : 0.4
          onClicked: if (root.player) root.player.next()
        }

        Button {
          visible: root.hasPlayer && root.player.loopSupported
          iconText: !root.hasPlayer || root.player.loopState === MprisLoopState.None ? root.glyphRepeatOff
            : root.player.loopState === MprisLoopState.Track ? root.glyphRepeatOnce : root.glyphRepeat
          tooltipText: strings.t("repeat")
          active: root.hasPlayer && root.player.loopState !== MprisLoopState.None
          foreground: popup.fg
          onClicked: {
            if (!root.player) return
            var s = root.player.loopState
            root.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist
              : s === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
          }
        }
      }

      PanelSeparator { foreground: popup.fg }

      Button {
        width: parent.width
        text: strings.t("open")
        iconText: root.glyphOpen
        foreground: popup.fg
        onClicked: { root.close(); root.openSpotify() }
      }
    }
  }
}
