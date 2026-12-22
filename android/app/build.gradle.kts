import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Written by tool/create_signing_key.ps1 and never committed.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties().apply {
    if (keyPropertiesFile.exists()) keyPropertiesFile.inputStream().use(::load)
}

android {
    namespace = "com.asevouh.amdait"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.asevouh.amdait"
        // API 26 provides java.time and notification channels without desugaring or fallbacks.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Only the Dart tests need this library; on Android sqflite uses the SQLite of
    // the system. It would also claim support for ABIs that lack the Flutter engine.
    packaging {
        jniLibs.excludes += "**/libsqlite3.so"
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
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
        }
    }
}

// A release signed with another key could never be updated in place, so there is
// no fallback to the debug key.
gradle.taskGraph.whenReady {
    val packagesRelease = allTasks.any {
        it.project == project && it.name in setOf("packageRelease", "signReleaseBundle")
    }
    if (packagesRelease && !keyPropertiesFile.exists()) {
        throw GradleException(
            "android/key.properties is missing. Create the signing key with tool/create_signing_key.ps1.",
        )
    }
}

flutter {
    source = "../.."
}

dependencies {
    testImplementation("junit:junit:4.13.2")
    // The org.json of android.jar is only a stub on the JVM.
    testImplementation("org.json:json:20240303")
}

// The recurrence cases are shared with the Dart tests.
tasks.withType<Test>().configureEach {
    val fixtures = rootProject.file("../test/fixtures")
    inputs.dir(fixtures)
    systemProperty("amdait.fixtures", fixtures.absolutePath)
}
