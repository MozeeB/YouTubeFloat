import XCTest
@testable import YouTubeFloatCore

final class YouTubeURLParserTests: XCTestCase {
    private let id = "dQw4w9WgXcQ"

    // MARK: - Acceptance criterion 1: supported link shapes

    func testSupportedLinkShapesReturnVideoID() {
        let inputs = [
            "https://www.youtube.com/watch?v=\(id)",
            "https://youtube.com/watch?v=\(id)&list=PL123&index=2",
            "http://m.youtube.com/watch?v=\(id)",
            "https://music.youtube.com/watch?v=\(id)",
            "https://youtu.be/\(id)",
            "https://www.youtube.com/shorts/\(id)",
            "https://www.youtube.com/embed/\(id)",
            "https://www.youtube-nocookie.com/embed/\(id)",
            "https://www.youtube.com/live/\(id)",
            "www.youtube.com/watch?v=\(id)",
            "youtu.be/\(id)",
            "youtu.be/\(id)?si=abc&u=http://x",
            "HTTPS://WWW.YOUTUBE.COM/watch?v=\(id)",
            "  https://youtu.be/\(id)  \n",
            id,
        ]
        for input in inputs {
            XCTAssertEqual(
                YouTubeURLParser.parse(input),
                VideoRequest(id: id, startSeconds: 0),
                "input: \(input)"
            )
        }
    }

    // MARK: - Acceptance criterion 2: start time

    func testStartTimeFormats() {
        let cases: [(String, Int)] = [
            ("https://youtu.be/\(id)?t=90", 90),
            ("https://youtu.be/\(id)?t=90s", 90),
            ("https://www.youtube.com/watch?v=\(id)&t=1m30s", 90),
            ("https://www.youtube.com/watch?v=\(id)&t=1h2m3s", 3723),
            ("https://www.youtube.com/embed/\(id)?start=45", 45),
            ("HTTPS://YOUTU.BE/\(id)?t=1M30S", 90),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(YouTubeURLParser.parse(input)?.startSeconds, expected, "input: \(input)")
        }
    }

    func testGarbageStartTimeFallsBackToZero() {
        let inputs = [
            "https://youtu.be/\(id)?t=abc",
            "https://youtu.be/\(id)?t=-5",
            "https://youtu.be/\(id)?t=",
            "https://youtu.be/\(id)?t=999999999999999999h",
            "https://youtu.be/\(id)?t=1x30s",
        ]
        for input in inputs {
            XCTAssertEqual(YouTubeURLParser.parse(input)?.startSeconds, 0, "input: \(input)")
        }
    }

    // MARK: - Acceptance criterion 3: invalid input

    func testInvalidInputReturnsNil() {
        let inputs = [
            "",
            "   ",
            "hello world",
            "https://vimeo.com/123456",
            "https://example.com/watch?v=\(id)",
            "https://www.youtube.com/watch?v=short",
            "https://www.youtube.com/watch?v=\(id)TOOLONG",
            "https://www.youtube.com/watch?v=dQw4w9WgX!Q",
            "https://www.youtube.com/",
            "https://youtu.be/",
            "https://evil-youtube.com/watch?v=\(id)",
        ]
        for input in inputs {
            XCTAssertNil(YouTubeURLParser.parse(input), "input: \(input)")
        }
    }
}
