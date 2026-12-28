Pod::Spec.new do |s|
  s.name             = 'WekLoopAds'
  s.version          = '0.2.0'
  s.summary          = 'Official iOS Swift SDK for the WekLoop Ads Audience Network.'
  s.description      = 'Monetize iOS apps across Zambia and Africa with Banner, In-Feed, Full Screen, and Rewarded ads with AVKit video support and ZMW Mobile Money payouts.'
  s.homepage         = 'https://wekloop.com/developers/ads-sdk'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'WekPlug Technologies Limited' => 'ads@wekloop.com' }
  s.source           = { :git => 'https://github.com/wekloopapp/wekloop-ads-sdk.git', :tag => "v#{s.version}" }
  s.ios.deployment_target = '15.0'
  s.swift_version    = '5.9'
  s.source_files     = 'ios/Sources/WekLoopAds/**/*.swift'
  s.resource_bundles = { 'WekLoopAdsPrivacy' => ['ios/Sources/WekLoopAds/PrivacyInfo.xcprivacy'] }
  s.frameworks       = 'SwiftUI', 'AVKit', 'AVFoundation'
end
