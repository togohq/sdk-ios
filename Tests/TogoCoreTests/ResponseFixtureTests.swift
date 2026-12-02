import Foundation
import XCTest

@testable import TogoCore

/// The shared response fixture, `scenarios/fixtures/responses.json`: every
/// answer an upload can get, and the outcome every SDK owes it. The browser,
/// Node, Android and .NET suites loop over the same file. This SDK's transport
/// answers every redirect rather than following it, so a case's redirect
/// reaches the engine as the redirect, and it is the engine that follows a
/// same-host 307 or 308.
final class ResponseFixtureTests: XCTestCase {
  static let endpointHost = "in.example.test"
  static let moved = "/moved/v1/events"
  static let elsewhere = "/elsewhere/v1/events"
  static let otherPort = "/other-port/v1/events"

  func fixture() throws -> JSONValue {
    let package = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // TogoCoreTests
      .deletingLastPathComponent()  // Tests
      .deletingLastPathComponent()  // the package
    // `scenarios/` inside the package where it is its own repository, else beside it.
    let own = package.appendingPathComponent("scenarios/fixtures/responses.json")
    let url =
      FileManager.default.fileExists(atPath: own.path)
      ? own
      : package.deletingLastPathComponent().appendingPathComponent(
        "scenarios/fixtures/responses.json")
    return try JSONValue.parse(try Data(contentsOf: url))
  }

  func testEachAnswerGetsTheOutcomeEverySdkOwesIt() throws {
    let fixture = try fixture()
    let cases = fixture["cases"]?.arrayValue ?? []
    // A moved or emptied file would otherwise make every case below vanish and pass.
    XCTAssertGreaterThanOrEqual(cases.count, 15)
    XCTAssertEqual(fixture["maxRedirects"]?.int64Value, Int64(TogoEngine.maxRedirects))
    for c in cases { try check(c) }
  }

  func check(_ c: JSONValue) throws {
    let name = c["name"]!.stringValue!
    let response = c["response"]!
    let expected = c["expect"]?["byTransport"]?["refuses"] ?? c["expect"]!
    let outcome = expected["outcome"]!.stringValue!
    // Twice, so "warns once" is warning once over two such answers.
    let times = outcome == "retry" ? 2 : 1

    let h = Harness()
    var attempts: [Int] = []  // indexes into network.sent of uploads to the endpoint itself
    h.network.respond = { url in
      let index = h.network.urls.count - 1
      if url.path == Self.moved {
        return response["loop"] == .bool(true)
          ? Self.redirect(307, "https://\(Self.endpointHost)\(Self.moved)")
          : TransportResponse(status: Int(response["then"]!.int64Value!), body: Data("{}".utf8))
      }
      if url.path == Self.elsewhere || url.path == Self.otherPort {
        return TransportResponse(status: Int(response["then"]!.int64Value!), body: Data("{}".utf8))
      }
      attempts.append(index)
      if attempts.count > times { return TransportResponse(status: 202, body: Data("{}".utf8)) }
      if response["thrown"] == .bool(true) { return TransportResponse(status: nil) }
      if let status = response["redirect"]?.int64Value {
        let to: String
        switch response["to"]?.stringValue {
        case "same-host": to = "https://\(Self.endpointHost)\(Self.moved)"
        case "same-host-other-port": to = "https://\(Self.endpointHost):8443\(Self.otherPort)"
        default: to = "https://elsewhere.example\(Self.elsewhere)"
        }
        return Self.redirect(Int(status), to)
      }
      return TransportResponse(
        status: Int(response["status"]!.int64Value!),
        retryAfterSeconds: response["retryAfter"]?.int64Value.map(Double.init), body: Data("{}".utf8))
    }

    h.engine.track("song_played", properties: ["level": "3"])
    h.flush()
    h.flush()
    h.flush()
    let uploads = attempts.map { eventIds(h.network.sent[$0]) }
    guard let first = uploads.first, !first.isEmpty else {
      return XCTFail("\(name): nothing was uploaded")
    }

    switch outcome {
    case "delivered":
      XCTAssertEqual(uploads.count, 1, "\(name)")
      XCTAssertTrue(h.sink.errors.isEmpty, "\(name)")
      XCTAssertEqual(h.engine.queuedCount, 0, "\(name)")
    case "retry":
      // The case's answer twice, then 202, and nothing after it.
      XCTAssertEqual(uploads.count, 3, "\(name)")
      XCTAssertEqual(uploads.last, first, "\(name): the same eventIds")
      XCTAssertTrue(h.sink.errors.isEmpty, "\(name): nothing is lost, so no onError")
      XCTAssertEqual(h.engine.queuedCount, 0, "\(name)")
      if expected["warns"] == .bool(true) {
        XCTAssertEqual(h.sink.logs.filter { $0.contains("not 202") }.count, 1, "\(name): said once")
      }
    case "drop":
      XCTAssertEqual(uploads.count, 1, "\(name)")
      XCTAssertEqual(h.sink.errors.map(\.code.rawValue), [expected["error"]!.stringValue!], "\(name)")
      XCTAssertEqual(h.sink.errors.first?.eventIds, first, "\(name)")
      XCTAssertEqual(h.engine.queuedCount, 0, "\(name)")
    case "disable":
      XCTAssertEqual(uploads.count, 1, "\(name)")
      XCTAssertEqual(h.sink.errors.map(\.code.rawValue), [expected["error"]!.stringValue!], "\(name)")
      XCTAssertEqual(h.engine.queuedCount, first.count, "\(name): kept on the device")
    default:
      XCTFail("no outcome for \"\(name)\"")
    }
  }

  /// A 308 from https to http on the same host is never followed: the write
  /// key does not leave https, even for the same host.
  func testHttpsIsNeverFollowedToHttp() {
    let h = Harness()
    h.network.answers = [Self.redirect(308, "http://\(Self.endpointHost)/plain/v1/events")]
    h.engine.track("a")
    h.flush()
    XCTAssertEqual(h.network.urls.map(\.path), ["/v1/events"])
    XCTAssertEqual(h.engine.queuedCount, 2, "kept")
  }

  /// Consent withdrawn while an upload was out: its redirect is not followed,
  /// because following it would be a new request carrying the withdrawn
  /// visitor's events.
  func testARedirectIsNotFollowedOnceConsentIsWithdrawn() {
    let h = Harness()
    h.network.holds = true
    h.engine.track("a")
    h.flush()
    h.engine.setConsent(.denied)
    h.network.holds = false
    h.network.answer(Self.redirect(307, "https://\(Self.endpointHost)\(Self.moved)"))
    XCTAssertEqual(h.network.urls.map(\.path), ["/v1/events"])
  }

  static func redirect(_ status: Int, _ location: String) -> TransportResponse {
    TransportResponse(status: status, location: location)
  }

  func eventIds(_ batch: JSONValue) -> [String] {
    batch["events"]!.arrayValue!.map { $0["eventId"]!.stringValue! }
  }
}
