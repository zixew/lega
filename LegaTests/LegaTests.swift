import XCTest
@testable import Lega

final class BlurDetectorTests: XCTestCase {
    private func makeSolid(width: Int = 160, height: Int = 160, brightness: UInt8 = 128) -> [UInt8] {
        [UInt8](repeating: brightness, count: width * height)
    }

    private func makeGradient(width: Int = 160, height: Int = 160) -> [UInt8] {
        (0..<height).flatMap { y in
            (0..<width).map { x in UInt8(Double(x + y) / Double(width + height) * 255) }
        }
    }

    private func makeNoise(width: Int = 160, height: Int = 160) -> [UInt8] {
        (0..<width * height).map { _ in UInt8.random(in: 0...255) }
    }

    func testSolidImageIsBlurry() {
        let pixels = makeSolid()
        let v = BlurDetector.variance(pixels: pixels, width: 160, height: 160)
        XCTAssertLessThan(v, BlurDetector.threshold)
    }

    func testNoiseImageIsSharp() {
        let pixels = makeNoise()
        let v = BlurDetector.variance(pixels: pixels, width: 160, height: 160)
        XCTAssertGreaterThan(v, BlurDetector.threshold)
    }

    func testGradientIsSharp() {
        let pixels = makeGradient()
        let v = BlurDetector.variance(pixels: pixels, width: 160, height: 160)
        XCTAssertGreaterThan(v, BlurDetector.threshold)
    }

    func testTooSmallReturnsZero() {
        let pixels = [UInt8](repeating: 127, count: 4)
        let v = BlurDetector.variance(pixels: pixels, width: 2, height: 2)
        XCTAssertEqual(v, 0)
    }

    func testVeryDarkSolidNotCalledBlurry() {
        // dark frames are excluded by meanBrightness gate; variance alone is irrelevant
        // but the variance should still return low for a solid dark frame
        let pixels = makeSolid(brightness: 10)
        let v = BlurDetector.variance(pixels: pixels, width: 160, height: 160)
        XCTAssertLessThan(v, BlurDetector.threshold)
    }
}

final class DuplicateGrouperTests: XCTestCase {
    func testEmptyInput() {
        let groups = SimilarityGrouper.group(count: 0, time: { _ in 0 }, distance: { _, _ in 0 }, threshold: 0.3, window: 60)
        XCTAssertTrue(groups.isEmpty)
    }

    func testSingleItemNoGroup() {
        let groups = SimilarityGrouper.group(count: 1, time: { _ in 0 }, distance: { _, _ in 0 }, threshold: 0.3, window: 60)
        XCTAssertTrue(groups.isEmpty)
    }

    func testTwoCloseItemsGroup() {
        let times: [TimeInterval] = [0, 10]
        let groups = SimilarityGrouper.group(
            count: 2, time: { times[$0] },
            distance: { _, _ in 0.1 },
            threshold: 0.3, window: 60
        )
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].count, 2)
    }

    func testTwoFarApartItemsNoGroup() {
        let times: [TimeInterval] = [0, 7200]
        let groups = SimilarityGrouper.group(
            count: 2, time: { times[$0] },
            distance: { _, _ in 0.1 },
            threshold: 0.3, window: 60
        )
        XCTAssertTrue(groups.isEmpty)
    }

    func testHighDistanceNoGroup() {
        let times: [TimeInterval] = [0, 5]
        let groups = SimilarityGrouper.group(
            count: 2, time: { times[$0] },
            distance: { _, _ in 0.9 },
            threshold: 0.3, window: 60
        )
        XCTAssertTrue(groups.isEmpty)
    }

    func testThreeItemsTwoGroups() {
        // items 0,1 are close; item 2 is far away
        let times: [TimeInterval] = [0, 5, 7200]
        let groups = SimilarityGrouper.group(
            count: 3, time: { times[$0] },
            distance: { a, b in a == 0 && b == 1 ? 0.1 : 0.9 },
            threshold: 0.3, window: 60
        )
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0], [0, 1])
    }
}

final class ContactMatcherTests: XCTestCase {
    private func contact(id: String = UUID().uuidString, name: String = "", phones: [String] = [], emails: [String] = []) -> ContactInfo {
        ContactInfo(id: id, name: name, phones: phones, emails: emails, organization: "")
    }

    func testNoContacts() {
        XCTAssertTrue(ContactMatcher.duplicateGroups([]).isEmpty)
    }

