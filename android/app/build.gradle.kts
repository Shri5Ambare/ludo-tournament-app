import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Play statistics need the Firebase project's file; see SETUP.md. Without it the
// app builds and runs the same, with statistics off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Your own signing key; see SETUP.md. Without it, release builds are signed with
// the debug key, which installs on a phone but is refused by Google Play.
val keyFile = rootProject.file("key.properties")
val keys = Properties().apply {
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}

android {
    namespace = "com.ssitnexus.ludo_tournament_app"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true // for flutter_local_notifications
    }

    defaultConfig {
        // Can never change once the app is on Google Play
        applicationId = "com.ssitnexus.ludo_tournament_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24 // required by google_mobile_ads
        targetSdk = 36
        // Both come from `version` in pubspec.yaml
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = project.property("admobAppId") as String
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = rootProject.file("app").resolve(keys.getProperty("storeFile"))
                storePassword = keys.getProperty("storePassword")
                keyAlias = keys.getProperty("keyAlias")
                keyPassword = keys.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (keyFile.exists()) "release" else "debug"
            )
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
