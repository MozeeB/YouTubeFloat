# YouTubeFloat

A tiny macOS menu-bar app that plays a YouTube video in a floating window that
**stays visible when you swipe between desktops (Spaces) or into full-screen apps**.

## Run

```bash
./scripts/bundle.sh
open YouTubeFloat.app
```

Click the ▶︎ icon in the menu bar → **Open URL…** (or **Open from Clipboard**) and paste a link.

Quick dev run with a link: `swift run YouTubeFloat "https://youtu.be/<id>"`

## Menu
- Open URL… / Open from Clipboard
- Show / Hide Player
- Always on Top
- Opacity 100 / 80 / 60 %
- Quit

## How it stays on screen
`FloatingPanel` is a non-activating `NSPanel` with
`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`
and `level = .floating`, so it joins every Space, can sit over full-screen apps,
and does not slide away during the swipe animation.

## Test
```bash
swift test
```
Requires macOS 14+ and Xcode / Swift 6.
