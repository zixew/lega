import CoreGraphics
import Foundation

enum BlurDetector {
    /// Variance of the Laplacian over a small grayscale copy. Low variance means few edges.
    static func laplacianVariance(of image: CGImage, side: Int = 160) -> Double? {
        let width = side, height = side
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        return variance(pixels: pixels, width: width, height: height)
    }

    static func variance(pixels: [UInt8], width: Int, height: Int) -> Double {
        guard width > 2, height > 2 else { return 0 }
        var sum = 0.0, sumSquares = 0.0, count = 0.0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let i = y * width + x
                let value = 4 * Double(pixels[i])
                    - Double(pixels[i - 1]) - Double(pixels[i + 1])
                    - Double(pixels[i - width]) - Double(pixels[i + width])
                sum += value
                sumSquares += value * value
                count += 1
            }
        }
        let mean = sum / count
        return sumSquares / count - mean * mean
    }

    static func meanBrightness(of image: CGImage) -> Double? {
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side)
        let ok: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard ok else { return nil }
        return Double(pixels.reduce(0) { $0 + Int($1) }) / Double(pixels.count)
    }

    static let threshold = 45.0

    /// Dark frames are flat by nature, so they are never called blurry.
    static func isBlurry(_ image: CGImage) -> Bool {
        guard let brightness = meanBrightness(of: image), brightness > 30,
              let score = laplacianVariance(of: image) else { return false }
        return score < threshold
    }
}

enum SimilarityGrouper {
    /// Walks items in order. An item joins the open group when it is close in time and look
    /// to the group's first item. Returns index groups with two or more members.
    static func group(
        count: Int,
        time: (Int) -> TimeInterval,
        distance: (Int, Int) -> Float,
        threshold: Float,
        window: TimeInterval
    ) -> [[Int]] {
        var groups: [[Int]] = []
        var current: [Int] = []
        for i in 0..<count {
            if let anchor = current.first,
               abs(time(i) - time(anchor)) <= window,
               distance(anchor, i) <= threshold {
                current.append(i)
            } else {
                if current.count > 1 { groups.append(current) }
                current = [i]
            }
        }
        if current.count > 1 { groups.append(current) }
        return groups
    }
}

enum TopicMapper {
    private static let sets: [(Topic, Set<String>)] = [
        (.people, ["people", "adult", "child", "baby", "crowd", "portrait", "selfie"]),
        (.pets, ["cat", "dog", "pet", "animal", "bird", "puppy", "kitten"]),
        (.food, ["food", "meal", "fruit", "dessert", "drink", "vegetable", "pizza", "coffee"]),
        (.outdoors, ["mountain", "beach", "sky", "sunset", "landscape", "forest", "outdoor", "sea", "lake", "city"]),
        (.documents, ["document", "text", "paper", "receipt", "handwriting", "screenshot"]),
    ]

    static func topic(for labels: [(identifier: String, confidence: Float)]) -> Topic? {
        let ranked = labels.sorted { $0.confidence > $1.confidence }
        for label in ranked where label.confidence >= 0.35 {
            for (topic, ids) in sets where ids.contains(label.identifier) { return topic }
        }
        return nil
    }
}
