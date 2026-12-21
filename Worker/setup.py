# SPDX-License-Identifier: Apache-2.0
"""Build the local model runtime without modifying the user's Python environment."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
CACHE = HERE.parent / ".build" / "typebye-cache"
ASSETS = json.loads((HERE / "assets.json").read_text())


def digest(path):
    check = hashlib.sha256()
    with path.open("rb") as infile:
        for chunk in iter(lambda: infile.read(1024 * 1024), b""):
            check.update(chunk)
    return check.hexdigest()


def safe_child(root, relative):
    result = (root / relative).resolve()
    if root.resolve() not in result.parents:
        raise ValueError("Unexpected path in asset")
    return result


def asset(name):
    meta = ASSETS[name]
    dest = safe_child(CACHE, name)
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and digest(dest) == meta["sha256"]:
        return dest
    print("Downloading", name, flush=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as temp:
        part = Path(temp) / "download"
        subprocess.run([
            "/usr/bin/curl", "-q", "--fail", "--location", "--show-error",
            "--progress-bar" if name.endswith(".safetensors") else "--silent",
            "--proto", "=https", "--proto-redir", "=https", "--retry", "3",
            "--connect-timeout", "30", "--speed-limit", "1024", "--speed-time", "120",
            "--output", str(part), meta["url"]
        ], check=True)
        if digest(part) != meta["sha256"]:
            raise ValueError("SHA-256 mismatch for " + name)
        part.replace(dest)
    return dest


def copy_to(src, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as f:
        shutil.copyfileobj(src, f)


def unpack_python(path, out):
    with tarfile.open(path, "r:gz") as tar:
        for m in tar:
            if not m.isfile() or not m.name.startswith("python/"):
                continue
            rel = m.name[len("python/"):]
            if rel == "bin/python3.12":
                dst = safe_child(out, rel)
                copy_to(tar.extractfile(m), dst)
                dst.chmod(0o755)
            elif rel.startswith("lib/python3.12/"):
                if {"__pycache__", "test", "tests", "site-packages", "ensurepip", "idlelib", "tkinter"}.intersection(Path(rel).parts):
                    continue
                copy_to(tar.extractfile(m), safe_child(out, rel))
            elif rel.startswith("licenses/"):
                copy_to(tar.extractfile(m), safe_child(out, rel))


def unpack_wheel(path, out):
    # The pinned macOS wheels contain runtime files directly at the root.
    with zipfile.ZipFile(path) as wheel:
        for entry in wheel.infolist():
            name = entry.filename
            if entry.is_dir() or "tests" in Path(name).parts or ".data/scripts/" in name:
                continue
            with wheel.open(entry) as content:
                copy_to(content, safe_child(out / "packages", name))


def main(out):
    print("Preparing Qwen3-ASR and speaker models. First build downloads about 2 GB.", flush=True)
    out.mkdir(parents=True, exist_ok=False)
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        files = dict(zip(ASSETS, pool.map(asset, ASSETS)))
    unpack_python(files["python.tar.gz"], out)
    for name, path in files.items():
        if name.endswith(".whl"):
            unpack_wheel(path, out)
        elif name.startswith("model/"):
            dest = safe_child(out, name)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, dest)
    with tarfile.open(files["segments.tar.bz2"], "r:bz2") as tar:
        for name in ("model.onnx", "LICENSE"):
            member = tar.getmember("sherpa-onnx-pyannote-segmentation-3-0/" + name)
            if not member.isfile():
                raise ValueError(name)
            copy_to(tar.extractfile(member), out / "diarization" / name)
    shutil.copyfile(files["embedding.onnx"], out / "diarization" / "embedding.onnx")
    check = ("import sys; sys.path.insert(0,sys.argv[1]); "
             "from mlx_qwen3_asr import Session; import numpy, sherpa_onnx")
    subprocess.run([str(out / "bin/python3.12"), "-I", "-B", "-S", "-c", check,
                    str(out / "packages")], check=True)
    print("Verified local runtime.")


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
