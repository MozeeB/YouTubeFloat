import Foundation
import Testing
@testable import YouTubeFloatCore

@Suite("OEmbed")
struct OEmbedTests {
    private let id = "dQw4w9WgXcQ"

    @Test("Builds a lookup URL carrying only the video id")
    func buildsRequestURL() throws {
        let url = try #require(OEmbed.requestURL(forVideoID: id))
        #expect(url.scheme == "https")
        #expect(url.host == "www.youtube.com")
        #expect(url.path == "/oembed")
        let query = url.query ?? ""
        #expect(query.contains(id))
        #expect(query.contains("format=json"))
    }

    @Test("Refuses to build a URL for anything that is not a video id", arguments: [
        "", "short", "../../etc/passwd", "\"><script>", "dQw4w9WgXcQEXTRA",
    ])
    func refusesInvalidID(badID: String) {
        #expect(OEmbed.requestURL(forVideoID: badID) == nil)
    }

    @Test("Reads the title and thumbnail from a response")
    func readsDetails() throws {
        let json = """
        {"title":"Me at the zoo","thumbnail_url":"https://i.ytimg.com/vi/x/hq.jpg","author_name":"jawed"}
        """
        let details = try #require(OEmbed.details(fromJSON: Data(json.utf8)))
        #expect(details.title == "Me at the zoo")
        #expect(details.thumbnailURL == "https://i.ytimg.com/vi/x/hq.jpg")
    }

    @Test("Accepts a response with no thumbnail")
    func readsTitleOnly() throws {
        let details = try #require(OEmbed.details(fromJSON: Data(#"{"title":"Only a title"}"#.utf8)))
        #expect(details.title == "Only a title")
        #expect(details.thumbnailURL == nil)
    }

    @Test("Returns nothing for a response it cannot use", arguments: [
        "not json", "{}", #"{"title":""}"#, "[]", #"{"title":123}"#,
    ])
    func rejectsUnusableResponse(body: String) {
        #expect(OEmbed.details(fromJSON: Data(body.utf8)) == nil)
    }
}
