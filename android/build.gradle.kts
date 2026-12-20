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
            if (project.name == "pay_android") {
                android?.compileOptions {
                    sourceCompatibility = JavaVersion.VERSION_11
                    targetCompatibility = JavaVersion.VERSION_11
                }
            }
        }
    }
    if (name == "pay_android") {
        tasks.configureEach {
            if (this::class.java.name.contains("KotlinCompile")) {
                try {
                    val compilerOptions = this::class.java.getMethod("getCompilerOptions").invoke(this)
                    val jvmTargetProp = compilerOptions::class.java.getMethod("getJvmTarget").invoke(compilerOptions)
                    val jvmTargetCls = compilerOptions::class.java.classLoader.loadClass("org.jetbrains.kotlin.gradle.dsl.JvmTarget")
                    val jvm11 = jvmTargetCls.getField("JVM_11").get(null)
                    jvmTargetProp::class.java.getMethod("set", Any::class.java).invoke(jvmTargetProp, jvm11)
                } catch (_: Throwable) {
                    // Fallback ignored if task does not expose Kotlin compilerOptions
                }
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
