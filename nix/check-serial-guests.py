"""Check real-input native serial runs without normalizing their output bytes."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(package, data, manifest):
    with tempfile.TemporaryDirectory() as directory:
        cwd = Path(directory)
        for name, source in manifest["input_data"].items():
            target = cwd / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(data / source, target)
        inputs = {name: digest(cwd / name) for name in manifest["input_files"]}
        process = subprocess.run(
            [str(package / manifest["binary"]), *manifest["args"]],
            cwd=cwd,
            env={"LC_ALL": "C", "LANG": "C", "TZ": "UTC", "HOME": "/nonexistent"},
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=120,
            check=True,
        )
        assert inputs == {name: digest(cwd / name) for name in inputs}
        outputs = {
            path.relative_to(cwd).as_posix(): digest(path)
            for path in cwd.rglob("*")
            if path.is_file() and path.relative_to(cwd).as_posix() not in inputs
        }
        assert sorted(outputs) == sorted(manifest["output_files"]), outputs
        return process.returncode, process.stdout, process.stderr, outputs


data = Path(sys.argv[1])
for argument in sys.argv[2:]:
    package = Path(argument)
    manifest = json.loads((package / "manifest.json").read_text())
    if "benchmarks" in manifest:
        assert len(manifest["benchmarks"]) == 1
        manifest = manifest["benchmarks"][0]
    assert manifest["target_triple"] in ("aarch64-linux-musl", "x86_64-linux-musl")
    assert manifest["static"] and manifest["non_pie"] and manifest["threading"] == "serial"
    first = run(package, data, manifest)
    second = run(package, data, manifest)
    assert first == second, manifest["benchmark"]
    print(json.dumps({
        "benchmark": manifest["benchmark"], "runs": 2,
        "exit_status": first[0], "stdout_bytes": len(first[1]),
        "stderr_bytes": len(first[2]), "outputs": first[3],
    }, sort_keys=True))
