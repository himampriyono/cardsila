import org.jetbrains.kotlin.gradle.dsl.JvmTarget


plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}


android {

    namespace = "com.example.sibi_assistance"

    compileSdk = flutter.compileSdkVersion

    ndkVersion = flutter.ndkVersion


    compileOptions {

        sourceCompatibility =
            JavaVersion.VERSION_17

        targetCompatibility =
            JavaVersion.VERSION_17
    }


    defaultConfig {

        applicationId =
            "com.example.sibi_assistance"

        minSdk =
            flutter.minSdkVersion

        targetSdk =
            flutter.targetSdkVersion

        versionCode =
            flutter.versionCode

        versionName =
            flutter.versionName
    }


    buildTypes {

        release {

            signingConfig =
                signingConfigs.getByName(
                    "debug"
                )
        }
    }

    androidResources {
        noCompress += "task"
    }

    dependencies {
        implementation("com.google.mediapipe:tasks-vision:0.10.29")
    }
}


kotlin {

    compilerOptions {

        jvmTarget.set(
            JvmTarget.JVM_17
        )
    }
}


flutter {
    source = "../.."
}