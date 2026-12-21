#!/usr/bin/env python3
"""Fetches the official LunarG Vulkan SDK libraries, headers and runtime files for one platform.

Usage: fetch-vulkan-sdk.py mac|linux <sdk-version>
       fetch-vulkan-sdk.py windows <sdk-version> <loader-version>

Downloads the SDK named in LunarG's files.json, checks its SHA-256 against that index, and extracts the parts that hold
libraries, headers, the loader, the layers and their manifests into a per-version cache directory, whose path it prints:
  mac:     <cache>/macOS/lib, <cache>/macOS/include, <cache>/macOS/share   (universal libraries)
  linux:   <cache>/x86_64/lib (with lib/VulkanLoader/lib, the loader), <cache>/x86_64/include,
           <cache>/x86_64/share/vulkan/explicit_layer.d                     (x86_64 libraries, libstdc++)
  windows: <cache>/Lib, <cache>/Include, <cache>/Bin (layers),
           <cache>/Runtime (the loader, from LunarG's "Runtime zip" of <loader-version>, the version of the
           Vulkan-Loader pin: LunarG publishes that zip only for SDKs in which the loader changed)
                                                                           (x64 release libraries, DLL C runtime)
Installers are never run. Used by Scripts/package-sdk.sh; the mac and windows installers need the py7zr package,
installed into a private virtual environment when missing. Transient network errors are retried a few times.
"""

import hashlib
import http.client
import io
import json
import os
import struct
import tarfile
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import venv
import zipfile

INDEX_URL = "https://vulkan.lunarg.com/sdk/files.json"
DOWNLOAD_URL = "https://sdk.lunarg.com/sdk/download/{version}/{platform}/{file_name}"
PAYLOAD_MARKERS = {"mac": ("macOS/lib/", "macOS/include/", "macOS/share/"), "windows": ("Lib/", "Include/", "Bin/"), "linux": ()}
LINUX_PARTS = ("x86_64/lib/", "x86_64/include/", "x86_64/share/vulkan/explicit_layer.d/")
# The Windows SDK installer has no loader DLL; LunarG ships it in this zip (x64/vulkan-1.dll and its .pdb).
WINDOWS_RUNTIME_PART = "x64/"
# Marks a complete cache directory; a new name makes caches of an earlier layout be extracted again.
COMPLETE_MARKER = ".complete-runtime"
SEVEN_ZIP_SIGNATURE = b"7z\xbc\xaf\x27\x1c"
# LunarG's servers refuse Python's default urllib client (HTTP 403).
HEADERS = {"User-Agent": "fireblade-build/1.0"}


ATTEMPTS = 4


def retrying(action):
    """Runs action() and returns its result, trying again with a growing pause after a transient network error.

    Transient: no connection, a timeout, a connection cut mid-transfer, HTTP 429 or 5xx. Anything else (404, ...) fails
    at once."""
    for attempt in range(1, ATTEMPTS + 1):
        try:
            return action()
        except (urllib.error.HTTPError, urllib.error.URLError, OSError, http.client.HTTPException) as error:
            transient = error.code == 429 or error.code >= 500 if isinstance(error, urllib.error.HTTPError) else True
            if not transient or attempt == ATTEMPTS:
                raise
            print(f"{error}; retrying ({attempt}/{ATTEMPTS - 1})", file=sys.stderr)
            time.sleep(2 ** attempt)


def open_url(url):
    """Opens url with a timeout; no retry of its own, callers wrap the whole network operation in retrying()."""
    return urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS), timeout=60)


def ensure_py7zr(cache_root):
    """Re-runs this script in a private virtual environment with py7zr when the current Python lacks it.

    The environment lives in the temp folder, whose cleanup may delete some of its files: one that cannot import py7zr
    is built again. The check imports the names the script uses, since `import py7zr` alone also succeeds on a py7zr
    folder left without its sources (an empty namespace package)."""
    try:
        from py7zr import Bad7zFile, SevenZipFile  # noqa: F401
        return
    except ImportError:
        pass
    if os.environ.get("FRB_VULKAN_SDK_VENV"):
        sys.exit("py7zr is missing even in the private virtual environment")
    env_dir = os.path.join(cache_root, "venv")
    python = os.path.join(env_dir, "Scripts" if os.name == "nt" else "bin", "python.exe" if os.name == "nt" else "python3")
    check = [python, "-I", "-c", "from py7zr import Bad7zFile, SevenZipFile"]
    if not os.path.exists(python) or subprocess.call(check, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) != 0:
        venv.create(env_dir, with_pip=True, clear=True)
        subprocess.check_call([python, "-m", "pip", "install", "--quiet", "--retries", "5", "py7zr"])
    env = dict(os.environ, FRB_VULKAN_SDK_VENV="1")
    sys.exit(subprocess.call([python, "-I", os.path.abspath(__file__)] + sys.argv[1:], env=env))


