#!/usr/bin/env python3
"""Export only DuskKeep VFX Lab. No device deployment or editor setting changes."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys

LAB = Path(__file__).resolve().parents[1]
GODOT = Path(os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")).resolve()
SDK = Path(os.environ.get("VFX_SDK", LAB.parent / "work/m4/android/sdk")).resolve()
TOOLS = SDK / "build-tools" / os.environ.get("VFX_BUILD_TOOLS", "36.1.0")
TEMPLATES = Path(os.environ.get("VFX_TEMPLATES", LAB.parent /
    "work/godothome/Library/Application Support/Godot/export_templates/4.8.stable")).resolve()
PACKAGE = "org.duskkeep.vfxlab.preview"
PRESET = "VFX Lab Android arm64"
APK = LAB / "build/VFX-Lab-arm64-debug.apk"


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def run(*argv, cwd=None, godot=False):
    proc = subprocess.run(argv, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, errors="replace", timeout=180)
    if proc.returncode or (godot and "ERROR:" in proc.stdout):
        for line in proc.stdout.splitlines():
            if "ERROR:" in line:
                print(line, file=sys.stderr)
        raise RuntimeError(f"{argv[0]} failed ({proc.returncode})\n{proc.stdout[-1800:]}")
    if godot:
        for line in proc.stdout.splitlines():
            if "WARNING:" in line:
                print(line, file=sys.stderr)
    return proc.stdout


def stage_files(root, project, java):
    original = (LAB / "project.godot").read_text()
    require('run/main_scene="res://scenes/VFXPreview.tscn"' in original and
            'ManekiVfx="*res://addons/maneki_vfx/maneki_vfx.gd"' in original, "Expected lab project")
    project.mkdir()
    for source in ("scripts", "scenes", "shaders", "assets", "addons", "vfx"):
        folder = LAB / source
        require(not folder.is_symlink() and not any(p.is_symlink() for p in folder.rglob("*")),
                f"Remove links from {source} before packaging")
        shutil.copytree(folder, project / source, ignore=shutil.ignore_patterns(".DS_Store"))
    options = (LAB / "export_presets.cfg").read_text()
    (project / "export_presets.cfg").write_text(
        options + '\nlauncher_icons/adaptive_monochrome_432x432="res://mono_icon.png"\n')
    # The icon and generated notices exist only in this temporary copy.
    (project / "project.godot").write_text(original.replace(
        "[application]", '[application]\nconfig/icon="res://lab_icon.png"', 1))
    home = root / "home"
    data = home / "Library/Application Support/Godot"
    (data / "export_templates").mkdir(parents=True)
    (data / "export_templates/4.8.stable").symlink_to(TEMPLATES, target_is_directory=True)
    (root / "tmp").mkdir()
    os.environ.update(HOME=str(home), CFFIXED_USER_HOME=str(home), TMPDIR=str(root / "tmp") + "/",
                      ANDROID_HOME=str(SDK), ANDROID_SDK_ROOT=str(SDK), JAVA_HOME=str(java),
                      ANDROID_SDK_HOME=str(home), ANDROID_USER_HOME=str(home / ".android"),
                      XDG_CONFIG_HOME=str(home / ".config"), XDG_CACHE_HOME=str(home / ".cache"),
                      XDG_DATA_HOME=str(home / ".local/share"), VFX_STAGING=str(project))
    store = root / "lab-debug.keystore"
    run(java / "bin/keytool", "-genkeypair", "-alias", "androiddebugkey", "-keystore", store,
        "-storepass", "android", "-keypass", "android", "-dname", "CN=VFX Lab Local Debug,O=Android,C=US",
        "-keyalg", "RSA", "-keysize", "2048", "-validity", "365", "-noprompt")
    (data / "editor_settings-4.8.tres").write_text(f'''[gd_resource type="EditorSettings" format=3]
[resource]
interface/editor/localization/editor_language = "en"
export/android/android_sdk_path = {json.dumps(str(SDK))}
export/android/java_sdk_path = {json.dumps(str(java))}
export/android/debug_keystore = {json.dumps(str(store))}
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
export/android/shutdown_adb_on_exit = false
''')
    bootstrap = root / "bootstrap"
    bootstrap.mkdir()
    (bootstrap / "project.godot").write_text("config_version=5\n")
    (project / "assets/licenses").mkdir(exist_ok=True)
    run(GODOT, "--headless", "--path", bootstrap, "--script", LAB / "tools/android_assets.gd",
        "--quit-after", "10", godot=True)
    return store


def verify_assets(root, project, signed):
    # Compare every JSON file byte-for-byte, then load the actual exported assets
    # on the host. This catches missing FileAccess inputs and broken import remaps.
    archive = root / "assets.zip"
    specs = list(project.glob("vfx/*.vfx.json"))
    catalog = list(project.glob("addons/maneki_vfx/catalog/*.json"))
    styles = list(project.glob("addons/maneki_vfx/styles/*.json"))
    notices = list(project.glob("assets/**/*.txt")) + [project / "addons/maneki_vfx/LICENSE"]
    require(len(specs) >= 48 and len(catalog) >= 2 and len(styles) >= 12 and len(notices) >= 7,
            "Incomplete lab snapshot")
    with ZipFile(signed) as apk, ZipFile(archive, "w") as pack:
        names = set(apk.namelist())
        require("assets/project.binary" in names, "Missing project")
        require({p.split("/")[1] for p in names if p.startswith("lib/")} == {"arm64-v8a"}, "ABI mismatch")
        for native in sorted(p for p in names if p.endswith(".so")):
            with apk.open(native) as stream:
                header = stream.read(16384)
            require(header[:6] == b"\x7fELF\x02\x01" and struct.unpack_from("<H", header, 18)[0] == 183, native)
            table = struct.unpack_from("<Q", header, 32)[0]
            size, count = struct.unpack_from("<HH", header, 54)
            segments = [struct.unpack_from("<IIQQQQQQ", header, table + i*size) for i in range(count)]
            loads = [s for s in segments if s[0] == 1]
            require(loads and all(s[-1] >= 16384 and (s[2]-s[3]) % 16384 == 0 for s in loads),
                    f"16 KiB ELF alignment failed: {native}")
            print(native, len(loads), "PT_LOAD segments, minimum alignment", min(s[-1] for s in loads))
        for source in specs + catalog + styles + notices:
            path = "assets/" + source.relative_to(project).as_posix()
            require(apk.read(path) == source.read_bytes(), f"Asset mismatch: {path}")
            if source.suffix == ".json":
                json.loads(source.read_text())
        for entry in apk.namelist():
            if not entry.startswith("assets/"):
                continue
            path = entry[len("assets/"):]
            require(not path.startswith(("tools/", "build/", "previews/", "docs/",
                    "addons/maneki_vfx/examples/", "addons/maneki_vfx/tools/", "addons/maneki_vfx/plugin."))
                    and not path.endswith((".bak", ".keystore", ".mp4", ".gd", ".apk")), f"Unexpected {path}")
            pack.writestr(path, apk.read(entry))
    print(f"APK data verified: {len(specs)} effects, {len(catalog)} catalog, {len(styles)} styles, "
          f"{len(notices)} licenses/notices")
    smoke = run(GODOT, "--headless", "--main-pack", archive, "--script",
                LAB / "tools/android_verify.gd", "--quit-after", "30", godot=True, cwd=root)
    require("APK_ASSET_SAMPLES 54" in smoke, smoke)
    print(smoke.strip())


def build(root):
    java = Path(os.environ.get("JAVA_HOME") or run("/usr/libexec/java_home").strip()).resolve()
    for item in [GODOT, TEMPLATES / "android_debug.apk", TEMPLATES / "android_release.apk",
                 java / "bin/keytool", TOOLS / "aapt", TOOLS / "zipalign", TOOLS / "apksigner"]:
        require(item.is_file(), f"Missing {item}")
    require((TEMPLATES / "version.txt").read_text().strip() == "4.8.stable", "Expected 4.8 stable templates")
    project = root / "lab"
    store = stage_files(root, project, java)
    version = run(GODOT, "--version").strip()
    require(version.startswith("4.8.stable."), f"Expected Godot 4.8 stable, got {version}")
    print("Isolated project", project, version, flush=True)
    run(GODOT, "--headless", "--path", project, "--import", godot=True)
    raw, aligned, signed = [root / (name + ".apk") for name in ("debug", "aligned", "signed")]
    run(GODOT, "--headless", "--path", project, "--export-debug", PRESET, raw, godot=True)
    run(TOOLS / "zipalign", "-P", "16", "4", raw, aligned)
    run(TOOLS / "apksigner", "sign", "--ks", store, "--ks-pass", "pass:android",
        "--ks-key-alias", "androiddebugkey", "--out", signed, aligned)
    run(TOOLS / "zipalign", "-c", "-P", "16", "4", signed)
    print(run(TOOLS / "apksigner", "verify", "--verbose", signed).strip())
    manifest = run(TOOLS / "aapt", "dump", "badging", signed)
    for line in manifest.splitlines():
        if line.startswith(("package:", "native-code:", "sdkVersion:", "targetSdkVersion:",
                            "application-debuggable", "application-label:", "uses-permission")):
            print(line)
    require(f"package: name='{PACKAGE}'" in manifest and "application-debuggable" in manifest
            and "native-code: 'arm64-v8a'" in manifest, "Unexpected APK identity")
    require("uses-permission" not in run(TOOLS / "aapt", "dump", "permissions", signed),
            "Unexpected Android permissions")
    tree = run(TOOLS / "aapt", "dump", "xmltree", signed, "AndroidManifest.xml")
    require("android.intent.category.LAUNCHER" in tree and "gl_compatibility" in tree,
            "Missing launcher or renderer")
    print("Verified launcher, gl_compatibility, no manifest permissions and zipalign -c -P 16 4")
    verify_assets(root, project, signed)
    # Keep the last successful build until the replacement has passed all checks.
    with TemporaryDirectory(prefix=".publish-", dir=APK.parent) as d:
        ready = Path(d) / APK.name
        shutil.copyfile(signed, ready)
        os.replace(ready, APK)
    print(f"{APK} ({APK.stat().st_size} bytes)\nSHA256 {hashlib.sha256(APK.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    require(sys.platform == "darwin" and not APK.parent.is_symlink(), "Expected macOS and a local lab build folder")
    APK.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(prefix="vfx-lab-export-") as d:
        build(Path(d))
