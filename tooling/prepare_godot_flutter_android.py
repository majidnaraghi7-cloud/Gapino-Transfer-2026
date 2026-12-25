#!/usr/bin/env python3
"""Prepare a FlutterFragmentActivity host with an in-process GodotFragment."""
from pathlib import Path
import re
import shutil
import sys


def fail(stage: str, message: str) -> None:
    print(f"[GAPINO][ANDROID-PREP][{stage}] ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)

root = Path.cwd()
aar = root / "gapino-godot-proof.aar"
if not aar.is_file() or aar.stat().st_size < 10000:
    fail("AAR_INPUT", "Expected exported Godot AAR at workspace root; export step may have failed.")

app = root / "android/app"
libs = app / "libs"
libs.mkdir(parents=True, exist_ok=True)
shutil.copy2(aar, libs / "gapino-godot-proof.aar")

gradle_kts = app / "build.gradle.kts"
gradle_groovy = app / "build.gradle"
gradle = gradle_kts if gradle_kts.exists() else gradle_groovy
if not gradle.exists():
    fail("GRADLE_DISCOVERY", "Flutter Android app Gradle file not found.")
s = gradle.read_text()

if gradle.suffix == ".kts":
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion",
               "minSdk = maxOf(flutter.minSdkVersion, 24)", s)
    if "ignoreAssetsPattern" not in s:
        if "android {" not in s:
            fail("GRADLE_ANDROID_BLOCK", "Could not locate android block in the app Gradle file.")
        s = s.replace("android {", """android {
    androidResources {
        ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }""", 1)
    deps = [
        'implementation("org.godotengine:godot:4.8.0.stable")',
        'implementation("androidx.core:core-splashscreen:1.2.0")',
        'implementation("androidx.fragment:fragment:1.9.1")',
        'implementation(files("libs/gapino-godot-proof.aar"))',
    ]
    if "org.godotengine:godot:4.8.0.stable" not in s:
        dep = "\n".join("    " + item for item in deps)
        s, count = re.subn(r"dependencies\s*\{",
                           lambda m: m.group(0) + "\n" + dep, s, count=1)
        if count != 1:
            # New Flutter Kotlin DSL templates may omit a dependencies block.
            # A top-level block is valid and keeps the generated host reproducible.
            s += "\n\ndependencies {\n" + dep + "\n}\n"
else:
    s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", s)
    if "ignoreAssetsPattern" not in s:
        s = s.replace("android {", """android {
    aaptOptions {
        ignoreAssetsPattern "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
    }""", 1)
    deps = [
        'implementation "org.godotengine:godot:4.8.0.stable"',
        'implementation "androidx.core:core-splashscreen:1.2.0"',
        'implementation "androidx.fragment:fragment:1.9.1"',
        'implementation files("libs/gapino-godot-proof.aar")',
    ]
    if "org.godotengine:godot:4.8.0.stable" not in s:
        dep = "\n".join("    " + item for item in deps)
        s, count = re.subn(r"dependencies\s*\{",
                           lambda m: m.group(0) + "\n" + dep, s, count=1)
        if count != 1:
            # Older Groovy templates may also omit the block.
            s += "\n\ndependencies {\n" + dep + "\n}\n"
gradle.write_text(s)

matches = list((app / "src/main/kotlin").rglob("MainActivity.kt"))
if len(matches) != 1:
    fail("ACTIVITY_DISCOVERY", f"Expected one generated MainActivity.kt, found {len(matches)}.")
activity = matches[0]
source = activity.read_text()
source = re.sub(r"import io\.flutter\.embedding\.android\.FlutterActivity",
                "import io.flutter.embedding.android.FlutterFragmentActivity", source)
source, class_count = re.subn(
    r"(?m)^\s*class MainActivity\s*:\s*(?:FlutterActivity|FlutterFragmentActivity)\s*\(\s*\)\s*(?:,\s*GodotHost)?\s*\{?\s*$",
    "class MainActivity : FlutterFragmentActivity(), GodotHost {",
    source,
    count=1,
)
if class_count != 1:
    fail("ACTIVITY_DECLARATION", "Could not normalize generated MainActivity declaration.")


required_imports = [
    "import org.godotengine.godot.Godot",
    "import org.godotengine.godot.GodotFragment",
    "import org.godotengine.godot.GodotHost",
    "import org.godotengine.godot.plugin.GodotPlugin",
    "import org.godotengine.godot.plugin.UsedByGodot",
    "import io.flutter.plugin.common.MethodChannel",
    "import org.json.JSONObject",
]
for item in required_imports:
    if item not in source:
        source = source.replace(
            "import io.flutter.embedding.android.FlutterFragmentActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity\n" + item, 1)

