import AVFoundation
import AVKit
import SwiftUI

/// Drop-in SwiftUI view for Banner and In-Feed placements with native AVKit video playback,
/// Mute/Unmute toggle, poster fallback, automatic 1000ms viewability timer, and click tracking.
public struct WekLoopAdSlotView: View {
    public let adUnitId: String
    public let darkMode: Bool
    public let country: String?
    public let onNoFill: ((String, Bool) -> Void)?

    @State private var creative: WekLoopAdCreative?
    @State private var loaded = false
    @State private var impressionSent = false
    @State private var isMuted = true
    @State private var isViewportVisible = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    public init(
        adUnitId: String,
        darkMode: Bool = true,
        country: String? = nil,
        onNoFill: ((String, Bool) -> Void)? = nil
    ) {
        self.adUnitId = adUnitId
        self.darkMode = darkMode
        self.country = country
        self.onNoFill = onNoFill
    }

    public var body: some View {
        Group {
            if let ad = creative {
                adCard(for: ad)
                    .background(
                        GeometryReader { geo in
                            Color.clear
                                .onAppear {
                                    isViewportVisible = isMostlyVisible(geo.frame(in: .global))
                                }
                                .onChange(of: geo.frame(in: .global)) { frame in
                                    isViewportVisible = isMostlyVisible(frame)
                                }
                        }
                    )
                    .task(id: "\(ad.eventToken)-\(scenePhase == .active)-\(isViewportVisible)") {
                        guard scenePhase == .active, isViewportVisible, !impressionSent else { return }
                        let minMs = (ad.format == .fullScreen || ad.format == .rewarded) ? 1500 : 1000
                        try? await Task.sleep(nanoseconds: UInt64(minMs) * 1_000_000)
                        if !Task.isCancelled && scenePhase == .active && isViewportVisible && !impressionSent {
                            impressionSent = true
                            await WekLoopAdsSdk.recordImpression(
                                eventToken: ad.eventToken,
                                viewDurationMs: minMs
                            )
                        }
                    }
            } else if loaded {
                EmptyView()
            }
        }
        .task(id: adUnitId) {
            let result = await WekLoopAdsSdk.requestAd(adUnitId: adUnitId, country: country)
            loaded = true
            switch result {
            case .filled(let ad):
                creative = ad
            case .noFill(let reason, let shouldFallback):
                creative = nil
                onNoFill?(reason, shouldFallback)
            }
        }
    }

    @ViewBuilder
    private func adCard(for ad: WekLoopAdCreative) -> some View {
        let bg = darkMode ? Color(red: 0.043, green: 0.059, blue: 0.078) : Color.white
        let fg = darkMode ? Color.white : Color(red: 0.06, green: 0.09, blue: 0.16)
        let sub = darkMode ? Color(red: 0.58, green: 0.64, blue: 0.72) : Color(red: 0.28, green: 0.33, blue: 0.41)
        let accent = Color(red: 0.086, green: 0.78, blue: 0.396)
        let badge = ad.isTestMode ? "TEST AD · WEKLOOP ADS" : "SPONSORED · \(ad.advertiserName.uppercased())"

        if ad.format == .inFeed {
            VStack(alignment: .leading, spacing: 0) {
                mediaHeader(for: ad, height: 180)
                VStack(alignment: .leading, spacing: 6) {
                    Text(badge)
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(accent)
                    Text(ad.headline ?? ad.advertiserName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(fg)
                    Text(ad.caption)
                        .font(.system(size: 12.5))
                        .foregroundColor(sub)
                        .lineLimit(2)
                    Button {
                        handleCta(ad)
                    } label: {
                        Text(ad.ctaLabel)
                            .font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(accent)
                            .foregroundColor(Color(red: 0.024, green: 0.075, blue: 0.043))
                            .cornerRadius(8)
                    }
                    .padding(.top, 6)
                }
                .padding(14)
            }
            .background(bg)
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(darkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.08)))
        } else {
            HStack(spacing: 10) {
                if let img = WekLoopAdsSdk.sanitizeHttpsUrl(ad.imageUrl), let url = URL(string: img) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.black.opacity(0.15)
                    }
                    .frame(width: 48, height: 48)
                    .clipped()
                    .cornerRadius(8)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(badge)
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundColor(accent)
                    Text(ad.headline ?? ad.advertiserName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                    Text(ad.caption)
                        .font(.system(size: 11.5))
                        .foregroundColor(sub)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Button {
                    handleCta(ad)
                } label: {
                    Text(ad.ctaLabel)
                        .font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(accent)
                        .foregroundColor(Color(red: 0.024, green: 0.075, blue: 0.043))
                        .cornerRadius(8)
                }
            }
            .padding(10)
            .background(bg)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(darkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.08)))
        }
    }

    @ViewBuilder
    private func mediaHeader(for ad: WekLoopAdCreative, height: CGFloat) -> some View {
        if let playback = WekLoopAdsSdk.sanitizeHttpsUrl(ad.playbackUrl), let videoUrl = URL(string: playback) {
            ZStack(alignment: .bottomTrailing) {
                WekLoopLoopingVideoView(url: videoUrl, isMuted: isMuted)
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .clipped()
                Button {
                    isMuted.toggle()
                } label: {
                    Label(isMuted ? "Muted" : "Sound", systemImage: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.72))
                        .clipShape(Capsule())
                }
                .padding(8)
            }
        } else if let img = WekLoopAdsSdk.sanitizeHttpsUrl(ad.imageUrl), let url = URL(string: img) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.black.opacity(0.2)
            }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .clipped()
        }
    }

    private func isMostlyVisible(_ frame: CGRect) -> Bool {
        guard frame.width >= 32, frame.height >= 32 else { return false }
        let screenBounds = UIScreen.main.bounds
        let visible = frame.intersection(screenBounds)
        guard !visible.isNull, !visible.isEmpty else { return false }
        let visibleArea = visible.width * visible.height
        let totalArea = frame.width * frame.height
        return totalArea > 0 && (visibleArea / totalArea) >= 0.5
    }

    private func handleCta(_ ad: WekLoopAdCreative) {
        Task {
            await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken)
        }
        if let url = WekLoopAdsSdk.sanitizeDestinationUrl(ad.destinationUrl) {
            openURL(url)
        }
    }
}

private struct WekLoopLoopingVideoView: UIViewRepresentable {
    let url: URL
    let isMuted: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        let item = AVPlayerItem(url: url)
        let queuePlayer = AVQueuePlayer(playerItem: item)
        queuePlayer.isMuted = isMuted
        let looper = AVPlayerLooper(player: queuePlayer, templateItem: item)
        context.coordinator.looper = looper
        context.coordinator.player = queuePlayer
        view.playerLayer.player = queuePlayer
        view.playerLayer.videoGravity = .resizeAspectFill
        queuePlayer.play()
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        context.coordinator.player?.isMuted = isMuted
    }

    static func dismantleUIView(_ uiView: PlayerContainerView, coordinator: Coordinator) {
        coordinator.player?.pause()
        coordinator.player?.removeAllItems()
        coordinator.looper?.disableLooping()
        coordinator.looper = nil
        coordinator.player = nil
        uiView.playerLayer.player = nil
    }

    final class Coordinator {
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
    }

    final class PlayerContainerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
