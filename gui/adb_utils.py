#!/usr/bin/env python3
"""
adb_utils.py: Helper module for Android Debug Bridge (ADB) actions and target resolution.
Used by xconnect-app and CLI tools.
"""

import sys
import os
import time
import subprocess
import logging

_adb_cache = {}

def get_adb_target(device_key, device_address=None):
    """
    Detect active ADB target string (e.g. '192.168.1.110:37145', '192.168.1.110:5555', or USB serial) for device.
    Caches result for 10 seconds per device_key.
    """
    now = time.time()
    cached = _adb_cache.get(device_key)
    if cached and (now - cached.get("time", 0)) < 10:
        return cached.get("target")

    ip = None
    if device_address:
        ip = device_address.split(":")[0] if ":" in device_address else device_address
    elif isinstance(device_key, str) and ("." in device_key or ":" in device_key):
        # device_key itself is an IP or IP:port
        clean_key = device_key.split("/")[-1]
        ip = clean_key.split(":")[0] if ":" in clean_key else clean_key

    try:
        # 1. Check currently connected ADB devices (matches IP on any port or USB serial)
        result = subprocess.run(["adb", "devices"], capture_output=True, text=True, timeout=2)
        if result.returncode == 0:
            lines = [l.strip().split() for l in result.stdout.splitlines() if len(l.strip().split()) >= 2 and l.strip().split()[1] == "device"]
            if ip:
                for parts in lines:
                    serial = parts[0]
                    if ip in serial:
                        _adb_cache[device_key] = {"target": serial, "time": now}
                        return serial

        # 2. If IP is known, attempt mdns/zeroconf discovery for dynamic wireless ADB ports
        if ip:
            mdns_res = subprocess.run(["adb", "mdns", "services"], capture_output=True, text=True, timeout=2)
            if mdns_res.returncode == 0:
                for line in mdns_res.stdout.splitlines():
                    if ip in line:
                        for token in line.strip().split():
                            if ip in token and ":" in token:
                                target_candidate = token
                                conn_res = subprocess.run(["adb", "connect", target_candidate], capture_output=True, text=True, timeout=2)
                                if conn_res.returncode == 0:
                                    _adb_cache[device_key] = {"target": target_candidate, "time": now}
                                    return target_candidate

        # 3. Fallback: if only a single ADB device is connected on system, use it dynamically
        if result.returncode == 0:
            devices = [l.strip().split()[0] for l in result.stdout.splitlines() if len(l.strip().split()) >= 2 and l.strip().split()[1] == "device"]
            if len(devices) == 1:
                _adb_cache[device_key] = {"target": devices[0], "time": now}
                return devices[0]
    except Exception as e:
        logging.debug(f"get_adb_target exception: {e}")

    _adb_cache[device_key] = {"target": None, "time": now}
    return None


def is_adb_available(device_key, device_address=None):
    """Check if ADB is available for the given device."""
    return get_adb_target(device_key, device_address) is not None


def adb_lock_device(target):
    """Lock phone via ADB keyevent KEYCODE_POWER (26). Returns (success, message)."""
    if not target:
        return False, "ADB target not specified"
    try:
        res = subprocess.run(["adb", "-s", target, "shell", "input", "keyevent", "26"], capture_output=True, text=True, timeout=5)
        if res.returncode == 0:
            return True, "Phone locked (ADB)"
        return False, f"Lock failed: {res.stderr.strip()}"
    except Exception as e:
        return False, f"Lock failed: {e}"


def adb_mirror_screen(target):
    """Launch scrcpy screen mirroring for target. Returns (success, message)."""
    if not target:
        return False, "ADB target not specified"
    try:
        import shutil
        if not shutil.which("scrcpy"):
            return False, "scrcpy not installed"
        subprocess.Popen(["scrcpy", "-s", target])
        return True, "Screen mirror session launched"
    except Exception as e:
        return False, f"Mirror error: {e}"


def adb_install_apk(target, apk_path, timeout=120):
    """Install an APK file onto target via ADB. Returns (success, message)."""
    if not target:
        return False, "ADB target not specified"
    if not os.path.isfile(apk_path):
        return False, f"File not found: {apk_path}"
    if not apk_path.lower().endswith(".apk"):
        return False, f"File is not an .apk: {apk_path}"

    try:
        res = subprocess.run(
            ["adb", "-s", target, "install", "-r", apk_path],
            capture_output=True,
            text=True,
            timeout=timeout
        )
        if res.returncode == 0 and "Success" in res.stdout:
            return True, f"Successfully installed {os.path.basename(apk_path)}"
        err_msg = res.stdout.strip() or res.stderr.strip() or "Installation failed"
        short_err = err_msg.splitlines()[-1] if err_msg else "Failed"
        return False, f"APK Install: {short_err}"
    except subprocess.TimeoutExpired:
        return False, "APK Install timed out"
    except Exception as e:
        return False, f"APK Install failed: {e}"


def adb_answer_call(target):
    """Answer phone call via ADB keyevent 5. Returns (success, message)."""
    if not target:
        return False, "ADB target not specified"
    try:
        res = subprocess.run(["adb", "-s", target, "shell", "input", "keyevent", "5"], capture_output=True, text=True, timeout=3)
        if res.returncode == 0:
            return True, "Call answered (ADB)"
        return False, f"Answer failed: {res.stderr.strip()}"
    except Exception as e:
        return False, f"Answer failed: {e}"


def adb_reject_call(target):
    """Reject phone call via ADB keyevent 6. Returns (success, message)."""
    if not target:
        return False, "ADB target not specified"
    try:
        res = subprocess.run(["adb", "-s", target, "shell", "input", "keyevent", "6"], capture_output=True, text=True, timeout=3)
        if res.returncode == 0:
            return True, "Call rejected (ADB)"
        return False, f"Reject failed: {res.stderr.strip()}"
    except Exception as e:
        return False, f"Reject failed: {e}"


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 adb_utils.py <command> [args...]")
        print("Commands: target <key_or_ip>, lock <target>, mirror <target>, install <target> <apk>, answer <target>, reject <target>")
        sys.exit(1)

    cmd = sys.argv[1]
    args = sys.argv[2:]

    if cmd == "target" and args:
        target = get_adb_target(args[0])
        print(f"ADB target for {args[0]}: {target}")
    elif cmd == "lock" and args:
        ok, msg = adb_lock_device(args[0])
        print(msg)
    elif cmd == "mirror" and args:
        ok, msg = adb_mirror_screen(args[0])
        print(msg)
    elif cmd == "install" and len(args) >= 2:
        ok, msg = adb_install_apk(args[0], args[1])
        print(msg)
    elif cmd == "answer" and args:
        ok, msg = adb_answer_call(args[0])
        print(msg)
    elif cmd == "reject" and args:
        ok, msg = adb_reject_call(args[0])
        print(msg)
    else:
        print(f"Unknown or incomplete command: {cmd}")