if "gapino/godot" not in source:
    body = """
    private var godotFragment: GodotFragment? = null
    private var homeGodotFragment: GodotFragment? = null
    private var gapinoPlugin: GapinoHostPlugin? = null
    private var gapinoChannel: MethodChannel? = null
    private var pendingLaunchConfig: String? = null
    private var gameResultDelivered: Boolean = false

    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gapino/godot")
        gapinoChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "launchGame" -> {
                    val gameCode = call.argument<String>("gameCode") ?: ""
                    val stage = call.argument<Int>("stage") ?: 0
                    val ownerId = call.argument<String>("ownerId") ?: "guest"
                    val launchId = call.argument<String>("launchId") ?: ""
                    if (gameCode !in setOf("speed_race", "mystery_case") ||
                        stage !in 1..4 || launchId.isBlank()) {
                        result.error("INVALID_GAME_LAUNCH", "Invalid game, stage, or launch ID.", null)
                    } else {
                        try {
                            if (supportFragmentManager.findFragmentByTag("gapino_godot_game") != null) {
                                supportFragmentManager.popBackStackImmediate()
                            }
                            supportFragmentManager.findFragmentByTag("gapino_godot_game")?.let {
                                supportFragmentManager.beginTransaction().remove(it).commitNow()
                            }
                            pendingLaunchConfig = JSONObject()
                                .put("gameCode", gameCode)
                                .put("stage", stage)
                                .put("ownerId", ownerId)
                                .put("launchId", launchId)
                                .toString()
                            gameResultDelivered = false
                            gapinoPlugin = null
                            val fragment = GodotFragment()
                            godotFragment = fragment
                            supportFragmentManager.beginTransaction()
                                .setReorderingAllowed(true)
                                .add(android.R.id.content, fragment, "gapino_godot_game")
                                .addToBackStack("gapino_godot_game")
                                .commit()
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("GODOT_FRAGMENT_FAILED", error.message, null)
                        }
                    }
                }
                "closeGame" -> {
                    if (supportFragmentManager.backStackEntryCount > 0) {
                        supportFragmentManager.popBackStackImmediate()
                    }
                    resetGapinoGame()
                    result.success(true)
                }
                "showHome" -> {
                    ensureHomeSurface()
                    supportFragmentManager.findFragmentByTag("gapino_godot_home")?.let {
                        supportFragmentManager.beginTransaction().show(it).commit()
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // Attach the persistent Godot app surface after the host view is ready.
        window.decorView.post { ensureHomeSurface() }
    }

    private fun ensureHomeSurface() {
        if (homeGodotFragment != null && homeGodotFragment?.isAdded == true) return
        val restored = supportFragmentManager.findFragmentByTag("gapino_godot_home") as? GodotFragment
        if (restored != null) {
            homeGodotFragment = restored
            if (godotFragment == null) godotFragment = restored
            pendingLaunchConfig = "{}"
            return
        }
        pendingLaunchConfig = "{}"
        val fragment = GodotFragment()
        homeGodotFragment = fragment
        godotFragment = fragment
        supportFragmentManager.beginTransaction()
            .setReorderingAllowed(true)
            .add(android.R.id.content, fragment, "gapino_godot_home")
            .commit()
    }

    private fun resetGapinoGame() {
        godotFragment = homeGodotFragment
        gapinoPlugin = null
        pendingLaunchConfig = "{}"
        gameResultDelivered = false
    }

    override fun onBackPressed() {
        val activeGame = supportFragmentManager.findFragmentByTag("gapino_godot_game")
        if (activeGame != null) {
            gapinoChannel?.invokeMethod("gameExited", null)
            if (supportFragmentManager.backStackEntryCount > 0) {
                supportFragmentManager.popBackStack()
            }
            resetGapinoGame()
        } else {
            super.onBackPressed()
        }
    }

    override fun getActivity() = this

    override fun getGodot() = godotFragment?.godot

    override fun getHostPlugins(godot: Godot): Set<GodotPlugin> {
        if (gapinoPlugin == null) {
            val launchConfig = pendingLaunchConfig ?: "{}"
            gapinoPlugin = GapinoHostPlugin(
                godot,
                launchConfig,
                { payload ->
                    runOnUiThread {
                        try {
                            val expected = JSONObject(pendingLaunchConfig ?: "{}")
                            val actual = JSONObject(payload)
                            val valid = expected.optString("launchId") == actual.optString("launchId") &&
                                expected.optString("gameCode") == actual.optString("gameCode") &&
                                expected.optInt("stage") == actual.optInt("stage")
                            if (valid && !gameResultDelivered) {
                                gameResultDelivered = true
                                gapinoChannel?.invokeMethod("gameResult", payload)
                            }
                        } catch (error: Exception) {
                            gapinoChannel?.invokeMethod("gameBridgeError", error.message)
                        }
                    }
                },
                {
                    runOnUiThread {
                        gapinoChannel?.invokeMethod("gameExited", null)
                    }
                },
                { message ->
                    runOnUiThread {
                        gapinoChannel?.invokeMethod("gameBridgeError", message)
                    }
                },
                { action ->
                    runOnUiThread {
                        val allowed = setOf("messages", "games", "gold", "profile", "revenue", "dashboard", "daily_challenge", "knowledge", "about")
                        if (action in allowed) {
                            supportFragmentManager.findFragmentByTag("gapino_godot_home")?.let {
                                supportFragmentManager.beginTransaction().hide(it).commit()
                            }
                            gapinoChannel?.invokeMethod("uiAction", action)
                        } else {
                            gapinoChannel?.invokeMethod("uiActionRejected", action)
                        }
                    }
                }
            )
        }
        return setOf(gapinoPlugin!!)
    }
"""
    class_plugin = """
class GapinoHostPlugin(
    godot: Godot,
    private val launchConfigJson: String,
    private val onResult: (String) -> Unit,
    private val onExit: () -> Unit,
    private val onError: (String) -> Unit,
    private val onUiAction: (String) -> Unit
) : GodotPlugin(godot) {
    override fun getPluginName() = "GapinoHostPlugin"

    @UsedByGodot
    fun getLaunchConfig(): String = launchConfigJson

    @UsedByGodot
    fun submitGameResult(resultJson: String) {
        onResult(resultJson)
    }

    @UsedByGodot
    fun exitGame() {
        onExit()
    }

    @UsedByGodot
    fun reportBridgeError(message: String) {
        onError(message)
    }

    @UsedByGodot
    fun dispatchUiAction(action: String) {
        val allowed = setOf("messages", "games", "gold", "profile", "revenue", "dashboard", "daily_challenge", "knowledge", "about")
        if (action in allowed) onUiAction(action) else onError("Rejected UI action: " + action)
    }

    @UsedByGodot
    fun submitScore(score: Int) {
        try {
            val payload = JSONObject(launchConfigJson)
                .put("score", score.coerceAtLeast(0))
                .put("status", "completed")
                .put("durationSeconds", 0)
            onResult(payload.toString())
        } catch (_: Exception) {
            onError("Legacy score callback could not create a result payload.")
        }
    }
}
"""
    if source.rstrip().endswith("{"):
        source = source.rstrip() + "\n" + body + "\n}\n" + class_plugin
    else:
        close = source.rfind("}")
        if close < 0:
            fail("ACTIVITY_STRUCTURE", "MainActivity class closing brace not found.")
        source = source[:close] + body + source[close:] + "\n" + class_plugin
