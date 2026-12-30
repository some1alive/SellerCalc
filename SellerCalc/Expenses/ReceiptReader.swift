import Foundation
import Vision
import PDFKit
import UIKit

/// A receipt photo or PDF.
struct ReceiptFile: Sendable {
    let data: Data
    let isPDF: Bool

    /// Photos are shrunk to a readable size for storage; PDFs are kept as they are.
    var stored: ReceiptFile {
        guard !isPDF, let small = ImageTools.jpeg(data, maxPixels: 1_800, quality: 0.6) else { return self }
        return ReceiptFile(data: small, isPDF: false)
    }
}

/// Reads receipts on the phone with Apple's text recognition. Nothing is uploaded.
enum ReceiptReader {
    static func read(_ file: ReceiptFile) async -> ReceiptScan {
        await Task.detached(priority: .userInitiated) {
            let lines = pages(of: file).flatMap { ReceiptParser.rows(from: recognize($0)) }
            return ReceiptParser.parse(lines)
        }.value
    }

    private static func pages(of file: ReceiptFile) -> [CGImage] {
        guard file.isPDF else {
            return ImageTools.downsample(file.data, maxPixels: 3_000).map { [$0] } ?? []
        }
        guard let document = PDFDocument(data: file.data) else { return [] }
        return (0..<min(3, document.pageCount)).compactMap { index in
            guard let page = document.page(at: index) else { return nil }
            let bounds = page.bounds(for: .mediaBox)
            let scale = 2_400 / max(bounds.width, bounds.height, 1)
            return page.thumbnail(of: CGSize(width: bounds.width * scale, height: bounds.height * scale), for: .mediaBox).cgImage
        }
    }

    private static func recognize(_ image: CGImage) -> [TextFragment] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false // keeps prices and store names as printed
        try? VNImageRequestHandler(cgImage: image).perform([request])

        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            // Vision measures from the bottom-left; flip so y runs down the page.
            let left = CGPoint(x: (observation.topLeft.x + observation.bottomLeft.x) / 2,
                               y: 1 - (observation.topLeft.y + observation.bottomLeft.y) / 2)
            let right = CGPoint(x: (observation.topRight.x + observation.bottomRight.x) / 2,
                                y: 1 - (observation.topRight.y + observation.bottomRight.y) / 2)
            let width = right.x - left.x
            return TextFragment(text: text,
                                minX: left.x,
                                midX: (left.x + right.x) / 2,
                                midY: (left.y + right.y) / 2,
                                height: abs(observation.topLeft.y - observation.bottomLeft.y),
                                slope: width > 0.01 ? (right.y - left.y) / width : 0)
        }
    }
}