def index_file(platform, version, name):
    """The file name and SHA-256 of one entry of LunarG's index ("SDK", or "Runtime zip" on Windows)."""
    def read_index():
        with open_url(INDEX_URL) as response:
            return json.load(response)

    index = retrying(read_index)
    try:
        files = index[platform][version]["files"]
    except KeyError:
        sys.exit(f"LunarG has no {platform} SDK {version}")
    for entry in files:
        if entry["name"] == name:
            return entry["file_name"], entry["sha"]
    sys.exit(f"LunarG lists no {name} file for {platform} {version}")


def download(platform, version, name, cache_root):
    """Downloads one index entry into the cache unless a copy with the right SHA-256 is there; returns its path."""
    file_name, expected_sha = index_file(platform, version, name)
    path = os.path.join(cache_root, file_name)
    if not os.path.exists(path) or hashlib.sha256(open(path, "rb").read()).hexdigest() != expected_sha:
        print(f"Downloading {file_name}", file=sys.stderr)
        url = DOWNLOAD_URL.format(version=version, platform=platform, file_name=file_name)

        def copy():  # opens the file anew, so a retry after a cut connection restarts the download cleanly
            with open_url(url) as response, open(path, "wb") as handle:
                while chunk := response.read(1 << 20):
                    handle.write(chunk)

        retrying(copy)
    actual_sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
    if actual_sha != expected_sha:
        sys.exit(f"{file_name}: SHA-256 {actual_sha} does not match LunarG's {expected_sha}")
    return path


def extract_windows_runtime(path, target):
    """Extracts the x64 loader files of LunarG's runtime zip (<name>/x64/...) into target/Runtime."""
    runtime = os.path.join(target, "Runtime")
    os.makedirs(runtime, exist_ok=True)
    with zipfile.ZipFile(path) as archive:
        names = [n for n in archive.namelist() if n.split("/", 1)[-1].startswith(WINDOWS_RUNTIME_PART) and not n.endswith("/")]
        if not any(n.endswith("/vulkan-1.dll") for n in names):
            sys.exit(f"No x64 vulkan-1.dll in {path}")
        for name in names:
            with archive.open(name) as source, open(os.path.join(runtime, os.path.basename(name)), "wb") as destination:
                destination.write(source.read())


def installer_bytes(platform, path):
    if platform == "windows":
        with open(path, "rb") as handle:
            return handle.read()
    with zipfile.ZipFile(path) as archive:
        name = next(n for n in archive.namelist() if n.endswith("Contents/Resources/installer.dat"))
        return archive.read(name)


def payloads(data):
    """Yields every complete 7z archive embedded in the installer (Qt Installer Framework payloads)."""
    position = 0
    while True:
        position = data.find(SEVEN_ZIP_SIGNATURE, position)
        if position < 0:
            return
        next_header_offset, next_header_size = struct.unpack_from("<QQ", data, position + 12)
        total = 32 + next_header_offset + next_header_size
        if 32 < total <= len(data) - position:
            yield data[position:position + total]
        position += len(SEVEN_ZIP_SIGNATURE)


def extract_linux(path, version, target):
    """Extracts the library and header folders of the Linux tarball (<version>/x86_64/...) into target/x86_64."""
    prefix = f"{version}/"
    with tarfile.open(path, "r:xz") as archive:
        members = []
        for member in archive.getmembers():
            name = member.name[len(prefix):] if member.name.startswith(prefix) else ""
            if name.startswith(LINUX_PARTS) and (member.isfile() or member.isdir() or member.issym()):
                member.name = name
                members.append(member)
        if not members:
            sys.exit(f"No library or header folder found in {path}")
        archive.extractall(path=target, members=members, filter="data")


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in PAYLOAD_MARKERS or len(sys.argv) != (4 if sys.argv[1] == "windows" else 3):
        sys.exit(__doc__)
    platform, version = sys.argv[1], sys.argv[2]
    loader_version = sys.argv[3] if platform == "windows" else version
    cache_root = os.path.join(tempfile.gettempdir(), "fireblade-vulkan-sdk")
    target = os.path.join(cache_root, f"{platform}-{version}-{loader_version}")
    if os.path.exists(os.path.join(target, COMPLETE_MARKER)):
        print(target)
        return
    os.makedirs(cache_root, exist_ok=True)
    if platform != "linux":
        ensure_py7zr(cache_root)

    installer = download(platform, version, "SDK", cache_root)

    if platform == "linux":
        extract_linux(installer, version, target)
        open(os.path.join(target, COMPLETE_MARKER), "w").close()
        print(target)
        return

    import py7zr
    extracted = 0
    for payload in payloads(installer_bytes(platform, installer)):
        try:
            with py7zr.SevenZipFile(io.BytesIO(payload)) as archive:
                if any(name.startswith(PAYLOAD_MARKERS[platform]) for name in archive.getnames()):
                    archive.reset()
                    archive.extractall(path=target)
                    extracted += 1
        except py7zr.Bad7zFile:
            continue
    if extracted == 0:
        sys.exit(f"No library or header payload found in {installer}")
    if platform == "windows":
        extract_windows_runtime(download(platform, loader_version, "Runtime zip", cache_root), target)
    open(os.path.join(target, COMPLETE_MARKER), "w").close()
    print(target)


if __name__ == "__main__":
    main()
