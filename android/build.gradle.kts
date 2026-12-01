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

// Some third-party plugins (e.g. file_picker) still compile against an older
// Android API than their dependencies require (flutter_plugin_android_lifecycle
// needs 36+). Raise their compileSdk to 36 instead of disabling AGP checks.
// This must be registered BEFORE evaluationDependsOn below so the callback runs
// before each module's Android DSL is finalized.
subprojects {
    afterEvaluate {
        val androidExt = extensions.findByName("android") ?: return@afterEvaluate
        androidExt.withGroovyBuilder {
            val current = (getProperty("compileSdk") as? Int) ?: 0
            if (current in 1..35) {
                setProperty("compileSdk", 36)
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}