plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.reachly.reachly_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications 22.x 的硬要求（AAR metadata 检查会拦）：
        // 它用了 java.time 等高版本库 API，老设备上靠 desugar 补齐。
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // 与 iOS 的 PRODUCT_BUNDLE_IDENTIFIER（com.reachly.app）保持一致 ——
        // Firebase / 后台按包名识别客户端，两边对不上会出现「iOS 能登、Android 不行」。
        applicationId = "com.reachly.app"
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // agora_rtc_engine 要求 minSdk >= 21（模板默认已更高，不动）。
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
