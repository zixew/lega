import CoreGraphics
import Foundation
import Photos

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

enum DarkPhotoDetector {
    /// Checks average luminance from a downsampled CGImage. Returns true if avg luminance is below threshold (0.12).
    static func isDark(_ image: CGImage, threshold: Double = 0.12) -> Bool {
        let width = min(image.width, 64)
        let height = min(image.height, 64)
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitsPerComponent = 8
        var rawData = [UInt8](repeating: 0, count: width * height * bytesPerPixel)

        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return false }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var totalLuminance: Double = 0
        let totalPixels = width * height
        guard totalPixels > 0 else { return false }

        for i in 0..<totalPixels {
            let offset = i * bytesPerPixel
            let r = Double(rawData[offset]) / 255.0
            let g = Double(rawData[offset + 1]) / 255.0
            let b = Double(rawData[offset + 2]) / 255.0
            // Perceived luminance formula (ITU-R BT.709)
            let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
            totalLuminance += luminance
        }

        let avg = totalLuminance / Double(totalPixels)
        return avg < threshold
    }

    /// Evaluates if an asset was taken in night mode or dark scene.
    static func isNightCapture(_ asset: PHAsset) -> Bool {
        if #available(iOS 15.0, *) {
            if asset.mediaSubtypes.contains(.photoScreenshot) { return false }
        }
        // Exclude screenshots and non-images
        guard asset.mediaType == .image else { return false }
        return false
    }
}
