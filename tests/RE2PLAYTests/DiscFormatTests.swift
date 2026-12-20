import XCTest
@testable import RE2PLAY

final class DiscFormatTests: XCTestCase {
    func testMinimalRawDiscExtractsLogicalBytes() throws {
        let sectorSize = RE2DiscReader.sectorSize
        let dataStart = RE2DiscReader.userOffset
        var image = Data(repeating: 0, count: 19 * sectorSize)
        func byte(_ sector: Int, _ offset: Int, _ v: UInt8) {
            image[sector * sectorSize + dataStart + offset] = v
        }
        func bothEndian32(_ sector: Int, _ offset: Int, _ value: UInt32) {
            for i in 0..<4 {
                let octet = UInt8(truncatingIfNeeded: value >> (i * 8))
                byte(sector, offset + i, octet)
                byte(sector, offset + 7 - i, octet)
            }
        }
        byte(16, 0, 1)
        for (i, octet) in "CD001".utf8.enumerated() { byte(16, i + 1, octet) }
        byte(16, 6, 1)
        byte(16, 156, 34)
        bothEndian32(16, 158, 17)
        bothEndian32(16, 166, UInt32(RE2DiscReader.userSize))
        byte(16, 181, 2)

        let filename = Array("SAMPLE.BGM;1".utf8)
        let sample = Data([10, 20, 30, 40])
        byte(17, 0, UInt8(33 + filename.count + (filename.count % 2 == 0 ? 1 : 0)))
        bothEndian32(17, 2, 18)
        bothEndian32(17, 10, UInt32(sample.count))
        byte(17, 32, UInt8(filename.count))
        for (i, octet) in filename.enumerated() { byte(17, i + 33, octet) }
        for (i, octet) in sample.enumerated() { byte(18, i, octet) }

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let imageURL = tmp.appendingPathComponent("sample.bin")
        let dest = tmp.appendingPathComponent("Audio", isDirectory: true)
        try image.write(to: imageURL)
        XCTAssertTrue(RE2DiscReader.isMode2Image(url: imageURL))
        let result = try RE2DiscReader.extractDisc(from: imageURL, to: dest)
        XCTAssertEqual(result.bgmCount, 1)
        XCTAssertEqual(try Data(contentsOf: dest.appendingPathComponent("SAMPLE.BGM")), sample)
    }
}
