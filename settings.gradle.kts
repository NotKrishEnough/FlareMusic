pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS); repositories { google(); mavenCentral(); maven(url = "https://jitpack.io") } }

// The CI/local setup creates this generated Flutter module with:
// flutter create --template module --org com.xin.flaremusic flutter_module
setBinding(new Binding(mapOf("gradle" to this)))
evaluate(File(settingsDir, "flutter_module/.android/include_flutter.groovy"))

rootProject.name = "FlareMusic"
include(":app")
