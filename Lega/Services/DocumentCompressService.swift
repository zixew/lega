import Foundation
import PDFKit
import UIKit

enum DocumentCompressService {

    struct CompressResult {
        let originalURL: URL
        let outputURL: URL
        let originalBytes: Int64
        let compressedBytes: Int64
        var savedBytes: Int64 { max(originalBytes - compressedBytes, 0) }
    }

    // MARK: PDF

    static func compressPDF(
        at url: URL,
        dpi: Int = 96,
        compressImages: Bool = true,
        imageQuality: Double = 0.75,
        progress: ((Double) -> Void)? = nil
    ) async throws -> CompressResult {
        let originalBytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0

        guard let pdfDoc = PDFDocument(url: url), pdfDoc.pageCount > 0 else {
            throw CompressError.cannotReadDocument
        }

        let outputDir = try outputDirectory()
        let outputURL = outputDir.appendingPathComponent(url.lastPathComponent)

        let newDoc = PDFDocument()
        let scale = max(0.3, min(1.0, Double(dpi) / 300.0))
        let total = pdfDoc.pageCount

        for i in 0..<total {
            guard let page = pdfDoc.page(at: i) else { continue }
            progress?(Double(i) / Double(total))

            if compressImages {
                // Render the page as an image at reduced scale, then embed back
                let bounds = page.bounds(for: .mediaBox)
                let renderSize = CGSize(
                    width: bounds.width * scale,
                    height: bounds.height * scale
                )
                let renderer = UIGraphicsImageRenderer(size: renderSize)
                let img = renderer.image { ctx in
                    UIColor.white.setFill()
                    ctx.fill(CGRect(origin: .zero, size: renderSize))
                    ctx.cgContext.translateBy(x: 0, y: renderSize.height)
                    ctx.cgContext.scaleBy(x: scale, y: -scale)
                    page.draw(with: .mediaBox, to: ctx.cgContext)
                }
                if let compressed = img.jpegData(compressionQuality: imageQuality),
                   let newImg = UIImage(data: compressed),
                   let newPage = PDFPage(image: newImg) {
                    newDoc.insert(newPage, at: newDoc.pageCount)
                } else {
                    newDoc.insert(page, at: newDoc.pageCount)
                }
            } else {
                newDoc.insert(page, at: newDoc.pageCount)
            }
        }

        progress?(1.0)
        newDoc.write(to: outputURL)

        let compressedBytes = (try? outputURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0

        // If compression made it larger, return original
        if compressedBytes >= originalBytes {
            try? FileManager.default.removeItem(at: outputURL)
            throw CompressError.noSavings
        }

        return CompressResult(
            originalURL: url,
            outputURL: outputURL,
            originalBytes: originalBytes,
            compressedBytes: compressedBytes
        )
    }

    // MARK: Output directory

    static func outputDirectory() throws -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("LegaCompressed", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: Errors

    enum CompressError: LocalizedError {
        case cannotReadDocument
        case noSavings

        var errorDescription: String? {
            switch self {
            case .cannotReadDocument: "File tidak dapat dibaca."
            case .noSavings: "File sudah dikompresi secara optimal."
            }
        }
    }
}
