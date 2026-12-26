# Publishing the Official WekLoop Ads SDK Packages

Never make the main private WekLoop monorepo public. Mirror **only** the `packages/wekloop-ads-sdk/` directory into a dedicated **public** GitHub repository:

```
https://github.com/wekloopapp/wekloop-ads-sdk
```

---

## 1. Mirror SDKs to Public GitHub Repo (One-Time Setup)

From your private WekLoop repo root:

```powershell
# Copy only the SDK folder into a fresh public repo directory
mkdir ..\wekloop-ads-sdk
Copy-Item -Recurse packages\wekloop-ads-sdk\* ..\wekloop-ads-sdk\
Copy-Item -Recurse packages\wekloop-ads-sdk\.github ..\wekloop-ads-sdk\.github -ErrorAction SilentlyContinue
cd ..\wekloop-ads-sdk
git init
git branch -M main
git add .
git commit -m "chore: initial official SDK release v0.2.0"
git remote add origin https://github.com/wekloopapp/wekloop-ads-sdk.git
git push -u origin main
git tag v0.2.0
git push origin v0.2.0
```

---

## 2. Publish Flutter Packages to **pub.dev** (`wekloop_ads_sdk` & `wekloop_ads_video`)

Your verified publisher `wekloop.com` is already registered on pub.dev.

```powershell
# Core SDK (lightweight, zero video_player dependency)
cd ..\wekloop-ads-sdk\flutter
dart pub publish --dry-run
dart pub publish

# Optional native video companion
cd ..\flutter-video
dart pub publish --dry-run
dart pub publish
```

After the first upload, go to **https://pub.dev/packages/wekloop_ads_sdk/admin** (and `wekloop_ads_video/admin`):
1. Transfer ownership to the verified publisher **`wekloop.com`**.
2. Enable **Automated publishing from GitHub Actions** pointing to `wekloopapp/wekloop-ads-sdk` (workflow `.github/workflows/publish-pubdev.yml`, tag pattern `v{{version}}`).

---

## 3. Publish Web & React Package to **npm** (`@wekloop/ads-sdk`)

1. Sign in at https://www.npmjs.com and create the free **`@wekloop`** organization.
2. Publish locally for the initial release:

```powershell
cd ..\wekloop-ads-sdk\web
npm login
npm pack --dry-run
npm publish --access public
```

3. Afterwards, enable **Trusted Publishing (GitHub Actions OIDC)** on npmjs.com pointing to `wekloopapp/wekloop-ads-sdk` and `.github/workflows/publish-npm.yml`.

---

## 4. iOS (Swift Package Manager & CocoaPods)

- **Swift Package Manager:** Pushing the `v0.2.0` tag to `https://github.com/wekloopapp/wekloop-ads-sdk` makes it immediately installable in Xcode (`File → Add Package Dependencies…`).
- **CocoaPods (optional):** Run `pod trunk register ads@wekloop.com "WekLoop"` once, then `pod trunk push ios/WekLoopAds.podspec`.

*(Note: For Xcode SPM discovery at the root of the public repo, if you prefer a top-level `Package.swift`, keep `ios/Package.swift` mirrored in a dedicated `wekloop-ads-ios` repo or symlink at the root.)*

---

## 5. Android (JitPack & Maven Central)

- **JitPack (instant):** Pushing tag `v0.2.0` to `github.com/wekloopapp/wekloop-ads-sdk` enables:
  ```kotlin
  implementation("com.github.wekloopapp:wekloop-ads-sdk:0.2.0")
  ```
- **Maven Central (Sonatype Central Portal):**
  1. Sign in at https://central.sonatype.com and verify the **`com.wekloop`** namespace via DNS `TXT`.
  2. Configure GPG signing + `com.vanniktech.maven.publish` in `android/wekloop-ads/build.gradle.kts`.
  3. Run `./gradlew :wekloop-ads:publishAndReleaseToMavenCentral`.
  Developers can then install with zero extra repository config:
  ```kotlin
  implementation("com.wekloop:ads-sdk:0.2.0")
  ```
