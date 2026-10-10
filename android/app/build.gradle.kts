import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// android/key.properties (git-ignored; docs/RELEASE.md): the upload key. Without
// it, release builds are signed with the debug key, fine for a test phone
// but not for the pilot: an APK signed with another key cannot update it.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasUploadKey = keystoreProperties.getProperty("storeFile") != null
if (!hasUploadKey) {
    gradle.taskGraph.whenReady {
        if (allTasks.any { it.name.contains("Release") }) {
            // stderr: flutter build hides Gradle's own log unless -v.
            System.err.println(
                "Vaqtida: no android/key.properties, so this release build is " +
                    "signed with the debug key (docs/RELEASE.md).",
            )
        }
    }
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

        // Only the ABIs `flutter build --target-platform` asked for: MapKit
        // ships a 20-30 MB library for every ABI, and Flutter filters only
        // its own. Not with --split-per-abi, which sets the ABIs itself.
        val abiOf = mapOf(
            "android-arm" to "armeabi-v7a",
            "android-arm64" to "arm64-v8a",
            "android-x64" to "x86_64",
        )
        val platforms = (project.findProperty("target-platform") as String?)?.split(",")
        if (platforms != null && project.findProperty("split-per-abi") == null) {
            ndk {
                abiFilters.clear() // Flutter put every ABI here
                abiFilters += platforms.mapNotNull { abiOf[it.trim()] }
            }
        }
    }

    packaging {
        // Native libraries compressed inside the APK: about half the
        // download for pilot users on mobile data (docs/RELEASE.md).
        jniLibs { useLegacyPackaging = true }
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "upload" else "debug")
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
    // MapKit's location manager (its Flutter quick start asks for it).
    implementation("com.google.android.gms:play-services-location:21.1.0")
}

flutter {
    source = "../.."
}
