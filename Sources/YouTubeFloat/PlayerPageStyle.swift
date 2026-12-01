import WebKit

/// Stylesheet injected into the YouTube watch page so only the video player shows,
/// filling the panel. Selectors target YouTube's current layout and may need updating
/// if YouTube redesigns the page.
enum PlayerPageStyle {
    private static let css = """
    ytd-masthead, #masthead-container, #secondary, #below, #comments, #related,
    ytd-watch-metadata, tp-yt-app-drawer, ytd-mini-guide-renderer, #guide,
    ytd-popup-container { display: none !important; }
    html, body, ytd-app { overflow: hidden !important; background: #000 !important; }
    /* Ancestors must not create a containing block, or position: fixed is trapped inside them. */
    ytd-app, ytd-page-manager, ytd-watch-flexy, #columns, #primary, #primary-inner,
    #player, #player-container-outer, #player-container-inner, #player-container, #ytd-player {
      contain: none !important; transform: none !important; filter: none !important;
    }
    #movie_player {
      position: fixed !important; inset: 0 !important;
      width: 100vw !important; height: 100vh !important; z-index: 2147483000 !important;
    }
    """

    /// Adds the stylesheet as early as possible and nudges YouTube to re-measure the player.
    private static let source = """
    (() => {
      const style = document.createElement('style');
      style.textContent = \(jsStringLiteral(css));
      (document.head || document.documentElement).appendChild(style);
      const nudge = () => window.dispatchEvent(new Event('resize'));
      window.addEventListener('load', nudge);
      setTimeout(nudge, 1500);
    })();
    """

    @MainActor
    static func userScript() -> WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
    }

    /// Encodes a constant Swift string as a JavaScript string literal.
    private static func jsStringLiteral(_ text: String) -> String {
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
        return "`\(escaped)`"
    }
}
