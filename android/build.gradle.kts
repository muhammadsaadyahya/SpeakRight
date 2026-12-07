allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// flutter_pcm_sound (plays the server voice; 3.3.3 is its newest version) still compiles
// against Android API 33, but AGP 9 requires 34+ because of its androidx dependencies.
// Raise ONLY its compile API: what it is built against, not how it behaves at runtime.
// Must be registered before evaluationDependsOn below evaluates the plugin projects.
subprojects {
    if (name == "flutter_pcm_sound") {
        afterEvaluate {
            extensions.configure<com.android.build.gradle.LibraryExtension> { compileSdk = 36 }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
