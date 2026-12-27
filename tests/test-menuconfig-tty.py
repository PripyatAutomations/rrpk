#!/usr/bin/env python3
"""Exercise menuconfig on a real PTY without installing curses/whiptail.

The fake whiptail emulates fd 3 answer output and verifies terminal
drawing is NOT swallowed by command substitution. No APT or repo writes.
"""
import errno
import fcntl
import os
from pathlib import Path
import select
import signal
import struct
import subprocess
import tempfile
import termios
import time

ROOT = Path(__file__).resolve().parents[1]
MOCK = r"""#!/bin/sh
printf 'RRPK_SCREEN_DRAWN_ON_TTY\n'
if [ "${RRPK_MOCK_INTERRUPT:-0}" = 1 ]; then
    stty -echo < /dev/tty
    printf '\033[44m'
    exec sleep 40
fi
if [ "${RRPK_MOCK_CANCEL:-0}" = 1 ]; then
    exit 1
fi
case " $* " in
  *"1/5: What to build"*) printf 'SERVER\nCLIENT\n' >&3 ;;
  *"2/5: Shared / add-on modules"*)
    printf 'FWDSP\nPULSE\nALSA\n' >&3
    if [ "${RRPK_MOCK_MODEMS:-0}" = 1 ]; then
      printf 'MODEMS\nMODEMS_GPL3\n' >&3
    fi ;;
  *"5/5: Modem workers"*)
    case " $* " in
      *MODEM_SSTV*GPL3_DOMINO*GPLv3+*) ;;
      *) echo 'Expected SSTV and GPLv3 workers together, with license labels' >&2; exit 2 ;;
    esac
    printf 'MODEM_SSTV\nGPL3_DOMINO\n' >&3 ;;
  *"Modem transmit support"*) : ;;
  *"3/5: Server modules"*) printf 'SERVER_HAMLIB\n' >&3 ;;
  *"4/5: Client modules"*) printf 'CLIENT_GTK\n' >&3 ;;
  *) printf 'Unexpected whiptail invocation: %s\n' "$*" >&2; exit 2 ;;
esac
"""


def launch(env, *, interrupt=False, redirected=False, entrypoint=False):
    master, slave = os.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 26, 88, 0, 0))
    prior = termios.tcgetattr(slave)

    def child_session():
        os.setsid()
        fcntl.ioctl(0, termios.TIOCSCTTY, 0)

    command = ["bash", str(ROOT / ("toolkit.sh" if entrypoint else "packaging/menuconfig.sh"))]
    if entrypoint:
        command.append("menuconfig")
    if redirected:
        # The process keeps its controlling PTY, but none of its standard
        # streams are TTYs. Menu rendering must use /dev/tty directly.
        command = [
            "bash", "-c",
            'exec "$@" </dev/null >"$RRPK_MOCK_STDOUT_FILE" 2>"$RRPK_MOCK_STDERR_FILE"',
            "_", *command,
        ]
    proc = subprocess.Popen(
        command,
        cwd=ROOT, stdin=slave, stdout=slave, stderr=slave,
        env=env, preexec_fn=child_session,
    )
    data = bytearray()
    start = time.monotonic()
    sent = False
    try:
        while time.monotonic() - start < 12:
            if select.select([master], [], [], 0.1)[0]:
                try:
                    block = os.read(master, 8192)
                except OSError as exc:
                    if exc.errno != errno.EIO:
                        raise
                    break
                if not block:
                    break
                data.extend(block)
            if interrupt and not sent and b"RRPK_SCREEN_DRAWN_ON_TTY" in data:
                # Allow the mock to disable echo before delivering Ctrl+C.
                time.sleep(0.1)
                os.killpg(proc.pid, signal.SIGINT)
                sent = True
            if proc.poll() is not None and not select.select([master], [], [], 0)[0]:
                break
        if proc.poll() is None:
            os.killpg(proc.pid, signal.SIGKILL)
            raise AssertionError("menuconfig hung or left an attached child")
        status = proc.wait(timeout=3)
        echo_restored = bool(termios.tcgetattr(slave)[3] & termios.ECHO)
        assert echo_restored == bool(prior[3] & termios.ECHO), (
            "Ctrl+C did not restore the terminal ECHO flag"
        )
        return status, bytes(data)
    finally:
        if proc.poll() is None:
            os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()
        os.close(master)
        os.close(slave)


