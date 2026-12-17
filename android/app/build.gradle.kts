plugins {
    id("com.android.application")
    // Reads src/<flavour>/google-services.json (Firebase client config).
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.technamah.foresight"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.technamah.foresight"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // R8 code and resource shrinking (build prompt section 9). The
            // Flutter Gradle plugin turns both on for release; set here so
            // nothing turns them off unnoticed.
            isMinifyEnabled = true
            isShrinkResources = true
            // TODO(owner): the Play upload key (Sprint 7 spec S7-2). Debug
            // keys until then, so `flutter run --release` works; Play App
            // Signing holds the app signing key.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    buildFeatures {
        // AGP 9 turns resValue() off by default ("contains custom resource values, but the
        // feature is disabled").
        resValues = true
    }

    flavorDimensions += "environment"

    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Foresight Dev")
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Foresight Staging")
        }
        create("prod") {
            dimension = "environment"
            resValue("string", "app_name", "Foresight")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
