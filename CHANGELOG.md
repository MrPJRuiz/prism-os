# sysVoid OS changes

## 0.1 Beta 2 · Development preview · December 18, 2026

- Sign-in follows the desktop's five local time periods, including when the greeter stays open. The desktop can also use optional weather data.
- First boot and Settings share ten sysVoid account pictures. Existing personal pictures remain in place.
- A hooded mascot types at a laptop during startup, restart and shutdown. The sign-in transition uses the same animation.
- The sysVoid quick guide is available from Start. New desktop shortcuts respect removal.
- Settings uses signed sysVoid packages for customized components. Recovery includes restore points and an offline reset option.

Integrated [WildOS through 8234aaff](https://github.com/wildorigins/wildos/commit/8234aaff132d1ba0a2c238a57967819c479213d7), including Windows Mode setup and shutdown fixes, USB tethering, browser link shortcuts in Files, PDF read-aloud volume and notification fixes.

### Test coverage

The installer, graphical updates, restore points and offline reset were exercised in QEMU. The portrait picker and timed login were tested with the latest local packages. Windows 11 setup was stopped before completion. App compatibility, gaming and anti-cheat behavior have not been verified.
