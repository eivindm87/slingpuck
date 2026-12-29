import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.isFile) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}

val isOfflineDemo = (project.findProperty("target") as? String)
    ?.replace('\\', '/')
    ?.endsWith("lib/offline_demo.dart") == true

android {
    namespace = "com.slingpuck.sling_puck"
    compileSdk = maxOf(36, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (isOfflineDemo) {
            "com.slingpuck.sling_puck.demo"
        } else {
            "com.slingpuck.sling_puck"
        }
        manifestPlaceholders["appDisplayName"] =
            if (isOfflineDemo) "Sling Puck Demo" else "Sling Puck"
        manifestPlaceholders["authRedirectScheme"] =
            if (isOfflineDemo) "slingpuck-demo" else "slingpuck"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = maxOf(36, flutter.targetSdkVersion)
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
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

val validateReleaseSigning = tasks.register("validateReleaseSigningConfig") {
    doLast {
        val requiredKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        if (!keystorePropertiesFile.isFile ||
            requiredKeys.any { keystoreProperties.getProperty(it).isNullOrBlank() }
        ) {
            throw GradleException(
                "Release signing requires android/key.properties. See the README release instructions."
            )
        }
        if (!file(keystoreProperties.getProperty("storeFile")).isFile) {
            throw GradleException("The release keystore specified in android/key.properties does not exist.")
        }
    }
}

tasks.configureEach {
    if (name.matches(Regex("(?i)(assemble|bundle|package).*release"))) {
        dependsOn(validateReleaseSigning)
    }
}
