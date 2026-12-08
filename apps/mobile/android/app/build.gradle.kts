plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Which bank app this build is, driven from the command line:
//   flutter build apk --release -Pbank=city --dart-define=BANK=city
// BRAC keeps the original bundle id; City gets a ".city" suffix so both apps can
// sit on the same phone, each under its own launcher name.
val bank = (project.findProperty("bank") as String?) ?: "brac"
val isCity = bank == "city"

android {
    namespace = "com.raiyansarker.synapse"
    compileSdk = 36 // <--- CHANGED TO 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.raiyansarker.synapse"
        if (isCity) applicationIdSuffix = ".city"
        resValue("string", "app_name", if (isCity) "City Bank" else "BRAC Bank")
        minSdk = flutter.minSdkVersion
        targetSdk = 36 // <--- CHANGED TO 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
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

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
