import Foundation

/// A JSON value, used for fal.ai inputs and outputs (every model has its own schema).
nonisolated enum JSON: Sendable, Codable, Equatable, ExpressibleByStringLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByFloatLiteral, ExpressibleByBooleanLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral
{
    case string(String), number(Double), bool(Bool), array([JSON]), object([String: JSON]), null

    init(stringLiteral v: String) { self = .string(v) }
    init(integerLiteral v: Int) { self = .number(Double(v)) }
    init(floatLiteral v: Double) { self = .number(v) }
    init(booleanLiteral v: Bool) { self = .bool(v) }
    init(arrayLiteral elements: JSON...) { self = .array(elements) }
    init(dictionaryLiteral elements: (String, JSON)...) { self = .object(Dictionary(uniqueKeysWithValues: elements)) }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: JSON].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        case .null: try c.encodeNil()
        }
    }

    subscript(key: String) -> JSON? {
        if case .object(let o) = self { return o[key] }
        return nil
    }

    var string: String? { if case .string(let s) = self { return s }; return nil }
    var number: Double? { if case .number(let n) = self { return n }; return nil }
    var array: [JSON]? { if case .array(let a) = self { return a }; return nil }

    /// Every `url` string found anywhere in the value, in document order.
    var allURLs: [URL] {
        switch self {
        case .object(let o):
            var out: [URL] = []
            if let s = o["url"]?.string, let u = URL(string: s) { out.append(u) }
            for k in o.keys.sorted() where k != "url" { out += o[k]!.allURLs }
            return out
        case .array(let a): return a.flatMap(\.allURLs)
        default: return []
        }
    }

    /// Image URLs from the common output shapes: `images: [{url}]` or `image: {url}`.
    var imageURLs: [URL] {
        if let list = self["images"]?.array {
            return list.compactMap { $0["url"]?.string }.compactMap(URL.init(string:))
        }
        if let s = self["image"]?["url"]?.string, let u = URL(string: s) { return [u] }
        return []
    }

    var videoURL: URL? { self["video"]?["url"]?.string.flatMap(URL.init(string:)) }
    var audioURL: URL? { self["audio"]?["url"]?.string.flatMap(URL.init(string:)) }
}

nonisolated enum FalError: LocalizedError {
    case noKey, unauthorized, http(Int, String), failed(String), noOutput, timedOut

    var errorDescription: String? {
        switch self {
        case .noKey: "Add your fal.ai API key in Settings ▸ AI to use cloud tools."
        case .unauthorized: "fal.ai rejected the API key. Check it in Settings ▸ AI."
        case .http(let code, let msg): "fal.ai error \(code): \(msg)"
        case .failed(let msg): msg
        case .noOutput: "The model returned no result. Try again."
        case .timedOut: "The request took too long. Try again."
        }
    }
}

/// Minimal client for fal.ai's queue API: submit, poll the returned status URL, fetch the result.
/// See https://fal.ai/docs/model-apis/model-endpoints/queue
nonisolated struct FalClient: Sendable {
    let key: String
    var session: URLSession = .shared

    struct Submitted: Decodable {
        let request_id: String
        let status_url: String
        let response_url: String
        let cancel_url: String?
    }

    struct Status: Decodable {
        let status: String
        let queue_position: Int?
        let error: String?
    }

    enum Progress: Sendable { case queued(position: Int?), running }

    /// Runs `model` with `input` and returns the model's output JSON.
    func run(_ model: String, input: JSON, timeout: TimeInterval = 300,
             progress: (@Sendable (Progress) -> Void)? = nil) async throws -> JSON
    {
        guard !key.isEmpty else { throw FalError.noKey }
        var req = URLRequest(url: URL(string: "https://queue.fal.run/\(model)")!)
        req.httpMethod = "POST"
        req.setValue("Key \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(input)
        req.timeoutInterval = 120
        let data = try await send(req)
        let submitted = try JSONDecoder().decode(Submitted.self, from: data)

        let deadline = Date().addingTimeInterval(timeout)
        var delay: UInt64 = 700_000_000
        do {
            while true {
                try Task.checkCancellation()
                guard Date() < deadline else { throw FalError.timedOut }
                try await Task.sleep(nanoseconds: delay)
                delay = min(delay + 300_000_000, 2_500_000_000)
                var statusReq = URLRequest(url: URL(string: submitted.status_url)!)
                statusReq.setValue("Key \(key)", forHTTPHeaderField: "Authorization")
                let status = try JSONDecoder().decode(Status.self, from: try await send(statusReq))
                if let error = status.error, !error.isEmpty { throw FalError.failed(error) }
                switch status.status {
                case "COMPLETED":
                    var resultReq = URLRequest(url: URL(string: submitted.response_url)!)
                    resultReq.setValue("Key \(key)", forHTTPHeaderField: "Authorization")
                    let body = try await send(resultReq)
                    return try JSONDecoder().decode(JSON.self, from: body)
                case "IN_QUEUE": progress?(.queued(position: status.queue_position))
                default: progress?(.running)
                }
            }
        } catch is CancellationError {
            if let cancel = submitted.cancel_url, let url = URL(string: cancel) {
                var c = URLRequest(url: url)
                c.httpMethod = "PUT"
                c.setValue("Key \(key)", forHTTPHeaderField: "Authorization")
                _ = try? await session.data(for: c)
            }
            throw CancellationError()
        }
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 || code == 403 { throw FalError.unauthorized }
        guard (200..<300).contains(code) else { throw FalError.http(code, Self.message(from: data)) }
        return data
    }

    /// Pulls a readable message out of an error body (`detail` may be a string or a list).
    static func message(from data: Data) -> String {
        if let json = try? JSONDecoder().decode(JSON.self, from: data) {
            if let s = json["detail"]?.string { return s }
            if let list = json["detail"]?.array {
                let msgs = list.compactMap { $0["msg"]?.string }
                if !msgs.isEmpty { return msgs.joined(separator: "; ") }
            }
            if let s = json["error"]?.string ?? json["message"]?.string { return s }
        }
        return String(data: data.prefix(300), encoding: .utf8) ?? "unknown error"
    }

    /// Downloads a result file.
    func download(_ url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true else {
            throw FalError.failed("Could not download the result.")
        }
        return data
    }

    /// Quick key check: an invalid key fails fast with 401.
    func verifyKey() async throws {
        _ = try await run(AIModel.textToImageFast.defaultID,
                          input: ["prompt": "a single white dot on black", "num_inference_steps": 1,
                                  "image_size": "square"], timeout: 60)
    }
}
