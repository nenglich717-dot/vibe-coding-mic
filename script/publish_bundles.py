"""Install the three signed bundles on the same macOS volume as one build."""

import ctypes
import fcntl
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys


def require_owned_bundle(path, identifier, executable):
    if path.is_symlink() or not path.is_dir():
        raise ValueError(f"目标位置已有其他文件，已保留：{path}")
    try:
        with (path / "Contents/Info.plist").open("rb") as stream:
            info = plistlib.load(stream)
    except (OSError, plistlib.InvalidFileException, ValueError) as error:
        raise ValueError(f"无法识别现有应用，已保留：{path}") from error
    if (info.get("CFBundleIdentifier"), info.get("CFBundleExecutable")) != (identifier, executable):
        raise ValueError(f"目标位置已有其他应用，已保留：{path}")
    subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(path)], check=True)


def move_exclusive(source, destination):
    # RENAME_EXCL fails atomically if the destination name already exists.
    if renamex_np(os.fsencode(source), os.fsencode(destination), 0x4) != 0:
        errno = ctypes.get_errno()
        raise OSError(errno, os.strerror(errno), str(destination))


def publish(root, stage):
    receiver_id = "org.vibecodingmic.receiver"
    targets = [
        (root / "成品/手机输入到 Mac.app", receiver_id, "RemoteDoubaoInput"),
        (root / "启动接收器.app", receiver_id + ".Start", "ReceiverLauncher"),
        (root / "关闭接收器.app", receiver_id + ".Stop", "ReceiverLauncher"),
    ]
    existing = set()
    for path, identifier, executable in targets:
        if os.path.lexists(path):
            require_owned_bundle(path, identifier, executable)
            binary = path / "Contents/MacOS" / executable
            pattern = re.escape(str(binary)) + "([[:space:]].*)?"
            result = subprocess.run(["/usr/bin/pgrep", "-fxq", pattern])
            if result.returncode == 0:
                raise ValueError(f"请先退出正在运行的「{path.stem}」，再重新构建。")
            if result.returncode != 1:
                raise ValueError(f"无法检查「{path.stem}」是否已退出。")
            existing.add(path)

    backups = []
    installed = []
    marker = stage / "keep-backups"
    marker.touch()
    try:
        for path, identifier, executable in targets:
            if path in existing:
                backup = stage / ("previous-" + path.name)
                move_exclusive(path, backup)
                backups.append((path, backup))
                require_owned_bundle(backup, identifier, executable)
            move_exclusive(stage / path.name, path)
            installed.append(path)
    except BaseException:
        # Preserve the stage if an outside change prevents safe rollback.
        for path in reversed(installed):
            move_exclusive(path, stage / path.name)
        for path, backup in reversed(backups):
            move_exclusive(backup, path)
        marker.unlink()
        raise
    marker.unlink()


if __name__ == "__main__":
    renamex_np = ctypes.CDLL(None, use_errno=True).renamex_np
    renamex_np.argtypes = (ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint)
    renamex_np.restype = ctypes.c_int
    try:
        root, stage = map(Path, sys.argv[1:])
        with open(__file__, "rb") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            publish(root, stage)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
