#!/usr/bin/env python3
"""Check that rrpk's actual scheduler handlers stop, resume and terminate
the whole build worker process group, not just toolkit's foreground shell."""
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parent.parent
source = (ROOT / "packaging/build-debs.sh").read_text()
start = source.index("rrpk_scheduler_suspended=0\n")
stop = source.index("trap rrpk_scheduler_resume CONT\n", start) + len("trap rrpk_scheduler_resume CONT\n")
handlers = source[start:stop]

with tempfile.TemporaryDirectory(prefix="rrpk-signal-test-") as directory:
    tmp = Path(directory)
    pids, output = tmp / "pids", tmp / "output"
    harness = tmp / "worker.sh"
    harness.write_text(
        "#!/usr/bin/env bash\n"
        "set -euo pipefail\n"
        "rrpk_report_exit() { :; }\n"
        "wave_pids=()\n"
        + handlers
        + "set -m\n"
        + f"(while :; do printf . >> {str(output)!r}; sleep 0.04; done) &\n"
        + "wave_pids+=(\"$!\")\n"
        + "set +m\n"
        + f"printf '%s %s\\n' \"$BASHPID\" \"${{wave_pids[0]}}\" > {str(pids)!r}\n"
        + "while :; do sleep 0.1; done\n"
    )
    process = subprocess.Popen(["bash", str(harness)], start_new_session=True,
                               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)

    def await_condition(predicate, label, timeout=5):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if predicate():
                return
            if process.poll() is not None:
                raise AssertionError(f"{label}: scheduler exited {process.returncode}")
            time.sleep(0.03)
        raise AssertionError(f"Timed out: {label}")

    def state(pid):
        try:
            # /proc/$pid/stat has a parenthesized command with possible spaces.
            return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0]
        except FileNotFoundError:
            return None

    worker = None
    try:
        await_condition(pids.exists, "worker pid")
        parent, worker = map(int, pids.read_text().split())
        assert parent == process.pid
        assert os.getpgid(worker) == worker, "worker must own its process group"
        await_condition(lambda: output.exists() and output.stat().st_size >= 4, "worker output")
        os.kill(parent, signal.SIGTSTP)
        await_condition(lambda: state(parent) == "T" and state(worker) == "T",
                        "scheduler and child stopped")
        frozen = output.stat().st_size
        time.sleep(0.25)
        assert output.stat().st_size == frozen, "worker kept writing while suspended"
        os.kill(parent, signal.SIGCONT)
        await_condition(lambda: state(parent) != "T" and state(worker) != "T",
                        "scheduler and child resumed")
        await_condition(lambda: output.stat().st_size > frozen, "worker resumed writing")
        os.kill(parent, signal.SIGINT)
        assert process.wait(timeout=5) == 130, "Ctrl-C must exit with status 130"
        await_condition(lambda: state(worker) is None or state(worker) == "Z",
                        "worker terminated", timeout=2)
        print("PASS: suspend/resume/interrupt propagates to build process groups")
    finally:
        if worker is not None:
            try:
                os.killpg(worker, signal.SIGCONT)
                os.killpg(worker, signal.SIGTERM)
            except ProcessLookupError:
                pass
        if process.poll() is None:
            process.kill()
        process.communicate(timeout=5)