    func testSamePhoneGroups() {
        let a = contact(name: "Ana", phones: ["+62 812-3456-7890"])
        let b = contact(name: "Ana", phones: ["0812 3456 7890"])
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].count, 2)
    }

    func testSameEmailGroups() {
        let a = contact(emails: ["hello@example.com"])
        let b = contact(emails: ["HELLO@EXAMPLE.COM"])
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertEqual(groups.count, 1)
    }

    func testDifferentContactsDoNotGroup() {
        let a = contact(name: "Budi", phones: ["08111"])
        let b = contact(name: "Sari", phones: ["08222"])
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertTrue(groups.isEmpty)
    }

    func testEmptyContactsExcluded() {
        let a = contact()
        let b = contact()
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertTrue(groups.isEmpty)
    }

    func testSameNameGroups() {
        let a = contact(name: "Reza Pratama")
        let b = contact(name: "Reza Pratama")
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertEqual(groups.count, 1)
    }

    func testShortPhoneSkipped() {
        let a = contact(phones: ["123"])
        let b = contact(phones: ["123"])
        // phones with fewer than 6 digits are not keys, so only an empty contact - no group
        let groups = ContactMatcher.duplicateGroups([a, b])
        XCTAssertTrue(groups.isEmpty)
    }

    func testNormalizedPhone() {
        // last 9 digits: 628129990000 → 129990000; 08129990000 → 129990000 (same key → match)
        XCTAssertEqual(ContactMatcher.normalizedPhone("+62 812-999-0000"), "129990000")
        XCTAssertEqual(ContactMatcher.normalizedPhone("0812 999 0000"), "129990000")
        XCTAssertNil(ContactMatcher.normalizedPhone("12345"))
    }
}

final class StorageSnapshotTests: XCTestCase {
    func testReadDoesNotCrash() {
        let snap = StorageSnapshot.read()
        XCTAssertGreaterThanOrEqual(snap.total, 0)
        XCTAssertGreaterThanOrEqual(snap.available, 0)
        XCTAssertGreaterThanOrEqual(snap.used, 0)
        XCTAssertLessThanOrEqual(snap.used, snap.total)
    }
}

final class FormatTests: XCTestCase {
    func testFormatsKB() {
        let result = Format.bytes(512 * 1024)
        XCTAssertFalse(result.isEmpty)
    }

    func testFormatsGB() {
        let result = Format.bytes(2 * 1024 * 1024 * 1024)
        XCTAssertTrue(result.contains("GB") || result.contains("gb"), result)
    }
}

final class DarkPhotoDetectorTests: XCTestCase {
    func testDarkPhotoLuminance() {
        let width = 32
        let height = 32
        var rawData = [UInt8](repeating: 10, count: width * height * 4) // very dark
        for i in stride(from: 3, to: rawData.count, by: 4) {
            rawData[i] = 255 // alpha
        }

        guard let ctx = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ), let cg = ctx.makeImage() else {
            XCTFail("Failed to make CGImage")
            return
        }

        XCTAssertTrue(DarkPhotoDetector.isDark(cg))
    }

    func testBrightPhotoLuminance() {
        let width = 32
        let height = 32
        var rawData = [UInt8](repeating: 220, count: width * height * 4) // bright
        for i in stride(from: 3, to: rawData.count, by: 4) {
            rawData[i] = 255
        }

        guard let ctx = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ), let cg = ctx.makeImage() else {
            XCTFail("Failed to make CGImage")
            return
        }

        XCTAssertFalse(DarkPhotoDetector.isDark(cg))
    }
}

final class ScanHistoryStoreTests: XCTestCase {
    @MainActor
    func testScanHistoryCapacity() {
        let store = ScanHistoryStore.shared
        store.clear()
        
        for i in 1...10 {
            var result = ScanResult()
            result.cleanup[.blurry] = [MediaItem(id: "id_\(i)", bytes: Int64(i * 1000), date: Date(), isFavorite: false)]
            store.record(result)
        }
        
        XCTAssertEqual(store.records.count, 7, "Should not keep more than 7 records")
        XCTAssertEqual(store.sparklinePoints().count, 7)
    }

    @MainActor
    func testScanHistoryEmptyReclaimable() {
        let store = ScanHistoryStore.shared
        store.clear()
        
        let result = ScanResult.empty
        store.record(result)
        
        XCTAssertEqual(store.records.count, 1)
        XCTAssertEqual(store.records.first?.reclaimableBytes, 0)
    }
}

final class StorageAndFormatTests: XCTestCase {
    func testByteFormatting() {
        XCTAssertEqual(Format.bytes(1024), "1 KB")
        XCTAssertEqual(Format.bytes(1024 * 1024), "1 MB")
        XCTAssertEqual(Format.bytes(1024 * 1024 * 1024), "1 GB")
    }

    func testStorageSnapshotCalculations() {
        let snap = StorageSnapshot(total: 1000, available: 400)
        XCTAssertEqual(snap.used, 600)
        
        let snapZero = StorageSnapshot(total: 0, available: 0)
        XCTAssertEqual(snapZero.used, 0)
    }
}
