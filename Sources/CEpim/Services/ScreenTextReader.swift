import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import ScreenCaptureKit
import Vision

enum CaptureSource: String {
    case accessibility = "AX"
    case visionOCR = "OCR"
}

struct CapturedHoverText {
    let word: String?
    let sentence: String?
    let source: CaptureSource
    let needsScreenPermission: Bool

    var hasContent: Bool {
        let w = word?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let s = sentence?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !w.isEmpty || !s.isEmpty
    }
}

/// Fare imlecinin altındaki kelimeyi ve cümleyi hibrit yöntemle okur:
/// 1) Erişilebilirlik (AXUIElement) — ~5ms, Ekran Kaydı izni gerekmez.
/// 2) Apple Vision OCR (ScreenCaptureKit + M2 Neural Engine) — tarayıcı, PDF, video, görseller için.
final class ScreenTextReader: @unchecked Sendable {
    static let shared = ScreenTextReader()

    private let ocrQueue = DispatchQueue(label: "com.erayce.cepim.visionocr", qos: .userInitiated)
    private let systemWideElement = AXUIElementCreateSystemWide()

    private init() {}

    static var hasScreenRecordingPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    static func requestScreenRecordingPermission() {
        _ = CGRequestScreenCaptureAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Fare konumundaki metni (AppKit alt-sol koordinatı) yakalar.
    func capture(at mouseLocation: NSPoint) async -> CapturedHoverText {
        let quartzPoint = appKitToQuartz(mouseLocation)

        // 1. Önce Accessibility dene (hızlı ve izin gerektirmez)
        if let axResult = captureViaAccessibility(at: quartzPoint), axResult.hasContent {
            return axResult
        }

        // 2. Yedek: Apple Vision OCR (yalnızca açıksa)
        guard AppSettings.shared.translateOcrEnabled else {
            return CapturedHoverText(word: nil, sentence: nil, source: .accessibility, needsScreenPermission: false)
        }

        guard CGPreflightScreenCaptureAccess() else {
            return CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: true)
        }

        return await captureViaVisionOCR(at: quartzPoint)
    }

    // MARK: - Koordinat Dönüşümü
    private func appKitToQuartz(_ appKitPoint: NSPoint) -> CGPoint {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? NSScreen.main?.frame.height ?? 900
        return CGPoint(x: appKitPoint.x, y: primaryHeight - appKitPoint.y)
    }

    // MARK: - Katman 1: Accessibility (AXUIElement)
    private func captureViaAccessibility(at quartzPoint: CGPoint) -> CapturedHoverText? {
        guard AXIsProcessTrusted() else { return nil }

        var elementRef: AXUIElement?
        let err = AXUIElementCopyElementAtPosition(
            systemWideElement,
            Float(quartzPoint.x),
            Float(quartzPoint.y),
            &elementRef
        )
        guard err == .success, let element = elementRef else { return nil }

        // Kendi CEp penceremizi okumayalım
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        if pid == ProcessInfo.processInfo.processIdentifier { return nil }

        // 1a) Tam karakter indeksi üzerinden kelime + cümle çıkarma
        if let valueStr = copyStringAttribute(element, attribute: kAXValueAttribute),
           !valueStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            var pt = quartzPoint
            if let axPoint = AXValueCreate(.cgPoint, &pt) {
                var rangeRef: CFTypeRef?
                let rErr = AXUIElementCopyParameterizedAttributeValue(
                    element,
                    kAXRangeForPositionParameterizedAttribute as CFString,
                    axPoint,
                    &rangeRef
                )
                if rErr == .success, let rangeCF = rangeRef, CFGetTypeID(rangeCF) == AXValueGetTypeID() {
                    var cfRange = CFRange(location: 0, length: 0)
                    if AXValueGetValue(rangeCF as! AXValue, .cfRange, &cfRange), cfRange.location >= 0 {
                        let extracted = extractWordAndSentence(from: valueStr, atUtf16Offset: cfRange.location)
                        if extracted.word != nil || extracted.sentence != nil {
                            return CapturedHoverText(
                                word: extracted.word,
                                sentence: extracted.sentence,
                                source: .accessibility,
                                needsScreenPermission: false
                            )
                        }
                    }
                }
            }

            // Metin kısa ve anlamlıysa doğrudan al (ör. etiket, başlık, buton metni)
            let cleaned = cleanText(valueStr)
            if isUsefulText(cleaned) && cleaned.count <= 180 {
                let singleWord = isSingleWord(cleaned) ? cleaned : nil
                return CapturedHoverText(
                    word: singleWord,
                    sentence: singleWord == nil ? cleaned : nil,
                    source: .accessibility,
                    needsScreenPermission: false
                )
            }
        }

