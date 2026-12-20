import Foundation

// Immutable speech request routed across tiered TTS providers.
struct SpeechRequest: Sendable {
    let text: String
    let isChinese: Bool
    let accent: SpeechAccent

    var locale: String {
        isChinese ? "zh-CN" : accent.englishLocale
    }

    var cacheKey: String {
        "\(locale)|\(text)"
    }

    // Dictionary audio works best for single English words and short 2-3 word expressions.
    var isShortEnglishDictionaryQuery: Bool {
        guard !isChinese, text.count <= 32 else { return false }
        let words = text.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty, words.count <= 3 else { return false }
        let sentencePunctuation = CharacterSet(charactersIn: ".,!?;:()[]{}\"\n")
        return text.rangeOfCharacter(from: sentencePunctuation) == nil
    }
}

// Strategy interface for online speech synthesis providers returning MP3/audio bytes.
protocol SpeechAudioProvider: Sendable {
    func fetchAudio(for request: SpeechRequest) async -> Data?
}

// MARK: - Tier 1: Youdao Dictionary Pronunciation (Fast studio human voice for English words)

struct YoudaoSpeechProvider: SpeechAudioProvider {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.5
        config.timeoutIntervalForResource = 3.0
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        self.session = URLSession(configuration: config)
    }

    func fetchAudio(for request: SpeechRequest) async -> Data? {
        guard request.isShortEnglishDictionaryQuery else { return nil }

        var components = URLComponents(string: "https://dict.youdao.com/dictvoice")
        components?.queryItems = [
            URLQueryItem(name: "audio", value: request.text),
            URLQueryItem(name: "type", value: String(request.accent.youdaoType))
        ]
        guard let url = components?.url else { return nil }

        var urlRequest = URLRequest(url: url)
        urlRequest.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  data.count > 512 else {
                return nil
            }
            let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            guard !contentType.contains("json"), !contentType.contains("text/html") else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }
}

// MARK: - Tier 2: Microsoft Edge Neural TTS (Broadcast-grade neural voices for sentences)

