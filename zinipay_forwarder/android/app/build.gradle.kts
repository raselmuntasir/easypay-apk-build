import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.zinipay.payflow_agent"
    compileSdk = 36

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.rasel.easypay"
        minSdk = maxOf(flutter.minSdkVersion, 24) // Android 7.0+ (required for V2/V3 APK signature security & modern TLS)
        targetSdk = 34 // Android 14 (Universal Production Compatibility)
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        ndk {
            abiFilters.clear()
            abiFilters.add("arm64-v8a")
        }
    }

    signingConfigs {
        create("release") {
            val keystorePropsFile = rootProject.file("key.properties")
            val props = Properties()
            if (keystorePropsFile.exists()) {
                keystorePropsFile.inputStream().use { stream -> props.load(stream) }
            }
            val resolvedStoreFile = System.getenv("ANDROID_KEYSTORE_PATH") ?: props.getProperty("storeFile")
            if (!resolvedStoreFile.isNullOrBlank()) {
                storeFile = file(resolvedStoreFile)
            }
            keyAlias = System.getenv("ANDROID_KEY_ALIAS") ?: props.getProperty("keyAlias") ?: ""
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD") ?: props.getProperty("keyPassword") ?: ""
            storePassword = System.getenv("ANDROID_STORE_PASSWORD") ?: props.getProperty("storePassword") ?: ""
            enableV1Signing = false
            enableV2Signing = true
            enableV3Signing = true
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = signingConfigs.getByName("release")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    implementation("androidx.security:security-crypto:1.1.0-alpha06")
}
