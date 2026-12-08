plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.raiyansarker.synapse"
    compileSdk = 36 // <--- CHANGED TO 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications is built against newer java.time APIs.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.raiyansarker.synapse"
        minSdk = flutter.minSdkVersion
        targetSdk = 36 // <--- CHANGED TO 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // One flavor per bank app. The flavor supplies the launcher name, the bundle
    // id suffix and — from src/<flavor>/res — the icon, so two builds of the same
    // code can sit side by side on a phone as different apps.
    //   flutter build apk --release --flavor city --dart-define=BANK=city
    flavorDimensions += "bank"
    productFlavors {
        create("brac") {
            dimension = "bank"
            resValue("string", "app_name", "BRAC Bank")
        }
        create("city") {
            dimension = "bank"
            resValue("string", "app_name", "City Bank")
            applicationIdSuffix = ".city"
        }
    }

    signingConfigs {
        create("release") {
            storeFile = file("ci-keystore.jks")
            storePassword = "synapse123"
            keyAlias = "synapse"
            keyPassword = "synapse123"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
