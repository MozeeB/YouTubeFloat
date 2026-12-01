# YouTubeFloat

A tiny macOS menu-bar app that plays a YouTube video in a floating window that
**stays visible when you swipe between desktops (Spaces) or into full-screen apps**.

## Run

```bash
./scripts/bundle.sh
open YouTubeFloat.app
```

On launch the player appears in the bottom-right corner with a short welcome note, and a ▶︎ icon appears
in the menu bar (there is no Dock icon by design). Click it → **Open URL…** (or **Open from Clipboard**).

Quick dev run with a link: `swift run YouTubeFloat "https://youtu.be/<id>"`

## Install from the DMG
Download `YouTubeFloat.dmg` from the latest release, open it and drag **YouTubeFloat** to **Applications**.
The app is not notarized by Apple, so the first launch is blocked: right-click the app → **Open** → **Open**
(or System Settings → Privacy & Security → **Open Anyway**).

## History
Every video you open is recorded. **History…** (⌘Y from the menu) opens a window listing them
newest-first with thumbnails, and a search box that filters by title or video ID as you type —
case- and accent-insensitive, so "cafe" finds "Café". Double-click or press Return to play an
entry, Delete to remove one, **Clear History…** to remove them all.

Titles come from YouTube's public oEmbed endpoint: one request per video carrying only the video
ID, with no cookies and no account attached. That is the only request the app makes on its own.
The list is stored as plain JSON in `~/Library/Application Support/YouTubeFloat/history.json`
and never leaves this Mac. Note that **Sign out of YouTube** clears cookies but deliberately
leaves the history alone — use **Clear History…** for that.

## Icon
`Resources/AppIcon.icns` is drawn by `scripts/make-icon.swift` via `scripts/make-icon.sh`;
`scripts/bundle.sh` regenerates it if it is missing.

## Sign in (recommended)
Signed out, YouTube often shows "Sign in to confirm you're not a bot". Choose **Sign in to YouTube…** from the
menu, sign in, then close that window. You stay signed in after restarting. **Sign out of YouTube** removes
the app's YouTube/Google cookies.

Google often refuses sign-in inside an app's own window. If that happens, use **Import login from Brave…**:
pick the Brave profile already signed in to YouTube and the app copies that session. Only YouTube/Google
cookies are copied, read from a temporary copy of Brave's database, and no cookie value is ever logged.
macOS asks you to allow access to Brave's Keychain key, because Brave encrypts the stored values.

## Menu
- Open URL… / Open from Clipboard
- Show / Hide Player
- Always on Top
- History… (⌘Y) / Clear History…
- Opacity 100 / 80 / 60 %
- Show in Dock
- Sign in to YouTube… / Sign out of YouTube
- Quit

## How it stays on screen
`FloatingPanel` is a non-activating `NSPanel` with
`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`
and `level = .floating`, so it joins every Space, can sit over full-screen apps,
and does not slide away during the swipe animation.

The player loads the normal `youtube.com/watch` page (so your sign-in applies) and injects a stylesheet
(`PlayerPageStyle.swift`) that hides everything except the video. If YouTube changes its page layout, that
stylesheet may need updating.

## Test
```bash
swift test
```
Requires macOS 14+ and Xcode / Swift 6.
