#!/usr/bin/env python3
"""Patch the generated Flutter Android host for the Gapino Godot embedding proof."""
from pathlib import Path
import re
import shutil

root = Path.cwd()
aar = root / "gapino-godot-proof.aar"
if not aar.is_file() or aar.stat().st_size < 10000:
    raise SystemExit("Expected exported Godot AAR at workspace root")

app = root / "android/app"
libs = app / "libs"
libs.mkdir(parents=True, exist_ok=True)
shutil.copy2(aar, libs / "gapino-godot-proof.aar")

gradle_kts = app / "build.gradle.kts"
gradle_groovy = app / "build.gradle"
gradle = gradle_kts if gradle_kts.exists() else gradle_groovy
if not gradle.exists():
    raise SystemExit("Flutter Android app Gradle file not found")
s = gradle.read_text()

if gradle.suffix == ".kts":
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = maxOf(flutter.minSdkVersion, 24)", s)
    if "ignoreAssetsPattern" not in s:
        if "android {" not in s:
            raise SystemExit("Could not locate android block")
        s = s.replace("android {", """android {
    androidResources {
        ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }""", 1)
    dep = '    implementation("org.godotengine:godot:4.8.0.stable")\n    implementation("androidx.core:core-splashscreen:1.2.0")\n    implementation("androidx.fragment:fragment:1.9.1")\n    implementation(files("libs/gapino-godot-proof.aar"))'
    if "org.godotengine:godot:4.8.0.stable" not in s:
        s, count = re.subn(r"dependencies\s*\{", lambda m: m.group(0) + "\n" + dep, s, count=1)
        if count == 0:
            s += "\n\ndependencies {\n" + dep + "\n}\n"
else:
    s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", s)
    if "ignoreAssetsPattern" not in s:
        s = s.replace("android {", """android {
    aaptOptions {
        ignoreAssetsPattern "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }""", 1)
    dep = '    implementation "org.godotengine:godot:4.8.0.stable"\n    implementation "androidx.core:core-splashscreen:1.2.0"\n    implementation "androidx.fragment:fragment:1.9.1"\n    implementation files("libs/gapino-godot-proof.aar")'
    if "org.godotengine:godot:4.8.0.stable" not in s:
        s, count = re.subn(r"dependencies\s*\{", lambda m: m.group(0) + "\n" + dep, s, count=1)
        if count != 1:
            raise SystemExit("Could not locate app dependencies block")
gradle.write_text(s)

matches = list((app / "src/main/kotlin").rglob("MainActivity.kt"))
if len(matches) != 1:
    raise SystemExit(f"Expected one generated MainActivity.kt, found {len(matches)}")
activity = matches[0]
k = activity.read_text()
if "gapino/godot" not in k:
    imports = "import android.content.Intent\nimport io.flutter.plugin.common.MethodChannel\n"
    package_end = k.find("\n")
    k = k[:package_end + 1] + "\n" + imports + k[package_end + 1:]
    body = """
    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gapino/godot")
            .setMethodCallHandler { call, result ->
                if (call.method == "launchProof") {
                    try {
                        startActivity(Intent(this, com.godot.game.GodotApp::class.java))
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("GODOT_LAUNCH_FAILED", error.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
"""
    # Flutter's generated Kotlin template may use the concise
    # "class MainActivity : FlutterActivity()" form with no class braces.
    if re.search(r"class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*\{", k):
        close = k.rfind("}")
        if close < 0:
            raise SystemExit("MainActivity class closing brace not found")
        k = k[:close] + body + k[close:]
    else:
        concise = re.search(r"(?m)^(\s*class\s+MainActivity\s*:\s*FlutterActivity\s*\(\s*\)\s*)$", k)
        if not concise:
            raise SystemExit("Could not recognize generated MainActivity class declaration")
        k = k[:concise.start()] + concise.group(1) + " {\n" + body + "}\n" + k[concise.end():]
    activity.write_text(k)

print(f"Patched {gradle.relative_to(root)} and {activity.relative_to(root)}")
print("Installed local AAR and declared Godot 4.8.0.stable runtime dependency")