actor EdgeNeuralSpeechProvider: SpeechAudioProvider {
    private static let audioPathMarker = Data("Path:audio\r\n".utf8)
    private static let maxSocketIdleSeconds: TimeInterval = 50
    private static let synthesisTimeoutSeconds: Double = 5.0

    private var activeSession: URLSession?
    private var activeSocket: URLSessionWebSocketTask?
    private var activeDelegate: WebSocketOpenDelegate?
    private var lastUsedDate: Date = .distantPast

    func fetchAudio(for request: SpeechRequest) async -> Data? {
        guard !request.text.isEmpty else { return nil }

        // Reuse warm connection first; if stale/dropped by server, retry once with a fresh socket.
        if let data = await attemptSynthesis(for: request, allowReusedSocket: true) {
            return data
        }
        resetConnection()
        return await attemptSynthesis(for: request, allowReusedSocket: false)
    }

    func closeIfIdle() {
        if Date().timeIntervalSince(lastUsedDate) > Self.maxSocketIdleSeconds {
            resetConnection()
        }
    }

    private func attemptSynthesis(for request: SpeechRequest, allowReusedSocket: Bool) async -> Data? {
        do {
            return try await withTimeout(seconds: Self.synthesisTimeoutSeconds) {
                try await self.synthesize(request: request, allowReusedSocket: allowReusedSocket)
            }
        } catch {
            resetConnection()
            return nil
        }
    }

    private func synthesize(request: SpeechRequest, allowReusedSocket: Bool) async throws -> Data? {
        let socket = try await obtainSocket(allowReuse: allowReusedSocket)
        let requestID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let timestamp = EdgeTTSDRM.edgeTimestampString()
        let ssml = buildSSML(for: request)
        let frame = "X-RequestId:\(requestID)\r\n"
            + "Content-Type:application/ssml+xml\r\n"
            + "X-Timestamp:\(timestamp)Z\r\n"
            + "Path:ssml\r\n\r\n"
            + ssml

        try await socket.send(.string(frame))

        var audio = Data()
        while true {
            try Task.checkCancellation()
            let message = try await socket.receive()
            switch message {
            case .string(let text):
                if text.contains("Path:turn.end") {
                    lastUsedDate = Date()
                    return audio.count > 512 ? audio : nil
                }
            case .data(let data):
                if let chunk = extractAudioPayload(from: data) {
                    audio.append(chunk)
                }
            @unknown default:
                break
            }
        }
    }

    private func obtainSocket(allowReuse: Bool) async throws -> URLSessionWebSocketTask {
        if allowReuse,
           let socket = activeSocket,
           socket.state == .running,
           Date().timeIntervalSince(lastUsedDate) < Self.maxSocketIdleSeconds {
            return socket
        }

        resetConnection()

        let connectionID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let gecToken = EdgeTTSDRM.generateToken()
        let urlString = "wss://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1"
            + "?TrustedClientToken=\(EdgeTTSDRM.trustedClientToken)"
            + "&Sec-MS-GEC=\(gecToken)"
            + "&Sec-MS-GEC-Version=\(EdgeTTSDRM.secMSGECVersion)"
            + "&ConnectionId=\(connectionID)"

        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.setValue("chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold", forHTTPHeaderField: "Origin")
        urlRequest.setValue(
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                + "(KHTML, like Gecko) Chrome/\(EdgeTTSDRM.chromiumMajorVersion).0.0.0 "
                + "Safari/537.36 Edg/\(EdgeTTSDRM.chromiumMajorVersion).0.0.0",
            forHTTPHeaderField: "User-Agent"
        )
        urlRequest.setValue("no-cache", forHTTPHeaderField: "Pragma")
        urlRequest.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        urlRequest.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        urlRequest.setValue("muid=\(EdgeTTSDRM.generateMUID());", forHTTPHeaderField: "Cookie")

        let delegate = WebSocketOpenDelegate()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = Self.synthesisTimeoutSeconds
        config.httpCookieAcceptPolicy = .never
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        let socket = session.webSocketTask(with: urlRequest)

        try await delegate.open(socket)

        let timestamp = EdgeTTSDRM.edgeTimestampString()
        let speechConfig = "X-Timestamp:\(timestamp)\r\n"
            + "Content-Type:application/json; charset=utf-8\r\n"
            + "Path:speech.config\r\n\r\n"
            + "{\"context\":{\"synthesis\":{\"audio\":{\"metadataoptions\":{"
            + "\"sentenceBoundaryEnabled\":\"false\",\"wordBoundaryEnabled\":\"false\"},"
            + "\"outputFormat\":\"audio-24khz-48kbitrate-mono-mp3\"}}}}\r\n"
        try await socket.send(.string(speechConfig))

        activeSession = session
        activeSocket = socket
        activeDelegate = delegate
        lastUsedDate = Date()
        return socket
    }

    private func resetConnection() {
        activeSocket?.cancel(with: .normalClosure, reason: nil)
        activeSession?.invalidateAndCancel()
        activeSocket = nil
        activeSession = nil
        activeDelegate = nil
        lastUsedDate = .distantPast
    }

    private func extractAudioPayload(from frame: Data) -> Data? {
        guard frame.count > 2 else { return nil }
        let headerLength = (Int(frame[0]) << 8) | Int(frame[1])
        let bodyStart = 2 + headerLength
        guard bodyStart < frame.count else { return nil }
        guard frame[2..<bodyStart].range(of: Self.audioPathMarker) != nil else { return nil }
        return Data(frame[bodyStart...])
    }

    private func buildSSML(for request: SpeechRequest) -> String {
        let voiceName: String
        if request.isChinese {
            voiceName = "Microsoft Server Speech Text to Speech Voice (zh-CN, XiaoxiaoNeural)"
        } else {
            switch request.accent {
            case .us:
                voiceName = "Microsoft Server Speech Text to Speech Voice (en-US, EmmaMultilingualNeural)"
            case .uk:
                voiceName = "Microsoft Server Speech Text to Speech Voice (en-GB, SoniaNeural)"
            }
        }
        let escaped = xmlEscaped(request.text)
        return "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='\(request.locale)'>"
            + "<voice name='\(voiceName)'>"
            + "<prosody pitch='+0Hz' rate='+0%' volume='+0%'>\(escaped)</prosody>"
            + "</voice></speak>"
    }

    private func xmlEscaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private func withTimeout<T: Sendable>(
        seconds: Double,
        operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: .seconds(seconds))
                throw URLError(.timedOut)
            }
            guard let result = try await group.next() else {
                throw URLError(.unknown)
            }
            group.cancelAll()
            return result
        }
    }
}

// Bridges URLSessionWebSocketDelegate open/failure callbacks to Swift concurrency.
private final class WebSocketOpenDelegate: NSObject, URLSessionWebSocketDelegate, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?

    func open(_ socket: URLSessionWebSocketTask) async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                lock.lock()
                if Task.isCancelled {
                    lock.unlock()
                    socket.cancel(with: .goingAway, reason: nil)
                    cont.resume(throwing: CancellationError())
                    return
                }
                continuation = cont
                lock.unlock()
                socket.resume()
            }
        } onCancel: {
            socket.cancel(with: .goingAway, reason: nil)
            self.resumeOnce(with: .failure(CancellationError()))
        }
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        resumeOnce(with: .success(()))
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        resumeOnce(with: .failure(URLError(.networkConnectionLost)))
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        resumeOnce(with: .failure(error ?? URLError(.cannotConnectToHost)))
    }

    private func resumeOnce(with result: Result<Void, Error>) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(with: result)
    }
}

// MARK: - Tier 3: Google Translate TTS Fallback (Lightweight HTTP backup)

struct GoogleSpeechProvider: SpeechAudioProvider {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3.5
        config.timeoutIntervalForResource = 4.5
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        self.session = URLSession(configuration: config)
    }

    func fetchAudio(for request: SpeechRequest) async -> Data? {
        // Google's lightweight translate_tts endpoint rejects payloads above ~200 characters.
        guard request.text.count <= 200 else { return nil }

        var components = URLComponents(string: "https://translate.googleapis.com/translate_tts")
        components?.queryItems = [
            URLQueryItem(name: "ie", value: "UTF-8"),
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "tl", value: request.locale),
            URLQueryItem(name: "q", value: request.text)
        ]
        guard let url = components?.url else { return nil }

        var urlRequest = URLRequest(url: url)
        urlRequest.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  data.count > 512 else {
                return nil
            }
            let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            guard contentType.contains("audio") else { return nil }
            return data
        } catch {
            return nil
        }
    }
}
