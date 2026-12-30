# WekLoop Ads SDK for Android (Kotlin)

Official Android Kotlin library for the **WekLoop Ads Audience Network**.

## Installation

### JitPack
Add JitPack to `settings.gradle.kts`:
```kotlin
dependencyResolutionManagement {
    repositories {
        maven { url = uri("https://jitpack.io") }
    }
}
```
Then add the dependency in your app module `build.gradle.kts`:
```kotlin
dependencies {
    implementation("com.github.wekloopapp:wekloop-ads-sdk:0.3.2")
}
```

### Maven Central (once `com.wekloop` namespace is verified)
```kotlin
dependencies {
    implementation("com.wekloop:ads-sdk:0.3.2")
}
```

## Quickstart
```kotlin
// 1. Initialize once in Application.onCreate()
WekLoopAdsSdk.initialize(apiKey = "wk_pub_YOUR_KEY", country = "ZM")

// 2. Render Banner or In-Feed with WekLoopAdView
val adView = WekLoopAdView(context)
adView.onNoFill = { reason, shouldFallback ->
    // Optional custom fallback
}
adView.loadAd(adUnitId = "wk_unit_YOUR_UNIT_ID", darkMode = true)
```

For full REST API details, ownership verification, and ZMW payouts, visit [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk).
