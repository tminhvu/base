import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Pick the Dart entry point per flavor by inspecting the running Gradle task.
val runningTasks = gradle.startParameter.taskNames.joinToString(" ").lowercase()
if (runningTasks.contains("dev")) {
    project.extra.set("target", "lib/main_dev.dart")
} else if (runningTasks.contains("prod")) {
    project.extra.set("target", "lib/main_prod.dart")
}

// Firebase — google-services processes the per-flavor google-services.json
// under android/app/src/<flavor>/ at build time, the Crashlytics plugin
// uploads mapping/NDK symbols during release builds.
//
// A dev build without its file goes on without Firebase, so a new app runs
// before its Firebase projects exist. Prod never does: a store build would send
// no crash reports, and nobody would notice.
if (runningTasks.contains("dev") && !file("src/dev/google-services.json").exists()) {
    // Not `warn`: the Flutter tool runs Gradle so that only this level shows.
    logger.quiet(
        "WARNING: no Firebase in this dev build: " +
            "android/app/src/dev/google-services.json is missing.",
    )
} else {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

android {
    // TODO(human): real namespace / applicationId (tool/rename_app.dart).
    namespace = "com.example.base_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // Firestore pulls Bouncy Castle + jspecify — their jars all ship
    // META-INF/versions/9/OSGI-INF/MANIFEST.MF, which fails the AGP merge
    // task. OSGi manifests are irrelevant on Android.
    packaging {
        resources {
            excludes += "META-INF/versions/9/OSGI-INF/**"
        }
    }

    // AGP 9 turns `resValue` off by default; the flavors set `app_name` with it.
    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "com.example.base_app"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "default"

    productFlavors {
        create("dev") {
            dimension = "default"
            applicationIdSuffix = ".dev"
            resValue(
                type = "string",
                name = "app_name",
                value = "(DEV) Base App",
            )
        }
        create("prod") {
            dimension = "default"
            resValue(
                type = "string",
                name = "app_name",
                value = "Base App",
            )
        }
    }

    // Every ABI the Flutter Gradle plugin puts on `defaultConfig` (arm, arm64,
    // x86_64), so x86_64 emulators run the app. An app that must be ARM only
    // (a native SDK with no x86_64 libraries) replaces them on
    // `defaultConfig`: AGP adds a flavor's or build type's
    // filters to `defaultConfig`'s rather than narrowing them, and refuses
    // any filter beside `--split-per-abi`.

    buildTypes {
        release {
            // TODO(human): add a real release signingConfig (key.properties is
            // gitignored). A debug-signed release must NOT reach a store.
            // Until then `flutter run --release` falls back to debug keys:
            signingConfig = signingConfigs.getByName("debug")
            // R8 code + resource shrinking. Add keep rules for any
            // reflection-based SDK to proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

// Kotlin's own DSL for the JVM target: `android { kotlinOptions }` is
// deprecated in Kotlin 2.x.
kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
