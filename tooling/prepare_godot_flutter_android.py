#!/usr/bin/env python3
"""Patch the generated Flutter Android host for the Gapino Godot embedding proof."""
from pathlib import Path
import re
import shutil
import sys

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
    s = re.sub(r"minSdk\\s*=\\s*flutter\\.minSdkVersion", "minSdk = maxOf(flutter.minSdkVersion, 24)", s)
    if "ignoreAssetsPattern" not in s:
        marker = "android {"
        if marker not in s:
            raise SystemExit("Could not locate android block for Godot asset configuration")
        s = s.replace(marker, marker + '''
    androidResources {
        ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }
''', 1)
    dep = '    implementation("org.godotengine:godot:4.8.0.stable")\\n    implementation(files("libs/gapino-godot-proof.aar"))'
    if "org.godotengine:godot:4.8.0.stable" not in s:
        s = re.sub(r"dependencies\\s*\\{", lambda m: m.group(0) + "\\n" + dep, s, count=1)
else:
    s = re.sub(r"minSdkVersion\\s+flutter\\.minSdkVersion", "minSdkVersion 24", s)
    if "ignoreAssetsPattern" not in s:
        s = s.replace("android {", '''android {
    aaptOptions {
        ignoreAssetsPattern "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }''', 1)
    dep = '    implementation "org.godotengine:godot:4.8.0.stable"\\n    implementation files("libs/gapino-godot-proof.aar")'
    if "org.godotengine:godot:4.8.0.stable" not in s:
        s = re.sub(r"dependencies\\s*\\{", lambda m: m.group(0) + "\\n" + dep, s, count=1)
gradle.write_text(s)

# Locate the generated Kotlin MainActivity rather than assuming an application ID.
matches = list((app / "src/main/kotlin").rglob("MainActivity.kt"))
if len(matches) != 1:
    raise SystemExit(f"Expected one generated MainActivity.kt, found {len(matches)}")
activity = matches[0]
k = activity.read_text()
if "gapino/godot" not in k:
    imports = "import android.content.Intent\\nimport io.flutter.plugin.common.MethodChannel\\n"
    package_end = k.find("\\n")
    k = k[:package_end + 1] + "\\n" + imports + k[package_end + 1:]
    body = '''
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
'''
    close = k.rfind("}")
    if close < 0:
        raise SystemExit("MainActivity class closing brace not found")
    k = k[:close] + body + k[close:]
    activity.write_text(k)

print(f"Patched {gradle.relative_to(root)} and {activity.relative_to(root)}")
print("Installed local AAR and declared Godot 4.8.0.stable runtime dependency")
