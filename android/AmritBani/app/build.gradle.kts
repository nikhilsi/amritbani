import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

val keystorePropertiesFile = rootProject.file("keystore.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) keystoreProperties.load(keystorePropertiesFile.inputStream())

android {
    namespace = "com.omspark.amritbani"
    // Compose 1.13 needs 37.1 or later to compile against. The target stays 37.
    compileSdk {
        version = release(37) {
            minorApiLevel = 2
        }
    }

    defaultConfig {
        applicationId = "com.omspark.amritbani"
        manifestPlaceholders["appLabel"] = "AmritBani"
        minSdk = 26
        targetSdk = 37
        versionCode = 1
        versionName = "1.1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    // Signing exists only when keystore.properties does.
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
            manifestPlaceholders["appLabel"] = "AmritBani (test)"
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else null
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    // Phones only: the 32-bit PC library would add megabytes for nobody. x86_64 stays for Chromebooks.
    defaultConfig { ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64") } }

    // The app switches languages itself, so every phone gets all three.
    bundle { language { enableSplit = false } }

    // The search files are read in place from the APK (docs/android-spec.md 3.4).
    androidResources { noCompress += "bin" }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    testOptions {
        unitTests.all { it.maxHeapSize = "2g" }
        // Android's log does nothing in them, instead of failing.
        unitTests.isReturnDefaultValues = true
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

// The Gurbani data and the texts, from the repo's data/app and the iPhone's String Catalog (docs/android-spec.md 3).
val repo = rootProject.layout.projectDirectory.dir("../..")
val appData = tasks.register<AppDataTask>("appData") { source.set(repo.dir("data/app")) }
val appStrings = tasks.register<StringsTask>("appStrings") {
    catalog.set(repo.file("ios/AmritBani/AmritBani/Localizable.xcstrings"))
    androidOnly.set(rootProject.layout.projectDirectory.file("strings-android.json"))
}

androidComponents {
    onVariants { variant ->
        variant.sources.assets?.addGeneratedSourceDirectory(appData, AppDataTask::output)
        variant.sources.assets?.addGeneratedSourceDirectory(appStrings, StringsTask::output)
    }
}

// The unit tests read the same built data and texts the app does.
tasks.withType<Test>().configureEach {
    dependsOn(appData, appStrings)
    systemProperty("appData", appData.get().output.get().asFile.resolve("Data").path)
    systemProperty("appStrings", appStrings.get().output.get().asFile.resolve("Strings").path)
    systemProperty("repo", repo.asFile.canonicalPath)
}

dependencies {
    implementation(libs.androidx.core)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.material3)
    implementation(libs.androidx.material.icons.extended)
    implementation(libs.androidx.navigation.compose)
    implementation(libs.androidx.media3.exoplayer)
    implementation(libs.androidx.media3.session)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.litert)

    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.compose.ui.test.junit4.accessibility)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(libs.androidx.test.ext.junit)
    androidTestImplementation(libs.androidx.test.uiautomator)
    debugImplementation(libs.androidx.compose.ui.test.manifest)

    testImplementation(libs.junit)
}
