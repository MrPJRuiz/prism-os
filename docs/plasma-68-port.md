# Prism OS Wayland desktop port

The development profile targets Plasma and KWin 6.8.4, Qt 6.12.1 and Frameworks 6.33.0. The installed Debian 13 release path stays separate. Its existing ISO still contains Plasma 6.3.6. Never extract the SDK stage onto a Debian installation.

## Rebuild the port

From the checkout in WSL with Docker, run

```sh
docker build -t prism-68-sdk -f build/prism-next/Dockerfile build/prism-next
docker run --name prism-68-build -v "$PWD:/src:ro" prism-68-sdk
docker cp prism-68-build:/work/stage ./out/plasma-68-stage
```

The Dockerfile describes the rolling SDK used for development. Check the package versions against `out/plasma-68/sdk-packages.txt` before rebuilding. The rolling repositories change. Use a matching SDK snapshot if they have moved. The C++ plugins depend on the exact KWin release, including private device and window switcher headers. Only the pinned upstream source downloads have fixed hashes.

The build script accepts a fresh Linux directory. Set PREPARE_ONLY=1 for a source check, ARCHIVE_DIR to an absolute location containing the archives in `build/prism-next/sources.sha256`, and JOBS to limit compiler concurrency. Staging never upgrades the host. The profile patches a copy of the fork so a Debian stable build can keep its older KWin interfaces.

## What changed

- KWin plugins now use logical outputs, the new frame and input callbacks, device-space clips, EGL contexts and workspace power management. Gestures consume the new pointer event structures. Window drawing propagates the compositor's return value.
- The taskbar uses Plasma's new panel enums and clock. Two small QML modules compile the task and device backends from Plasma's applet sources. These replace private imports that disappeared. KWin provides window highlighting over D-Bus.
- Quick settings and Display read Night Light properties from KWin. The lock screen uses the compositor's virtual keyboard. Settings compares connected screen names and hardware identifiers during display rollback.
- The clipboard library exports symbols only from its producer. The UI library uses typed easing curves and defers row measurements. The screen saver page stays in the resource bundle and loads at runtime because qmlcachegen 6.12.1 crashed on that file.

## Validation and packaging boundary

The lab used QEMU/KVM with a Debian kernel, an isolated Arch userspace, KWin's virtual Wayland output and software rendering. It started the shell directly. It had no normal network, systemd login, real monitor, hardware acceleration or full power and storage services. The lock preview used the greeter's testing mode. Steam and 32-bit support and GameMode were initialized with Prism's existing image hook. No games or Steam client were installed for this test.

Fourteen native Prism components and the two QML backends built in the SDK. The six shell tests ran offscreen. All 18 KWin plugins passed dynamic symbol resolution. The SDK stage is a set of build outputs, not an installer or an update repository.

Seven source patches applied without fuzz to the pinned KIO, Plasma Workspace, Qt Base and Qt Declarative sources. The fractional scrolling patch now targets Qt Base. Plasma Integration already uses portalWindowIdentifier. The previous HTTP/2 stream implementation no longer exists. The VM used distribution Qt and KDE libraries, so the patched library builds and behavior still need separate tests.

To ship on Debian, package a coherent Qt/KF/Plasma dependency set including private headers and the new applet modules. Rebuild the remaining distribution integrations and all binary plugins against it. Verify the package solver preserves the shell and overlays, then regenerate the installer pool and live filesystem together. Test installation, upgrades, authentication, screen changes, Steam, controller access, VRR, HDR and GPU behavior on target hardware before release.