        // 1b) kAXTitleAttribute / kAXDescriptionAttribute yedeği
        for attr in [kAXTitleAttribute, kAXDescriptionAttribute] {
            if let raw = copyStringAttribute(element, attribute: attr) {
                let cleaned = cleanText(raw)
                if isUsefulText(cleaned) && cleaned.count <= 180 {
                    let singleWord = isSingleWord(cleaned) ? cleaned : nil
                    return CapturedHoverText(
                        word: singleWord,
                        sentence: singleWord == nil ? cleaned : nil,
                        source: .accessibility,
                        needsScreenPermission: false
                    )
                }
            }
        }

        return nil
    }

    private func copyStringAttribute(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard err == .success, let str = value as? String else { return nil }
        return str
    }

    private func extractWordAndSentence(from text: String, atUtf16Offset offset: Int) -> (word: String?, sentence: String?) {
        let utf16 = text.utf16
        guard offset >= 0 && offset <= utf16.count else { return (nil, nil) }

        let safeOffset = min(offset, max(0, utf16.count - 1))
        let utf16Index = utf16.index(utf16.startIndex, offsetBy: safeOffset)
        guard let strIndex = utf16Index.samePosition(in: text) else { return (nil, nil) }

        func isWordChar(_ ch: Character) -> Bool {
            ch.isLetter || ch.isNumber || ch == "'" || ch == "’" || ch == "-"
        }

        var wStart = strIndex
        var wEnd = strIndex

        if wStart < text.endIndex && isWordChar(text[wStart]) {
            while wStart > text.startIndex {
                let prev = text.index(before: wStart)
                if isWordChar(text[prev]) { wStart = prev } else { break }
            }
            while wEnd < text.endIndex && isWordChar(text[wEnd]) {
                wEnd = text.index(after: wEnd)
            }
        }

        let rawWord = String(text[wStart..<wEnd]).trimmingCharacters(in: CharacterSet(charactersIn: "-'’.,;:!?\"()[]{}"))
        let word = isUsefulText(rawWord) ? rawWord : nil

        // Cümle sınırları (. ! ? \n) içinde en fazla ~160 karakter bağlam çıkar
        func isSentenceBreak(_ ch: Character) -> Bool {
            ch == "." || ch == "!" || ch == "?" || ch == "\n" || ch == "\r"
        }

        var sStart = strIndex
        var stepsBack = 0
        while sStart > text.startIndex && stepsBack < 95 {
            let prev = text.index(before: sStart)
            if isSentenceBreak(text[prev]) { break }
            sStart = prev
            stepsBack += 1
        }

        var sEnd = strIndex
        var stepsFwd = 0
        while sEnd < text.endIndex && stepsFwd < 120 {
            let ch = text[sEnd]
            sEnd = text.index(after: sEnd)
            stepsFwd += 1
            if isSentenceBreak(ch) { break }
        }

        let sentenceRaw = cleanText(String(text[sStart..<sEnd]))
        let sentence = (isUsefulText(sentenceRaw) && sentenceRaw != word && sentenceRaw.count <= 200) ? sentenceRaw : nil
        return (word, sentence)
    }

    // MARK: - Katman 2: Apple Vision OCR (ScreenCaptureKit + M2 Neural Engine)
    private func captureViaVisionOCR(at quartzPoint: CGPoint) async -> CapturedHoverText {
        let stripWidth: CGFloat = 560
        let stripHeight: CGFloat = 120

        // İmlecin bulunduğu ekranın Quartz sınırlarını bul
        let primaryHeight = NSScreen.screens.first?.frame.height ?? NSScreen.main?.frame.height ?? 900
        let appKitPt = NSPoint(x: quartzPoint.x, y: primaryHeight - quartzPoint.y)
        let activeScreen = NSScreen.screens.first { NSMouseInRect(appKitPt, $0.frame, false) } ?? NSScreen.main
        let screenFrame = activeScreen?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let quartzScreen = CGRect(
            x: screenFrame.minX,
            y: primaryHeight - screenFrame.maxY,
            width: screenFrame.width,
            height: screenFrame.height
        )

        var cropRect = CGRect(
            x: quartzPoint.x - stripWidth / 2.0,
            y: quartzPoint.y - stripHeight / 2.0,
            width: stripWidth,
            height: stripHeight
        ).intersection(quartzScreen)

        guard cropRect.width >= 30 && cropRect.height >= 20 else {
            return CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: false)
        }
        cropRect = cropRect.integral

        guard let cgImage = await captureScreenRegion(cropRect, screenScale: activeScreen?.backingScaleFactor ?? 2.0, quartzScreen: quartzScreen) else {
            return CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: false)
        }

        // Vision alt-sol normalize koordinatlar (0..1)
        let normX = (quartzPoint.x - cropRect.minX) / cropRect.width
        let normY = 1.0 - ((quartzPoint.y - cropRect.minY) / cropRect.height)
        let cursorNorm = CGPoint(x: normX, y: normY)

        return await runVisionOCR(on: cgImage, cursorNorm: cursorNorm)
    }

    private func captureScreenRegion(_ cropRect: CGRect, screenScale: CGFloat, quartzScreen: CGRect) async -> CGImage? {
        if #available(macOS 15.2, *) {
            return await withCheckedContinuation { continuation in
                SCScreenshotManager.captureImage(in: cropRect) { image, _ in
                    continuation.resume(returning: image)
                }
            }
        }

        // macOS 14.0 - 15.1 fallback
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.frame.intersects(cropRect) }) ?? content.displays.first else {
                return nil
            }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            let localRect = CGRect(
                x: cropRect.minX - display.frame.minX,
                y: cropRect.minY - display.frame.minY,
                width: cropRect.width,
                height: cropRect.height
            )
            config.sourceRect = localRect
            config.width = max(1, Int(localRect.width * screenScale))
            config.height = max(1, Int(localRect.height * screenScale))
            config.showsCursor = false

            return await withCheckedContinuation { continuation in
                SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { image, _ in
                    continuation.resume(returning: image)
                }
            }
        } catch {
            return nil
        }
    }

    private func runVisionOCR(on image: CGImage, cursorNorm: CGPoint) async -> CapturedHoverText {
        await withCheckedContinuation { continuation in
            ocrQueue.async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["en-US", "tr-TR"]
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: image, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: false))
                    return
                }

                guard let observations = request.results, !observations.isEmpty else {
                    continuation.resume(returning: CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: false))
                    return
                }

                // İmleci içeren veya en yakın satırı bul
                var bestObs: VNRecognizedTextObservation?
                var bestDistance = CGFloat.greatestFiniteMagnitude

                for obs in observations {
                    let box = obs.boundingBox.insetBy(dx: -0.02, dy: -0.03)
                    if box.contains(cursorNorm) {
                        bestObs = obs
                        bestDistance = 0
                        break
                    }
                    let dist = self.distanceFromPoint(cursorNorm, to: obs.boundingBox)
                    if dist < bestDistance {
                        bestDistance = dist
                        bestObs = obs
                    }
                }

                guard let chosen = bestObs, bestDistance <= 0.22,
                      let topCandidate = chosen.topCandidates(1).first else {
                    continuation.resume(returning: CapturedHoverText(word: nil, sentence: nil, source: .visionOCR, needsScreenPermission: false))
                    return
                }

                let lineText = self.cleanText(topCandidate.string)
                let chosenWord = self.findClosestWord(in: topCandidate, cursorNorm: cursorNorm)
                let cleanWord = chosenWord.flatMap { self.isUsefulText($0) ? $0 : nil }
                let sentence = (self.isUsefulText(lineText) && lineText != cleanWord) ? lineText : nil

                continuation.resume(
                    returning: CapturedHoverText(
                        word: cleanWord ?? (self.isSingleWord(lineText) ? lineText : nil),
                        sentence: sentence,
                        source: .visionOCR,
                        needsScreenPermission: false
                    )
                )
            }
        }
    }

    private func findClosestWord(in candidate: VNRecognizedText, cursorNorm: CGPoint) -> String? {
        let text = candidate.string
        let pattern = "[\\p{L}\\p{N}'’\\-]+"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(location: 0, length: (text as NSString).length)
        let matches = regex.matches(in: text, range: nsRange)

        var bestWord: String?
        var bestDist = CGFloat.greatestFiniteMagnitude

        for m in matches {
            guard let range = Range(m.range, in: text) else { continue }
            let word = String(text[range]).trimmingCharacters(in: CharacterSet(charactersIn: "-'’"))
            guard word.count >= 2 else { continue }

            if let boxObs = try? candidate.boundingBox(for: range) {
                let rect = boxObs.boundingBox.insetBy(dx: -0.015, dy: -0.025)
                if rect.contains(cursorNorm) {
                    return word
                }
                let d = distanceFromPoint(cursorNorm, to: boxObs.boundingBox)
                if d < bestDist {
                    bestDist = d
                    bestWord = word
                }
            }
        }

        return bestDist <= 0.14 ? bestWord : nil
    }

    private func distanceFromPoint(_ p: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - p.x, 0, p.x - rect.maxX)
        let dy = max(rect.minY - p.y, 0, p.y - rect.maxY)
        return hypot(dx, dy)
    }

    private func cleanText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isSingleWord(_ text: String) -> Bool {
        !text.contains(" ") && text.count <= 40
    }

    private func isUsefulText(_ text: String) -> Bool {
        text.count >= 2 && text.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) })
    }
}
