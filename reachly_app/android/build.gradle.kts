allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// 让各插件（尤其 vendored agora_rtc_engine 的 safeExtGet）与 app 用同一套
// SDK 版本编译。不设的话插件会按自己的默认值 compileSdk 31 编译，
// 与新 AndroidX 产物不兼容，构建期报「依赖要求 compileSdk 3x」。
extra["compileSdkVersion"] = 36
extra["minSdkVersion"] = 24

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
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
