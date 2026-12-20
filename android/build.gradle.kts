gradle.beforeProject {
    if (name == "speech_to_text") {
        val buildGradleFile = file("build.gradle")
        if (buildGradleFile.exists()) {
            var content = buildGradleFile.readText()
            if (content.contains("jcenter()")) {
                content = content.replace("jcenter()", "mavenCentral()")
                buildGradleFile.writeText(content)
                logger.lifecycle("Patched speech_to_text build.gradle to remove jcenter()")
            }
        }
    }
}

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

subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            val android = project.extensions.findByName("android") as? com.android.build.gradle.BaseExtension
            android?.compileSdkVersion(36)
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
