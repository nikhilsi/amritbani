// The build's own tasks (AppData.kt). Task classes, not a Gradle plugin, so Gradle's own Kotlin and API are enough.
plugins {
    `embedded-kotlin`
}

repositories {
    mavenCentral()
}

dependencies {
    implementation(gradleApi())
    // Groovy's JSON reader and writer, which ship with Gradle.
    implementation(localGroovy())
}

// The app's own search keys, so the build prepares them with the same code the app reads a query with.
sourceSets.main {
    kotlin.srcDir("../app/src/main/java/com/omspark/amritbani/logic/shared")
}
