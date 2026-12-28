plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("maven-publish")
}

group = "com.wekloop"
version = "0.2.0"

android {
    namespace = "com.wekloop.ads"
    compileSdk = 34

    defaultConfig {
        minSdk = 21
        consumerProguardFiles("consumer-rules.pro")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    publishing {
        singleVariant("release") {
            withSourcesJar()
        }
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
}

afterEvaluate {
    publishing {
        publications {
            create<MavenPublication>("release") {
                from(components["release"])
                groupId = "com.wekloop"
                artifactId = "ads-sdk"
                version = "0.2.0"

                pom {
                    name.set("WekLoop Ads SDK for Android")
                    description.set("Official Android Kotlin SDK for the WekLoop Ads Audience Network (ZMW Mobile Money monetization).")
                    url.set("https://wekloop.com/developers/ads-sdk")
                    licenses {
                        license {
                            name.set("MIT License")
                            url.set("https://opensource.org/licenses/MIT")
                        }
                    }
                    developers {
                        developer {
                            id.set("wekloop")
                            name.set("WekPlug Technologies Limited")
                            email.set("ads@wekloop.com")
                        }
                    }
                    scm {
                        connection.set("scm:git:https://github.com/wekloopapp/wekloop-ads-sdk.git")
                        developerConnection.set("scm:git:ssh://github.com/wekloopapp/wekloop-ads-sdk.git")
                        url.set("https://github.com/wekloopapp/wekloop-ads-sdk")
                    }
                }
            }
        }
    }
}
