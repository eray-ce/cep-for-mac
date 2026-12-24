import AppKit
import Carbon.HIToolbox
import Combine
import Foundation

/// Fare üstü buz mavisi çeviri baloncuğunun canlı durumu.
final class HoverTranslationState: ObservableObject {
    static let shared = HoverTranslationState()

    @Published var isVisible: Bool = false
    @Published var isLoading: Bool = false
    @Published var sourceWord: String?
    @Published var translatedWord: String?
    @Published var wordAlternatives: [String] = []
    @Published var sourceSentence: String?
    @Published var translatedSentence: String?
    @Published var languageBadge: String = TranslateDirection.enToTr.label
    @Published var captureSourceLabel: String = ""
    @Published var statusMessage: String?
    @Published var needsScreenPermission: Bool = false
    @Published var copiedFeedback: Bool = false

    private init() {}

    func resetLoading(direction: TranslateDirection) {
        isLoading = true
        sourceWord = nil
        translatedWord = nil
        wordAlternatives = []
        sourceSentence = nil
        translatedSentence = nil
        languageBadge = direction.label
        captureSourceLabel = ""
        statusMessage = nil
        needsScreenPermission = false
        copiedFeedback = false
    }

    var primaryCopyText: String? {
        if let w = translatedWord, !w.isEmpty {
            if let s = translatedSentence, !s.isEmpty {
                return "\(w)\n\(s)"
            }
            return w
        }
        return translatedSentence
    }
}

struct TranslationResult: Sendable {
    let translated: String
    let alternatives: [String]
    let direction: TranslateDirection
}

/// 3 ücretsiz hızlı sağlayıcılı, 429 korumalı (cooldown) ve bellek önbellekli çeviri motoru.
/// 1) translate.googleapis.com (sözlük alternatifli)
/// 2) clients5.google.com/translate_a/t
/// 3) api.mymemory.translated.net
actor QuickTranslator {
    static let shared = QuickTranslator()

    private var cache: [String: TranslationResult] = [:]
    private var cacheOrder: [String] = []
    private let maxCacheEntries = 300
    private var gtxCooldownUntil: Date = .distantPast
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 5.0
        self.session = URLSession(configuration: config)
    }

    func translate(text: String, direction: TranslateDirection) async -> TranslationResult? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let key = "\(direction.rawValue)::\(trimmed.lowercased())"
        if let cached = cache[key] {
            return cached
        }

        var result: TranslationResult?

        // Sağlayıcı 1: translate.googleapis.com (429 yerse 90 sn dinlendirilir)
        if Date() >= gtxCooldownUntil {
            result = await fetchFromGtx(text: trimmed, direction: direction)
        }

        // Sağlayıcı 2: clients5.google.com (chrome extension endpoint)
        if result == nil {
            result = await fetchFromClients5(text: trimmed, direction: direction)
        }

        // Sağlayıcı 3: MyMemory ücretsiz REST API
        if result == nil {
            result = await fetchFromMyMemory(text: trimmed, direction: direction)
        }

        if let ok = result {
            storeCache(key: key, value: ok)
        }
        return result
    }

    private func storeCache(key: String, value: TranslationResult) {
        if cache[key] == nil {
            cacheOrder.append(key)
            if cacheOrder.count > maxCacheEntries {
                let evicted = cacheOrder.removeFirst()
                cache.removeValue(forKey: evicted)
            }
        }
        cache[key] = value
    }

    private func fetchFromGtx(text: String, direction: TranslateDirection) async -> TranslationResult? {
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: direction.sourceLang),
            URLQueryItem(name: "tl", value: direction.targetLang),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "dt", value: "bd"),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = components?.url else { return nil }

        do {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 429 {
                gtxCooldownUntil = Date().addingTimeInterval(90)
                return nil
            }
            guard http.statusCode == 200 else { return nil }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [Any] else { return nil }

            var translatedParts: [String] = []
            if let sentences = json.first as? [Any] {
                for segment in sentences {
                    if let arr = segment as? [Any], let part = arr.first as? String {
                        translatedParts.append(part)
                    }
                }
            }
            let mainTranslated = translatedParts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
            guard !mainTranslated.isEmpty else { return nil }

            var alternatives: [String] = []
            if !text.contains("\n"), json.count > 1, let dictGroups = json[1] as? [Any] {
                let mainLower = mainTranslated.lowercased()
                for group in dictGroups {
                    guard let groupArr = group as? [Any], groupArr.count > 1,
                          let terms = groupArr[1] as? [String] else { continue }
                    for term in terms {
                        let cleaned = term.trimmingCharacters(in: .whitespacesAndNewlines)
                        let lower = cleaned.lowercased()
                        if !cleaned.isEmpty && lower != mainLower && !alternatives.contains(where: { $0.lowercased() == lower }) {
                            alternatives.append(cleaned)
                            if alternatives.count >= 3 { break }
                        }
                    }
                    if alternatives.count >= 3 { break }
                }
            }

            return TranslationResult(
                translated: mainTranslated,
                alternatives: alternatives,
                direction: direction
            )
        } catch {
            return nil
        }
    }

    private func fetchFromClients5(text: String, direction: TranslateDirection) async -> TranslationResult? {
        var components = URLComponents(string: "https://clients5.google.com/translate_a/t")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "dict-chrome-ex"),
            URLQueryItem(name: "sl", value: direction.sourceLang),
            URLQueryItem(name: "tl", value: direction.targetLang),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = components?.url else { return nil }

        do {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let obj = try JSONSerialization.jsonObject(with: data)

            let translated: String?
            if let strArr = obj as? [String] {
                translated = strArr.first
            } else if let nested = obj as? [[Any]], let firstArr = nested.first, let firstStr = firstArr.first as? String {
                translated = firstStr
            } else {
                translated = nil
            }

            let cleaned = translated?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !cleaned.isEmpty else { return nil }

            return TranslationResult(translated: cleaned, alternatives: [], direction: direction)
        } catch {
            return nil
        }
    }

    private func fetchFromMyMemory(text: String, direction: TranslateDirection) async -> TranslationResult? {
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")
        components?.queryItems = [
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "langpair", value: "\(direction.sourceLang)|\(direction.targetLang)")
        ]
        guard let url = components?.url else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let respData = dict["responseData"] as? [String: Any],
                  let translated = respData["translatedText"] as? String else { return nil }

            let cleaned = translated.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }

            return TranslationResult(translated: cleaned, alternatives: [], direction: direction)
        } catch {
            return nil
        }
    }
}

