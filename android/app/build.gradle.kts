import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localProperties.load(FileInputStream(localPropertiesFile))
}

val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) {
    keyProperties.load(FileInputStream(keyPropertiesFile))
}

val releaseStorePath: String? = keyProperties.getProperty("storeFile") ?: System.getenv("KEYSTORE_PATH")
val releaseStorePassword: String? = keyProperties.getProperty("storePassword") ?: System.getenv("KEYSTORE_PASSWORD")
val releaseKeyAlias: String? = keyProperties.getProperty("keyAlias") ?: System.getenv("KEY_ALIAS")
val releaseKeyPassword: String? = keyProperties.getProperty("keyPassword") ?: System.getenv("KEY_PASSWORD")
val hasReleaseSigning = !releaseStorePath.isNullOrBlank() &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank() &&
    !releaseKeyPassword.isNullOrBlank()

val mapsApiKey: String = localProperties.getProperty("MAPS_API_KEY") ?: ""

android {
    namespace = "com.scanandgo.scan_and_go"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.scanandgo.scan_and_go"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey
    }

    // AGP 9'da resValues varsayılan olarak kapalı. Ürün lezzetlerinde
    // resValue(...) kullandığımız için açıkça etkinleştirmek gerekiyor,
    // aksi halde "Product Flavor dev contains custom resource values,
    // but the feature is disabled." hatası alınır.
    buildFeatures {
        resValues = true
    }

    flavorDimensions += "default"
    productFlavors {
        create("dev") {
            dimension = "default"
            resValue("string", "app_name", "Scan & Go (Dev)")
        }
        create("staging") {
            dimension = "default"
            resValue("string", "app_name", "Scan & Go (Staging)")
        }
        create("prod") {
            dimension = "default"
            resValue("string", "app_name", "Scan & Go")
        }
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                storeFile = rootProject.file(releaseStorePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                logger.warn("UYARI: Production release signing (android/key.properties veya KEYSTORE_* env) yapilandirilmamis; gecici debug imzasi kullaniliyor.")
                signingConfig = signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// Flutter CLI'ın "flutter build apk" dediğinde flavor APK'larını default konumda
// (build/app/outputs/flutter-apk/) bulabilmesi için otomatik senkronizasyon kuralı:
tasks.register("copyFlavoredApks") {
    doLast {
        val buildOutputDir = layout.buildDirectory.get().asFile
        val apkOutputDir = File(buildOutputDir, "outputs/apk")
        val flutterApkDir = File(buildOutputDir, "outputs/flutter-apk")
        if (apkOutputDir.exists()) {
            if (!flutterApkDir.exists()) flutterApkDir.mkdirs()
            apkOutputDir.walkTopDown().filter { it.isFile && it.extension == "apk" }.forEach { apkFile ->
                val destFile = File(flutterApkDir, apkFile.name)
                apkFile.copyTo(destFile, overwrite = true)
                // Ayrıca genel app-release.apk veya app-debug.apk olarak da bir kopya bırak
                if (apkFile.name.contains("prod-release") || apkFile.name.contains("dev-release")) {
                    apkFile.copyTo(File(flutterApkDir, "app-release.apk"), overwrite = true)
                }
                if (apkFile.name.contains("dev-debug") || apkFile.name.contains("prod-debug")) {
                    apkFile.copyTo(File(flutterApkDir, "app-debug.apk"), overwrite = true)
                }
            }
        }
    }
}

tasks.whenTaskAdded {
    if (name.startsWith("assemble")) {
        finalizedBy("copyFlavoredApks")
    }
}

