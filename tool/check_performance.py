"""Run Folio's deterministic rendering checks with the project's Flutter SDK."""
import json
import platform
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname


PROJECT = Path(__file__).resolve().parents[1]


def run(*command):
    result = subprocess.run(command, cwd=PROJECT, timeout=90,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    lines = result.stdout.decode("utf-8", errors="replace").splitlines()
    if result.returncode or not command[0].name.startswith("dartaotruntime"):
        for line in lines:
            if not line.startswith("+file:"):
                print(line)
    if result.returncode:
        raise SystemExit(f"{command[0].name} failed ({result.returncode})")
    return lines


def main():
    # The host links lib/ and assets/ from this checkout. Prefer its config
    # over stale local overrides when invoked inside the host.
    for base in (PROJECT.parent, PROJECT):
        config = base / ".dart_tool/package_config.json"
        if not config.exists():
            continue
        packages = json.loads(config.read_text(encoding="utf-8"))["packages"]
        roots = {pkg["name"]: urljoin(config.as_uri(), pkg["rootUri"])
                 for pkg in packages}
        if "search_home" not in roots or "flutter" not in roots:
            continue
        app = Path(url2pathname(urlsplit(roots["search_home"]).path))
        if (app / "lib").resolve() == (PROJECT / "lib").resolve():
            break
    else:
        raise SystemExit("Run tools/prepare_theme.py and flutter pub get in the host first.")

    flutter = Path(url2pathname(urlsplit(roots["flutter"]).path))
    cache = flutter.parents[1] / "bin/cache"
    engine = cache / "artifacts/engine"
    os_name = {"win32": "windows", "linux": "linux", "darwin": "darwin"}[sys.platform]
    arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "x64"
    tools = engine / f"{os_name}-{arch}"
    ext = ".exe" if sys.platform == "win32" else ""
    dart = cache / "dart-sdk/bin"
    tester = tools / f"flutter_tester{ext}"
    frontend = tools / "frontend_server_aot.dart.snapshot"
    if not tester.exists() or not frontend.exists():
        raise SystemExit(f"Missing Flutter test tools in {tools}. Run flutter precache.")

    print("Checking wallpaper readiness", flush=True)
    run(dart / f"dart{ext}", f"--packages={config}", "test/wallpaper_readiness_test.dart")
    with TemporaryDirectory(prefix="folio-check-") as temp:
        for name in ("paper_effects", "gpu_art", "river_focus", "return_home", "panel_motion"):
            print(f"Checking {name}", flush=True)
            output = Path(temp) / f"{name}.dill"
            run(dart / f"dartaotruntime{ext}", frontend,
                f"--sdk-root={engine / 'common/flutter_patched_sdk'}/",
                "--target=flutter", f"--packages={config}",
                f"--output-dill={output}", f"test/{name}_test.dart")
            # Use this checkout's files directly, even before an APK rebuild.
            # A quiet frame while loading an asset must not end the test.
            lines = run(tester, "--disable-vm-service", "--run-forever",
                        f"--flutter-assets-dir={PROJECT}", output)
            if not any(line.endswith("checks passed") for line in lines):
                raise SystemExit(f"{name} exited before completing its checks")
    print("Folio checks passed. Measure frame pacing on a device separately.")


if __name__ == "__main__":
    main()
