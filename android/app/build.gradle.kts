plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "uz.twivdev.vaqtida"
    // permission_handler needs 37 (flutter_local_notifications 35). This is
    // only what the app compiles against; minSdk decides which phones install it.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (its README), whatever the minSdk.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "uz.twivdev.vaqtida"
        // 26: yandex_maps_mapkit_lite's floor (docs/PLAN.md, Phase 0).
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml. Split APKs add 1000 * ABI number automatically.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Debug keys until the upload keystore exists (docs/PLAN.md, Phase 7).
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
