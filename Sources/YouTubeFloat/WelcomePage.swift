import Foundation

/// The placeholder shown in the panel before any video is opened, so the app is
/// visible and self-explanatory the moment it launches.
enum WelcomePage {
    static let html = """
    <!doctype html>
    <html>
    <head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
    <style>
      html, body { margin: 0; height: 100%; background: #16171b; overflow: hidden; }
      body {
        display: flex; flex-direction: column; gap: 10px;
        align-items: center; justify-content: center;
        font: 13px -apple-system, system-ui; color: #d8d9de; text-align: center;
        -webkit-user-select: none; user-select: none; padding: 16px;
      }
      .play {
        width: 0; height: 0; margin-bottom: 2px;
        border-left: 22px solid #fa4d55;
        border-top: 13px solid transparent; border-bottom: 13px solid transparent;
      }
      h1 { font-size: 15px; font-weight: 600; margin: 0; color: #fff; }
      p { margin: 0; line-height: 1.5; max-width: 320px; color: #9b9ca3; }
      kbd {
        background: #2b2d33; border-radius: 4px; padding: 1px 5px;
        font: 12px ui-monospace, monospace; color: #e6e7ea;
      }
    </style>
    <body>
      <div class="play"></div>
      <h1>YouTubeFloat is running</h1>
      <p>
        Click the play icon in the menu bar, then <kbd>Open from Clipboard</kbd>
        or <kbd>Open URL…</kbd> to start a video.
      </p>
      <p>Drag this window anywhere. It stays visible across desktops and full-screen apps.</p>
    </body>
    </html>
    """
}
