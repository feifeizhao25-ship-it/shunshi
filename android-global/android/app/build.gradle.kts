import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.seasons.seasons"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    val keystoreProperties = Properties()
    val keystorePropertiesFile = rootProject.file("key.properties")
    val isReleaseBuild = gradle.startParameter.taskNames.any {
        it.lowercase().contains("release")
    }
    val allowDebugReleaseSigning = System.getenv("ALLOW_DEBUG_RELEASE_SIGNING") == "true"
    // Release signing: android/key.properties, or environment variables / CI secrets filled by the
    // owner (never committed): SS_ANDROID_KEYSTORE_PATH, SS_ANDROID_KEYSTORE_PASSWORD,
    // SS_ANDROID_KEY_ALIAS, SS_ANDROID_KEY_PASSWORD. No silent fallback to an empty password.
    val signingEnvNames = listOf(
        "SS_ANDROID_KEYSTORE_PATH",
        "SS_ANDROID_KEYSTORE_PASSWORD",
        "SS_ANDROID_KEY_ALIAS",
        "SS_ANDROID_KEY_PASSWORD",
    )
    val signingEnv = signingEnvNames.associateWith { System.getenv(it).orEmpty() }
    val hasEnvSigning = signingEnv.values.all { it.isNotEmpty() }
    if (keystorePropertiesFile.exists()) {
        keystoreProperties.load(keystorePropertiesFile.inputStream())
    } else if (hasEnvSigning) {
        keystoreProperties.setProperty("storeFile", signingEnv.getValue("SS_ANDROID_KEYSTORE_PATH"))
        keystoreProperties.setProperty("storePassword", signingEnv.getValue("SS_ANDROID_KEYSTORE_PASSWORD"))
        keystoreProperties.setProperty("keyAlias", signingEnv.getValue("SS_ANDROID_KEY_ALIAS"))
        keystoreProperties.setProperty("keyPassword", signingEnv.getValue("SS_ANDROID_KEY_PASSWORD"))
    } else if (isReleaseBuild && !allowDebugReleaseSigning) {
        val missing = signingEnv.filterValues { it.isEmpty() }.keys.joinToString(", ")
        throw GradleException(
            "Release keystore is required. Add android/key.properties or set " +
                "the signing environment variables (missing: $missing). " +
                "ALLOW_DEBUG_RELEASE_SIGNING=true is for CI smoke builds only.",
        )
    }
    val hasReleaseSigning = keystorePropertiesFile.exists() || hasEnvSigning

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    defaultConfig {
        applicationId = "com.seasons.seasons"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else if (allowDebugReleaseSigning) {
                signingConfigs.getByName("debug")
            } else {
                null
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
