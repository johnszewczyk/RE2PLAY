import CryptoKit
import XCTest
@testable import RE2PLAY

final class InterruptClockTests: XCTestCase {
  func testRepeatedBranchAtBoundary() throws {
    var cpu = InterruptClock(cycle: 0, deadline: 320)
    let loop = [InterruptClock.Poll(flags: 1, cost: 13), .init(flags: 1, cost: 19)]
    let tick = try cpu.advance(bulk: 0, polls: loop, repeating: true, firmware: 10, callback: 5)
    XCTAssertEqual(tick.blank, 320)
    XCTAssertEqual(tick.driver, 335)
    // The same loop and workload with a one-cycle change at restore.
    cpu = InterruptClock(cycle: 0, deadline: 321)
    let later = try cpu.advance(bulk: 0, polls: loop, repeating: true, firmware: 10, callback: 5)
    XCTAssertEqual(later.blank, 333)
    XCTAssertEqual(later.driver, 348)
  }

  func testBlockedAndGeometryPolls() throws {
    var cpu = InterruptClock(cycle: 0, deadline: 100)
    let tick = try cpu.advance(bulk: 96, polls: [
      .init(flags: 0, cost: 7), .init(flags: 3, cost: 11), .init(flags: 1, cost: 64)
    ], repeating: false, firmware: 100, callback: 50)
    XCTAssertEqual(tick.blank, 103)
    XCTAssertEqual(tick.vector, 178)
    XCTAssertEqual(tick.dispatch, 278)
    XCTAssertEqual(cpu.cycle, 328)
    XCTAssertThrowsError(try cpu.advance(bulk: 1, polls: [], repeating: false, firmware: 0, callback: 0))
  }

  func testFullInterruptSchedules() throws {
    // Independent instruction counter, cpu.txt columns 2, 4 and 6.
    for street in [true, false] {
      let ticks = try InterruptClock.run(street: street).dropFirst()
      XCTAssertEqual(ticks.filter { $0.blank != $0.vector }.count, street ? 7 : 41)
      let text = ticks.map { "\($0.blank) \($0.vector) \($0.dispatch)\n" }.joined()
      let digest = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
      XCTAssertEqual(digest, street
        ? "428306ce6cabc11ddc6b7ad2121466e69132e42aae598ed7b57c8a83ec3f1f3a"
        : "9bbb04491ec3929cc4619ab4600156c32c5ec4baea9ae7dca9015abb3de40fcb")
    }
  }
}
