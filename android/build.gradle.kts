import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile


allprojects {
    repositories {
        google()
        mavenCentral()
    }
}


// ============================================================
// BUILD DIRECTORY
// ============================================================

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()

rootProject.layout.buildDirectory.value(
    newBuildDir
)


subprojects {

    val newSubprojectBuildDir: Directory =
        newBuildDir.dir(
            project.name
        )

    project.layout.buildDirectory.value(
        newSubprojectBuildDir
    )
}


subprojects {
    project.evaluationDependsOn(":app")
}


// ============================================================
// tflite_flutter
//
// Java target dependency = 1.8
// Jadi Kotlin dependency juga kita samakan ke 1.8.
//
// JANGAN ubah JavaCompile dengan --release.
// ============================================================


// ============================================================
// CLEAN
// ============================================================

tasks.register<Delete>("clean") {

    delete(
        rootProject.layout.buildDirectory
    )
}