/// ⌥ + ⌘ tuşlarına 220 ms başka hiçbir tuşa basmadan basılı tutulduğunda
/// fare imlecinin altındaki kelime ve cümleyi tek istekle çevirir.
/// Baloncuk açıkken fare baloncuğa giderse (Kopyala / EN⇄TR tıklamak için) sabit kalır.
final class HoverTranslateMonitor {
    private var globalFlagsMonitor: Any?
    private var localFlagsMonitor: Any?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    private var dwellWorkItem: DispatchWorkItem?
    private var moveDebounceItem: DispatchWorkItem?
    private var activeTask: Task<Void, Never>?

    private var isHoldingTrigger = false
    private var abortedByOtherKey = false
    private var isActive = false
    private var lastCapturedPoint: NSPoint = .zero
    private var lastCapturedText: CapturedHoverText?
    private var lastLookupKey: String = ""

    private let dwellDuration: TimeInterval = 0.22
    private let moveThreshold: CGFloat = 34.0
    private let moveDebounce: TimeInterval = 0.32

    var isPointerInsideBubble: (() -> Bool)?
    var onShowAtPoint: ((NSPoint) -> Void)?
    var onLayoutUpdated: ((NSPoint) -> Void)?
    var onHide: (() -> Void)?

    func start() {
        stop()
        guard AppSettings.shared.hoverTranslateEnabled else { return }

        globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
            self?.handleFlagsChanged(event.modifierFlags)
        }
        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
            self?.handleFlagsChanged(event.modifierFlags)
            return event
        }

        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            self?.handleKeyDown(event)
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            self?.handleKeyDown(event)
            return event
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.handleMouseMoved()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            self?.handleMouseMoved()
            return event
        }
    }

    func restart() {
        start()
    }

    func stop() {
        cancelAllWork()
        for mon in [globalFlagsMonitor, localFlagsMonitor, globalKeyMonitor, localKeyMonitor, globalMouseMonitor, localMouseMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(mon)
        }
        globalFlagsMonitor = nil
        localFlagsMonitor = nil
        globalKeyMonitor = nil
        localKeyMonitor = nil
        globalMouseMonitor = nil
        localMouseMonitor = nil
        isHoldingTrigger = false
        abortedByOtherKey = false
        if isActive {
            isActive = false
            onHide?()
        }
    }

    func copyCurrentTranslation() {
        guard let text = HoverTranslationState.shared.primaryCopyText, !text.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        HoverTranslationState.shared.copiedFeedback = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            HoverTranslationState.shared.copiedFeedback = false
        }
    }

    func retranslateCurrent() {
        guard let captured = lastCapturedText, captured.hasContent else {
            HoverTranslationState.shared.languageBadge = AppSettings.shared.translateDirection.label
            return
        }
        let anchor = lastCapturedPoint
        lastLookupKey = ""
        translateCaptured(captured, at: anchor)
    }

    private func cancelAllWork() {
        dwellWorkItem?.cancel()
        dwellWorkItem = nil
        moveDebounceItem?.cancel()
        moveDebounceItem = nil
        activeTask?.cancel()
        activeTask = nil
    }

    private func handleFlagsChanged(_ rawFlags: NSEvent.ModifierFlags) {
        guard AppSettings.shared.hoverTranslateEnabled else { return }
        let matched = AppSettings.shared.translateTrigger.matches(rawFlags)

        if matched {
            if !isHoldingTrigger {
                isHoldingTrigger = true
                if !abortedByOtherKey && !isActive {
                    scheduleDwell()
                }
            }
        } else {
            isHoldingTrigger = false
            abortedByOtherKey = false
            cancelAllWork()
            if isActive {
                isActive = false
                lastLookupKey = ""
                HoverTranslationState.shared.isVisible = false
                onHide?()
            }
        }
    }

    private func handleKeyDown(_ event: NSEvent) {
        guard isHoldingTrigger else { return }

        // Baloncuk açıkken C -> çeviriyi panoya kopyala
        if isActive && event.keyCode == UInt16(kVK_ANSI_C) {
            copyCurrentTranslation()
            return
        }

        // Baloncuk açıkken Tab -> EN ⇄ TR değiştir
        if isActive && event.keyCode == UInt16(kVK_Tab) {
            AppSettings.shared.toggleTranslateDirection()
            retranslateCurrent()
            return
        }

        // Başka tuşa basıldıysa (ör. ⌥⌘I, ⌥⌘D, ⌥⌘L) çeviriyi iptal et
        abortedByOtherKey = true
        cancelAllWork()
        if isActive {
            isActive = false
            HoverTranslationState.shared.isVisible = false
            onHide?()
        }
    }

    private func handleMouseMoved() {
        guard isActive, isHoldingTrigger, !abortedByOtherKey else { return }

        // Kullanıcı Kopyala veya EN⇄TR butonuna tıklamak için fareyi baloncuğa getirdiyse sabit tut!
        if isPointerInsideBubble?() == true {
            moveDebounceItem?.cancel()
            moveDebounceItem = nil
            return
        }

        let mouse = NSEvent.mouseLocation
        let dist = hypot(mouse.x - lastCapturedPoint.x, mouse.y - lastCapturedPoint.y)
        guard dist >= moveThreshold else { return }

        moveDebounceItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isActive, self.isHoldingTrigger, !self.abortedByOtherKey else { return }
            if self.isPointerInsideBubble?() == true { return }
            self.triggerTranslationAtCurrentMouse()
        }
        moveDebounceItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + moveDebounce, execute: work)
    }

    private func scheduleDwell() {
        dwellWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isHoldingTrigger, !self.abortedByOtherKey else { return }
            self.dwellWorkItem = nil
            self.isActive = true
            self.lastLookupKey = ""
            self.triggerTranslationAtCurrentMouse()
        }
        dwellWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + dwellDuration, execute: work)
    }

    private func triggerTranslationAtCurrentMouse() {
        activeTask?.cancel()
        let mouse = NSEvent.mouseLocation
        let direction = AppSettings.shared.translateDirection
        lastCapturedPoint = mouse

        let state = HoverTranslationState.shared
        state.resetLoading(direction: direction)
        state.isVisible = true
        onShowAtPoint?(mouse)
        let layoutCallback = onLayoutUpdated

        activeTask = Task {
            let captured = await ScreenTextReader.shared.capture(at: mouse)
            guard !Task.isCancelled else { return }

            if captured.needsScreenPermission {
                await MainActor.run {
                    state.isLoading = false
                    state.needsScreenPermission = true
                    state.captureSourceLabel = "OCR"
                    state.statusMessage = "Tarayıcı ve görseller için Ekran Kaydı izni gerekiyor"
                    layoutCallback?(mouse)
                }
                return
            }

            guard captured.hasContent else {
                await MainActor.run {
                    state.isLoading = false
                    state.captureSourceLabel = captured.source.rawValue
                    state.statusMessage = "Fare altında okunabilir metin bulunamadı"
                    layoutCallback?(mouse)
                }
                return
            }

            await MainActor.run {
                self.lastCapturedText = captured
            }

            await self.performTranslate(captured: captured, direction: direction, anchorMouse: mouse)
        }
    }

    private func translateCaptured(_ captured: CapturedHoverText, at anchorMouse: NSPoint) {
        activeTask?.cancel()
        let direction = AppSettings.shared.translateDirection
        let state = HoverTranslationState.shared
        state.resetLoading(direction: direction)
        state.isVisible = true
        onLayoutUpdated?(anchorMouse)

        activeTask = Task {
            await self.performTranslate(captured: captured, direction: direction, anchorMouse: anchorMouse)
        }
    }

    private func performTranslate(captured: CapturedHoverText, direction: TranslateDirection, anchorMouse: NSPoint) async {
        let wordText = captured.word
        let sentenceText = captured.sentence
        let lookupKey = "\(direction.rawValue)|\(wordText ?? "")|\(sentenceText ?? "")"
        let alreadyMatches = await MainActor.run { lookupKey == self.lastLookupKey }
        if alreadyMatches { return }

        let shouldCombineBoth = (wordText != nil && sentenceText != nil && wordText!.lowercased() != sentenceText!.lowercased())

        var translatedWord: String?
        var alternatives: [String] = []
        var translatedSentence: String?
        var failed = false

        if shouldCombineBoth, let w = wordText, let s = sentenceText {
            // Tek HTTP isteğiyle hem kelime hem cümle (HTTP 429 önlemi)
            let combined = "\(w)\n\(s)"
            if let res = await QuickTranslator.shared.translate(text: combined, direction: direction) {
                let lines = res.translated
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if let firstLine = lines.first {
                    translatedWord = firstLine
                    if lines.count > 1 {
                        translatedSentence = lines.dropFirst().joined(separator: " ")
                    }
                }
            } else {
                failed = true
            }
        } else if let w = wordText {
            if let res = await QuickTranslator.shared.translate(text: w, direction: direction) {
                translatedWord = res.translated
                alternatives = res.alternatives
            } else {
                failed = true
            }
        } else if let s = sentenceText {
            if let res = await QuickTranslator.shared.translate(text: s, direction: direction) {
                translatedSentence = res.translated
            } else {
                failed = true
            }
        }

        guard !Task.isCancelled else { return }
        let layoutCallback = onLayoutUpdated
        let state = HoverTranslationState.shared
        let finalWord = translatedWord
        let finalAlternatives = alternatives
        let finalSentence = translatedSentence
        let finalFailed = failed

        await MainActor.run {
            state.isLoading = false
            state.captureSourceLabel = captured.source.rawValue
            state.languageBadge = direction.label

            if finalFailed || (finalWord == nil && finalSentence == nil) {
                state.statusMessage = "Çeviri alınamadı (bağlantıyı kontrol et)"
                layoutCallback?(anchorMouse)
                return
            }

            self.lastLookupKey = lookupKey
            if let tw = finalWord {
                state.sourceWord = wordText
                state.translatedWord = tw
                state.wordAlternatives = finalAlternatives
            }
            if let ts = finalSentence {
                state.sourceSentence = sentenceText
                state.translatedSentence = ts
            }

            layoutCallback?(anchorMouse)
        }
    }

    deinit {
        stop()
    }
}
