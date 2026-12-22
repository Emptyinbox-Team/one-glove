import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

// Both files are gitignored; a missing file just means empty values.
fun props(name: String) = Properties().apply {
    val f = rootProject.file(name)
    if (f.exists()) f.inputStream().use { load(it) }
}
val secrets = props("secrets.properties")
val keystore = props("keystore.properties")
fun secret(key: String): String = secrets.getProperty(key, "").trim()

android {
    namespace = "app.oneglove.android"
    compileSdk = 36

    defaultConfig {
        applicationId = "app.oneglove.android"
        minSdk = 26
        targetSdk = 36
        versionCode = 2
        versionName = "1.0.1"   // matches iOS 1.0.1: library import fix, delete my post, instant report, location on demand
        for (k in listOf("SUPABASE_URL", "SUPABASE_ANON_KEY", "MAPS_API_KEY", "GOOGLE_WEB_CLIENT_ID")) {
            buildConfigField("String", k, "\"${secret(k)}\"")
        }
        manifestPlaceholders["MAPS_API_KEY"] = secret("MAPS_API_KEY")
    }

    signingConfigs {
        if (keystore.containsKey("storeFile")) create("release") {
            storeFile = rootProject.file(keystore.getProperty("storeFile"))
            storePassword = keystore.getProperty("storePassword")
            keyAlias = keystore.getProperty("keyAlias")
            keyPassword = keystore.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            ndk { debugSymbolLevel = "SYMBOL_TABLE" }   // native crash symbols for Play
            // No keystore.properties on this machine = debug-signed, so the final-shape build can still go on a phone.
            // Google Play refuses debug-signed uploads, so it can't ship by mistake.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }
    buildFeatures { compose = true; buildConfig = true }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.12.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    implementation("io.coil-kt:coil-compose:2.7.0")   // remote photos

    // Supabase (3.2.6 is the release built with Kotlin 2.2.21) + its Ktor engine
    implementation(platform("io.github.jan-tennert.supabase:bom:3.2.6"))
    implementation("io.github.jan-tennert.supabase:postgrest-kt")
    implementation("io.github.jan-tennert.supabase:storage-kt")
    implementation("io.github.jan-tennert.supabase:auth-kt")
    implementation("io.ktor:ktor-client-okhttp:3.3.1")

    implementation("com.google.maps.android:maps-compose:6.12.2")
    implementation("com.google.android.gms:play-services-location:21.3.0")

    // Google sign-in for claiming (only used when GOOGLE_WEB_CLIENT_ID is set)
    implementation("androidx.credentials:credentials:1.5.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.5.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")

    testImplementation("junit:junit:4.13.2")
}
