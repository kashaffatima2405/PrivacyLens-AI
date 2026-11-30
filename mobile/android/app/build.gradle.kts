plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.privacylens.app"
    // Flutter manages compileSdk / targetSdk / minSdk (36 / 36 / 24 on Flutter 3.47).
    // Do not hard-code a lower number here — that is the most common
    // checkDebugAarMetadata failure.
    compileSdk = flutter.compileSdkVersion
    // Preserved local correction: NDK 28.2.13676358 was installed on
    // Muhammad's laptop. flutter.ndkVersion would pick a different
    // NDK, so pin the installed one here.
    ndkVersion = "28.2.13676358"

    compileOptions {
        // Bytecode target stays Java 17 (Flutter / AGP requirement).
        // The JDK that RUNS Gradle must be Java 21, not Java 25:
        // set JAVA_HOME to your Java 21 install before running
        // Flutter (see README > Java 21). Do not change this to 21
        // — sourceCompatibility 21 needs AGP/Gradle changes and is
        // not what was tested (analyze passed with 17 + JDK 21).
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.privacylens.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for a production release.
            // For Phase 1 demo builds, the debug signing config is used
            // by `flutter run --release` only if you configure it.
            // `flutter run` (debug) and `flutter build apk --debug` work as-is.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Phase 2 only: WorkManager for the periodic new-app check.
    // 2.10.0 is the stable release that targets API 36-era tooling;
    // no other new Android dependency was added.
    implementation("androidx.work:work-runtime-ktx:2.10.0")
    // Phase 5: on-device OCR for the screenshot / PDF scanner.
    // The bundled Latin text model runs fully offline on the phone.
    implementation("com.google.mlkit:text-recognition:16.0.1")
}