def main():
    with tempfile.TemporaryDirectory() as d:
        work = Path(d)
        mocked = work / "whiptail"
        mocked.write_text(MOCK)
        mocked.chmod(0o755)
        env = dict(os.environ, PATH=f"{work}:{os.environ['PATH']}",
                   RRPK_CONFIG_FILE=str(work / "test.conf"), TERM="xterm",
                   RRPK_MENUCONFIG_SKIP_SETUP="1")
        status, rendered = launch(env)
        assert status == 0, (status, rendered.decode(errors="replace"))
        assert rendered.count(b"RRPK_SCREEN_DRAWN_ON_TTY") == 4, rendered
        config = (work / "test.conf").read_text()
        assert "RRPK_CFG_SERVER=1\n" in config
        assert "RRPK_CFG_CLIENT=1\n" in config
        assert "RRPK_CFG_BRIDGE=0\n" in config
        assert "RRPK_CFG_FWDSP=1\n" in config

        # Both modem packages use one worker checklist, not separate
        # GPLv3 screen. Selections persist under their existing keys.
        env["RRPK_MOCK_MODEMS"] = "1"
        env["RRPK_CONFIG_FILE"] = str(work / "modems.conf")
        status, rendered = launch(env)
        assert status == 0, (status, rendered.decode(errors="replace"))
        assert rendered.count(b"RRPK_SCREEN_DRAWN_ON_TTY") == 6, rendered
        modem_config = (work / "modems.conf").read_text()
        assert "RRPK_CFG_MODEMS=1\n" in modem_config
        assert "RRPK_CFG_MODEMS_GPL3=1\n" in modem_config
        assert "RRPK_CFG_MODEM_SSTV=1\n" in modem_config
        assert "RRPK_CFG_GPL3_DOMINO=1\n" in modem_config
        assert "RRPK_CFG_GPL3_CONTESTIA=0\n" in modem_config
        env.pop("RRPK_MOCK_MODEMS")

        # A real /dev/tty should work even when stdin/stdout/stderr are
        # redirected, including through the backward-compatible toolkit.sh.
        env["RRPK_CONFIG_FILE"] = str(work / "redirected.conf")
        env["RRPK_MOCK_STDERR_FILE"] = str(work / "stderr.log")
        env["RRPK_MOCK_STDOUT_FILE"] = str(work / "stdout.log")
        status, rendered = launch(env, redirected=True, entrypoint=True)
        assert status == 0, (status, rendered.decode(errors="replace"))
        assert rendered.count(b"RRPK_SCREEN_DRAWN_ON_TTY") == 4, rendered
        assert "RRPK_CFG_SERVER=1\n" in (work / "redirected.conf").read_text()
        assert "Build configuration saved" in (work / "stdout.log").read_text()

        env["RRPK_CONFIG_FILE"] = str(work / "cancelled.conf")
        env["RRPK_MOCK_CANCEL"] = "1"
        status, rendered = launch(env)
        assert status != 0, (status, rendered)
        assert not (work / "cancelled.conf").exists()
        env.pop("RRPK_MOCK_CANCEL")

        env["RRPK_MOCK_INTERRUPT"] = "1"
        status, rendered = launch(env, interrupt=True)
        assert status != 0, (status, rendered)
        assert b"RRPK_SCREEN_DRAWN_ON_TTY" in rendered
        assert not (work / "cancelled.conf").exists()

        # A truly headless subprocess has no controlling terminal: fail
        # promptly with the intended actionable message.
        headless = subprocess.run(
            ["bash", str(ROOT / "packaging/menuconfig.sh")],
            cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            preexec_fn=os.setsid, check=False, timeout=5,
        )
        assert headless.returncode == 2, headless
        assert b"needs a controlling terminal" in headless.stderr, headless
    print("PASS: menuconfig controlling PTY, redirected stdio, cancellation and terminal restoration")


if __name__ == "__main__":
    main()
