import Foundation

public enum WekLoopAdFormat: String, Sendable {
    case banner = "banner"
    case inFeed = "native_card"
    case fullScreen = "interstitial"
    case rewarded = "rewarded"
}

public struct WekLoopAdCreative: Sendable {
    public let adUnitId: String
    public let format: WekLoopAdFormat
    public let eventToken: String
    public let isTestMode: Bool
    public let fallbackToAdMob: Bool
    public let advertiserName: String
    public let headline: String?
    public let caption: String
    public let imageUrl: String?
    public let playbackUrl: String?
    public let ctaLabel: String
    public let destinationUrl: String
}

public struct WekLoopAdReward: Sendable {
    public let type: String
    public let amount: Int
    public let adUnitId: String
    public let eventToken: String?
    public let rewardReceipt: String?

    public init(
        type: String,
        amount: Int,
        adUnitId: String,
        eventToken: String? = nil,
        rewardReceipt: String? = nil
    ) {
        self.type = type
        self.amount = amount
        self.adUnitId = adUnitId
        self.eventToken = eventToken
        self.rewardReceipt = rewardReceipt
    }
}

public enum WekLoopAdRequestResult: Sendable {
    case filled(WekLoopAdCreative)
    case noFill(reason: String, shouldFallback: Bool)
}

private final class NoRedirectSessionDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// Official Swift client for the WekLoop Ads Audience Network.
public final class WekLoopAdsSdk: @unchecked Sendable {
    public static let shared = WekLoopAdsSdk()

