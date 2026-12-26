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
}

public enum WekLoopAdRequestResult: Sendable {
    case filled(WekLoopAdCreative)
    case noFill(reason: String, shouldFallback: Bool)
}

/// Official Swift client for the WekLoop Ads Audience Network.
public final class WekLoopAdsSdk: @unchecked Sendable {
    public static let shared = WekLoopAdsSdk()

    private let lock = NSLock()
    private var apiKey: String?
    private var apiBaseUrl = "https://api.wekloop.com/v1"
    private var defaultCountry: String?

    private init() {}

    public static func initialize(
        apiKey: String,
        apiBaseUrl: String = "https://api.wekloop.com/v1",
        country: String? = nil
    ) {
        shared.lock.lock()
        defer { shared.lock.unlock() }
        shared.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        shared.apiBaseUrl = apiBaseUrl.replacingOccurrences(of: #"/+$"#, with: "", options: .regularExpression)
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
            let creative = WekLoopAdCreative(
                adUnitId: (json["adUnitId"] as? String) ?? adUnitId,
                format: WekLoopAdFormat(rawValue: formatRaw) ?? .banner,
                eventToken: (json["eventToken"] as? String) ?? "",
                isTestMode: (json["isTestMode"] as? Bool) == true,
                fallbackToAdMob: (json["fallbackToAdMob"] as? Bool) ?? true,
                advertiserName: (c["advertiserName"] as? String) ?? "WekLoop",
                headline: c["headline"] as? String,
                caption: (c["caption"] as? String) ?? "",
                imageUrl: c["imageUrl"] as? String,
                playbackUrl: c["playbackUrl"] as? String,
                ctaLabel: (c["ctaLabel"] as? String) ?? "Learn More",
                destinationUrl: (c["destinationUrl"] as? String) ?? "https://wekloop.com"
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

        let (data, _) = try await URLSession.shared.data(for: request)
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }
}