activity.write_text(source)

manifest = app / "src/main/AndroidManifest.xml"
if not manifest.is_file():
    fail("MANIFEST_DISCOVERY", "Generated AndroidManifest.xml not found.")
manifest_text = manifest.read_text()
config_match = re.search(r'android:configChanges="([^"]*)"', manifest_text)
if not config_match:
    fail("MANIFEST_CONFIG", "Could not locate MainActivity android:configChanges.")
config_values = config_match.group(1).split("|")
for required in ("orientation", "screenSize", "smallestScreenSize", "density", "keyboard", "keyboardHidden", "navigation", "screenLayout", "uiMode", "locale", "layoutDirection"):
    if required not in config_values:
        config_values.append(required)
manifest_text = manifest_text[:config_match.start(1)] + "|".join(config_values) + manifest_text[config_match.end(1):]
if 'android:screenOrientation=' not in manifest_text:
    manifest_text = manifest_text.replace('android:exported="true"', 'android:screenOrientation="fullUser" android:exported="true"', 1)
manifest.write_text(manifest_text)

print(f"Patched {gradle.relative_to(root)}, {activity.relative_to(root)}, and {manifest.relative_to(root)}")
print("Godot launches as a GodotFragment in the FlutterFragmentActivity host; no GodotApp Activity launch is used.")
