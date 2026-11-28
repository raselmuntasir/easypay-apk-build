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
        minSdk = maxOf(flutter.minSdkVersion, 21) // Android 5.0 Lollipop (required by flutter_secure_storage)
        targetSdk = 34 // Android 14 (Universal Production Compatibility)
        versionCode = 6
        versionName = "1.4.1"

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
            enableV1Signing = true
            enableV2Signing = true
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            isShrinkResources = false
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
