plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.retro.mymusic.my_music"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.retro.mymusic.my_music"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

// Direct Gradle builds can inherit an older Flutter version from local.properties.
// Never package that stale version under a new release tag.
val verifyReleaseVersion by tasks.registering {
    val manifest = layout.projectDirectory.file("../../pubspec.yaml")
    val androidVersion = "${flutter.versionName}+${flutter.versionCode}"
    inputs.file(manifest)
    inputs.property("androidVersion", androidVersion)
    doLast {
        val expected = manifest.asFile.readLines()
            .first { it.startsWith("version:") }
            .substringAfter(':').substringBefore('#').trim()
        check(androidVersion == expected) {
            "Android reports $androidVersion but pubspec.yaml declares $expected. " +
                "Run flutter build apk --release from the project root to refresh the version."
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyReleaseVersion)
}

dependencies {
    implementation("org.bouncycastle:bcprov-jdk18on:1.79")
}
