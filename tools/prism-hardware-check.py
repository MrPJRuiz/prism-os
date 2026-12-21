#!/usr/bin/env python3
"""Read-only Prism OS gaming and Windows Mode checks. Run as the desktop user."""
import ctypes as c
import json
import os
import platform
import subprocess
from pathlib import Path


def vulkan():
    # The first five uint32 fields and the device name are the stable prefix
    # of VkPhysicalDeviceProperties. Reserve space for the rest of the struct.
    u, ptr = c.c_uint32, c.c_void_p

    class CreateInfo(c.Structure):
        _fields_ = [("sType", u), ("next", ptr), ("flags", u), ("app", ptr),
                    ("layerCount", u), ("layers", ptr), ("extensionCount", u),
                    ("extensions", ptr)]

    vk = c.CDLL("libvulkan.so.1")
    instance = ptr()
    rc = vk.vkCreateInstance(c.byref(CreateInfo(sType=1)), None, c.byref(instance))
    if rc:
        raise RuntimeError(f"vkCreateInstance returned {rc}")
    try:
        count = u()
        enum = vk.vkEnumeratePhysicalDevices
        rc = enum(instance, c.byref(count), None)
        if rc or not count.value:
            raise RuntimeError(f"no Vulkan devices (result {rc})")
        devices = (ptr * count.value)()
        rc = enum(instance, c.byref(count), devices)
        if rc:
            raise RuntimeError(f"vkEnumeratePhysicalDevices returned {rc}")
        for handle in devices[:count.value]:
            props = (c.c_uint64 * 512)()
            vk.vkGetPhysicalDeviceProperties.restype = None
            vk.vkGetPhysicalDeviceProperties(ptr(handle), c.byref(props))
            data = bytes(props)
            kind = int.from_bytes(data[16:20], "little")
            label = {1: "integrated", 2: "discrete", 3: "virtual", 4: "software"}
            name = data[20:276].split(b"\0")[0].decode(errors="replace")
            print("Vulkan", label.get(kind, "other"), name)
    finally:
        vk.vkDestroyInstance.restype = None
        vk.vkDestroyInstance(instance, None)


def main():
    print("Prism OS hardware check  |  Kernel", platform.release())
    print("Session", os.getenv("XDG_SESSION_TYPE", "unknown"))
    for gpu in sorted(Path("/sys/class/drm").glob("card[0-9]*")):
        if not gpu.name[4:].isdigit():
            continue
        driver = gpu / "device/driver"
        print(gpu.name, "kernel driver", driver.resolve().name if driver.exists() else "unknown")
    try:
        vulkan()
    except (OSError, RuntimeError, AttributeError) as exc:
        print("Vulkan check unavailable", exc)
    try:
        output = subprocess.check_output(["/usr/libexec/prismos/anticheat-check"],
                                         timeout=30, text=True)
        info = json.loads(output)
        for key in ("secure_boot", "tpm", "iommu", "lockdown", "startup", "service", "ptrace"):
            print(key.ljust(16), info.get(key, "unknown"))
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print("Anti-cheat check unavailable", exc)
    print("KVM user access", os.access("/dev/kvm", os.R_OK | os.W_OK))
    flag = Path("/etc/prismos/32bit")
    print("32-bit setting", flag.read_text().strip() if os.access(flag, os.R_OK) else "unknown")
    print("Test actual games and Windows Mode separately.")


if __name__ == "__main__":
    main()
