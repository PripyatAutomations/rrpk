#!/usr/bin/env python3
"""Hermetic first-run rrpk setup integration tests (no network or sudo)."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

FETCH = r"""#!/usr/bin/env bash
set -euo pipefail
. packaging/build-config.sh
rrpk_config_load
echo "fetch invoked" >> "$RRPK_SETUP_TEST_LOG"
for module in $(rrpk_config_modules; rrpk_config_optional_modules); do
    mkdir -p "src/$module/.git" "src/$module/debian"
    cat >"src/$module/debian/control" <<EOF
Source: $module
Maintainer: Test <test@example.invalid>
Build-Depends: debhelper-compat (= 13), build-essential, libfake-dev
EOF
done
"""
APT = r"""#!/usr/bin/env bash
case " $* " in
  *" --simulate "*) printf 'Inst libfake-dev (1.0 test [amd64])\n' ;;
  *) echo 'Unexpected real package installation in menu setup test' >&2; exit 98 ;;
esac
"""
SUDO = r"""#!/usr/bin/env bash
printf 'sudo invoked: %s\n' "$*" >> "$RRPK_SETUP_TEST_LOG"
exit 0
"""


def run(root, env, stage, answer):
    return subprocess.run(
        ["bash", "packaging/menuconfig-setup.sh", stage], cwd=root,
        env=env, input=answer, capture_output=True, text=True, timeout=15,
    )


def make_workspace(root):
    (root / "packaging").mkdir()
    (root / "scripts").mkdir()
    (root / "bin").mkdir()
    (root / "src").mkdir()
    for file in (".modules", ".package-scope.sh", "toolkit"):
        shutil.copy2(ROOT / file, root / file)
    for file in ("build-config.sh", "menuconfig-setup.sh", "install-deps-deb.sh",
                 "report.sh", "manager.sh"):
        shutil.copy2(ROOT / "packaging" / file, root / "packaging" / file)
    shutil.copy2(ROOT / "scripts" / "install-deps.sh", root / "scripts" / "install-deps.sh")
    (root / "scripts" / "fetch-all.sh").write_text(FETCH)
    (root / "bin" / "apt-get").write_text(APT)
    (root / "bin" / "sudo").write_text(SUDO)
    for file in (root / "scripts" / "fetch-all.sh", root / "bin" / "apt-get",
                 root / "bin" / "sudo"):
        file.chmod(0o755)
    cfg = root / ".rrpk-build.conf"
    cfg.write_text(
        "RRPK_CFG_SERVER=0\n"
        "RRPK_CFG_CLIENT=1\n"
        "RRPK_CFG_BRIDGE=0\n"
        "RRPK_CFG_MODEMS=0\n"
        "RRPK_CFG_MODEMS_GPL3=0\n"
        "RRPK_CFG_CALLSIGN=0\n"
        "RRPK_CFG_PULSE=0\n"
        "RRPK_CFG_ALSA=0\n"
        "RRPK_CFG_FWDSP=1\n"
    )
    return cfg


def main():
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        cfg = make_workspace(root)
        log = root / "interactions.log"
        env = dict(
            os.environ,
            PATH=f"{root / 'bin'}:{os.environ['PATH']}",
            RRPK_PACKAGE_FAMILY="deb",
            RRPK_SETUP_TEST_LOG=str(log),
        )

        declined = run(root, env, "--before", "n\n")
        assert declined.returncode == 0, declined.stderr
        assert "Fetching skipped" in declined.stderr
        assert not (root / "src" / "rustyrig-client").exists()
        assert not log.exists()

        fetched = run(root, env, "--before", "\n")  # Enter accepts safe missing-only fetch
        assert fetched.returncode == 0, fetched.stderr
        assert (root / "src" / "rustyrig-client" / ".git").is_dir()
        assert log.read_text().count("fetch invoked") == 1

        again = run(root, env, "--before", "")
        assert again.returncode == 0
        assert log.read_text().count("fetch invoked") == 1

        denied = run(root, env, "--after", "n\n")
        assert denied.returncode == 0, (denied.stdout, denied.stderr)
        assert "libfake-dev" in denied.stdout
        assert "Install build dependencies now" in denied.stderr
        assert "sudo ./toolkit install-deps" in denied.stdout
        assert "No packages installed" in denied.stdout
        assert "sudo invoked" not in log.read_text()

        accepted = run(root, env, "--after", "y\n")
        assert accepted.returncode == 0, (accepted.stdout, accepted.stderr)
        assert "sudo invoked" in log.read_text()
        assert "Build dependencies installed." in accepted.stdout

        # Newly enabled add-ons are fetched after, not only before, menuconfig.
        cfg.write_text(cfg.read_text() + "RRPK_CFG_BRIDGE=1\n")
        reselected = run(root, env, "--after", "y\nn\n")
        assert reselected.returncode == 0, (reselected.stdout, reselected.stderr)
        assert (root / "src" / "rustyrig-rrbridge" / ".git").is_dir()
        assert log.read_text().count("fetch invoked") == 2

        # v2.0 planning choice is saved, but refuses dependency work.
        cfg.write_text(cfg.read_text() + "RRPK_CFG_FWDSP=0\n")
        prior = log.read_text()
        postponed = run(root, env, "--after", "")
        assert postponed.returncode == 0, postponed.stderr
        assert "v2.0 planning" in postponed.stdout
        assert log.read_text() == prior

    print("PASS: guided fetch, missing SDK list, sudo refusal/consent and v2.0 planning")


if __name__ == "__main__":
    main()
