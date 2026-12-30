import XCTest
@testable import LumenUI

final class CommunityUpdateTests: XCTestCase {
    typealias Version = CommunityFeed.Version
    private func release(_ v: String, tag: String? = nil, draft: Bool = false, pre: Bool = false,
                         dmg: String? = nil, checksum: Bool = true, size: Int = 10) -> [String:Any] {
        var assets: [[String:Any]] = [["name":dmg ?? "Afterglow-\(v)-arm64.dmg","state":"uploaded","size":size]]
        if checksum { assets.append(["name":"SHA256SUMS","state":"uploaded","size":64]) }
        return ["tag_name":tag ?? "v"+v,"draft":draft,"prerelease":pre,"assets":assets,
                "html_url":"https://example.org/untrusted"]
    }
    private func compare(_ rows: [[String:Any]]) throws -> CommunityFeed.Result {
        try CommunityFeed.compare(JSONSerialization.data(withJSONObject:rows),installed:Version("0.5.1")!)
    }
    func testIgnoresOtherChannels() throws {
        XCTAssertEqual(try compare([]),.none)
        XCTAssertEqual(try compare([release("9.0.1",pre:true),release("9.0.2",draft:true),
            release("0.8.3",dmg:"Afterglow-Pro.dmg"),release("0.5.3",checksum:false),
            release("1.0.0",size:0),release("0.7.1",tag:"pro-v0.7.1")]),.none)
    }
    func testNumericOrderingAndFixedLink() throws {
        XCTAssertEqual(try compare([release("0.5.1"),release("0.5.0")]),.current)
        let result = try compare([release("0.5.9"),release("0.5.12"),release("0.5.2")])
        guard case .newer(let v) = result else { return XCTFail() }
        XCTAssertEqual(v.url.absoluteString,"https://github.com/Leslie0319/Afterglow/releases/tag/v0.5.12")
    }
    func testRateLimitDoesNotReportUpToDate() throws {
        let v = Version("0.5.1")!
        XCTAssertEqual(try CommunityFeed.response(Data(),status:403,remaining:"0",installed:v),.rateLimited)
        XCTAssertEqual(try CommunityFeed.response(Data(),status:429,remaining:nil,installed:v),.rateLimited)
        XCTAssertThrowsError(try CommunityFeed.response(Data(),status:403,remaining:nil,installed:v))
        XCTAssertThrowsError(try CommunityFeed.response(Data(),status:500,remaining:"0",installed:v))
        XCTAssertEqual(try CommunityFeed.response(Data("[]".utf8),status:200,remaining:"0",installed:v),.none)
    }

    func testRejectMalformedData() {
        for v in ["","1.2","01.2.3","1.0.0/../", "1.-2.3","1.2.3-rc1","1.2.3.4","1.2.+3"] {
            XCTAssertNil(Version(v))
        }
        XCTAssertThrowsError(try CommunityFeed.compare(Data("{}".utf8),installed:Version("1.2.3")!))
    }
}