    private let lock = NSLock()
    private let noRedirectSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 8
        return URLSession(configuration: config, delegate: NoRedirectSessionDelegate(), delegateQueue: nil)
    }()
    private var apiKey: String?
    private var apiBaseUrl = "https://api.wekloop.com/v1"
    private var defaultCountry: String?

    private init() {}

    public static func sanitizeHttpsUrl(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              let url = components.url else {
            return nil
        }
        return url.absoluteString
    }

    public static func sanitizeDestinationUrl(_ raw: String?) -> URL? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        if let safeHttps = sanitizeHttpsUrl(trimmed), let url = URL(string: safeHttps) {
            return url
        }
        if trimmed.lowercased().hasPrefix("tel:") {
            let number = String(trimmed.dropFirst(4))
            let pattern = #"^\+?[0-9][0-9\-\.\s\(\)]{4,22}$"#
            if !number.contains("*"), !number.contains("#"), !number.contains("%"),
               number.range(of: pattern, options: .regularExpression) != nil {
                let compact = number.replacingOccurrences(of: " ", with: "")
                return URL(string: "tel:\(compact)")
            }
        }
        return nil
    }

    private static func validateApiBaseUrl(_ raw: String) -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"/+$"#, with: "", options: .regularExpression)
        guard let components = URLComponents(string: cleaned),
              let host = components.host?.lowercased(), !host.isEmpty,
              let scheme = components.scheme?.lowercased(),
              components.user == nil, components.password == nil else {
            return "https://api.wekloop.com/v1"
        }
        let isLoopback = host == "localhost" || host == "127.0.0.1" || host == "::1"
        if scheme == "https" || (scheme == "http" && isLoopback) {
            return cleaned
        }
        return "https://api.wekloop.com/v1"
    }

    public static func initialize(
        apiKey: String,
        apiBaseUrl: String = "https://api.wekloop.com/v1",
        country: String? = nil
    ) {
        shared.lock.lock()
        defer { shared.lock.unlock() }
        shared.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        shared.apiBaseUrl = validateApiBaseUrl(apiBaseUrl)
        shared.defaultCountry = country?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    public static func requestAd(
        adUnitId: String,
        country: String? = nil,
        deviceId: String? = nil
    ) async -> WekLoopAdRequestResult {
        shared.lock.lock()
        let fallbackCountry = shared.defaultCountry
        shared.lock.unlock()

        var body: [String: Any] = ["adUnitId": adUnitId]
        if let resolvedCountry = (country?.uppercased() ?? fallbackCountry), !resolvedCountry.isEmpty {
            body["country"] = resolvedCountry
        }
        if let deviceId, !deviceId.isEmpty {
            body["deviceId"] = deviceId
        }

        do {
            let json = try await shared.post(path: "/ads-sdk/request", body: body)
            guard (json["fill"] as? Bool) == true else {
                return .noFill(
                    reason: (json["reason"] as? String) ?? "no_fill",
                    shouldFallback: (json["fallbackToAdMob"] as? Bool) ?? true
                )
            }
            let c = (json["creative"] as? [String: Any]) ?? [:]
            let formatRaw = (json["format"] as? String) ?? "banner"
            let rawDest = c["destinationUrl"] as? String
            let safeDest = sanitizeDestinationUrl(rawDest)?.absoluteString ?? "https://wekloop.com"
            let creative = WekLoopAdCreative(
                adUnitId: (json["adUnitId"] as? String) ?? adUnitId,
                format: WekLoopAdFormat(rawValue: formatRaw) ?? .banner,
                eventToken: (json["eventToken"] as? String) ?? "",
                isTestMode: (json["isTestMode"] as? Bool) == true,
                fallbackToAdMob: (json["fallbackToAdMob"] as? Bool) ?? true,
                advertiserName: (c["advertiserName"] as? String) ?? "WekLoop",
                headline: c["headline"] as? String,
                caption: (c["caption"] as? String) ?? "",
                imageUrl: sanitizeHttpsUrl(c["imageUrl"] as? String),
                playbackUrl: sanitizeHttpsUrl(c["playbackUrl"] as? String),
                ctaLabel: (c["ctaLabel"] as? String) ?? "Learn More",
                destinationUrl: safeDest
            )
            return .filled(creative)
        } catch {
            return .noFill(reason: error.localizedDescription, shouldFallback: true)
        }
    }

    public static func recordImpression(
        eventToken: String,
        viewDurationMs: Int,
        deviceId: String? = nil
    ) async {
        var body: [String: Any] = [
            "eventToken": eventToken,
            "viewDurationMs": viewDurationMs
        ]
        if let deviceId, !deviceId.isEmpty { body["deviceId"] = deviceId }
        _ = try? await shared.post(path: "/ads-sdk/impression", body: body)
    }

    public static func recordClick(
        eventToken: String,
        deviceId: String? = nil
    ) async {
        var body: [String: Any] = ["eventToken": eventToken]
        if let deviceId, !deviceId.isEmpty { body["deviceId"] = deviceId }
        _ = try? await shared.post(path: "/ads-sdk/click", body: body)
    }

    /// Verifies rewarded completion with the server and returns a response containing `rewardReceipt` when valid.
    public static func recordRewardComplete(
        eventToken: String,
        watchDurationMs: Int,
        deviceId: String? = nil,
        userId: String? = nil,
        customData: String? = nil
    ) async -> [String: Any]? {
        var body: [String: Any] = [
            "eventToken": eventToken,
            "watchDurationMs": watchDurationMs
        ]
        if let deviceId, !deviceId.isEmpty { body["deviceId"] = deviceId }
        if let userId, !userId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["userId"] = userId.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let customData, !customData.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["customData"] = customData.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let res = try? await shared.post(path: "/ads-sdk/reward-complete", body: body),
              (res["verified"] as? Bool) == true else {
            return nil
        }
        return res
    }

    private func post(path: String, body: [String: Any]) async throws -> [String: Any] {
        lock.lock()
        let key = apiKey
        let base = apiBaseUrl
        lock.unlock()

        guard let key, !key.isEmpty, let url = URL(string: base + path) else {
            throw NSError(
                domain: "WekLoopAdsSdk",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Call WekLoopAdsSdk.initialize(apiKey:) first."]
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-wekloop-sdk-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await noRedirectSession.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            return ["ok": false, "fill": false, "reason": "http_\(status)", "fallbackToAdMob": true]
        }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }
}
