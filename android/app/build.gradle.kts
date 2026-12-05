import java.util.Properties

// Release signing key, kept OUTSIDE the repo (see android/key.properties,
// which is git-ignored). Without it, release builds fall back to the debug key.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.verixa.verixa"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.verixa.verixa"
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
        // Truecaller SDK client ID (not secret): Truecaller developer console
        // -> project Verixa -> Android credential.
        manifestPlaceholders["truecallerClientId"] = "5ulu0dqyonrhlqym-t6owpojelqghgqmmfkesuhn-sm"
    }

    packaging {
        jniLibs {
            // Compress native libraries inside the APK: about half the download
            // size, at the cost of the phone unpacking them once at install.
            useLegacyPackaging = true

            // `flutter build apk --target-platform android-arm64` only adds the
            // Flutter engine for that ABI, but some plugins ship libraries for
            // every ABI. A 64-bit phone would then install the 32-bit APK as
            // 64-bit, find no 64-bit engine and crash. Drop the other ABIs.
            val abis = mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64")
            val target = abis[project.findProperty("target-platform") as String?]
            if (target != null) {
                (abis.values + "x86").filter { it != target }.forEach { excludes += "lib/$it/**" }
            }
        }
    }

    signingConfigs {
        if (keyProperties.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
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
