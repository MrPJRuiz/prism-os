# Prism OS Beta performance notes, December 22, 2026

## What changed

The Beta merge integrates 87 upstream commits from `e993e10a..b5ddf6ef` against Prism `3ccc716d`. Run `git log --reverse --oneline e993e10a..b5ddf6ef` to see the complete list. The changes cover localization, installer and live media, Files, network profiles, driver enrollment, Windows Mode, controller support, office integration and build isolation.

Prism keeps its package and service names, artwork, US default, encryption choice, account selector and First Light handoff. The browser workaround for affected Radeon and nouveau displays runs through Chromium. The two upstream lock clocks map to the shared Prism header. SSH remains restricted to Home by the Prism helper. Calamares builds its translations from source. The old kernel and boot selector remain available.

For 7.4 and newer, the base package enables Intel HWP dynamic boost at startup with AC power, an active Intel P-state driver and writable hardware support. This allows a short boost when work resumes after I/O. The development PC already has the local override, so the packaged unit skips that machine. This feature predates 7.4. No kernel-to-kernel speedup was measured. The test host had MGLRU enabled (0x7), 8 GiB zstd zram, NVMe scheduler none, and Btrfs with noatime and zstd:1 compression.

## SQLite

Beta builds use [SQLite 3.55.0](https://sqlite.org/changes.html) for Mail, including Calendar, and the `prism-sqlite3` shell. Only the private runtime is updated. The Debian system library stays available for other applications, multiarch, security updates and fallback. The Debian build exports internal symbols absent from the upstream amalgamation. The private runtime needs its own security monitoring. For each update check the [official archive and SHA3 digest](https://sqlite.org/download.html), advance the package revision and rerun the public symbol and feature tests. Use the source tree so SQLite generates the parser for UPDATE and DELETE limits.

Build from the repository root on trixie amd64 with the dependencies in `build/Dockerfile`. The image builder selects Beta on a local beta branch. In detached CI set `PRISMOS_PACKAGES_CHANNEL=beta`. For a standalone package use `PRISMOS_PACKAGES_CHANNEL=beta bash tools/build-prism-sqlite.sh`. An optional first argument selects a local source zip. Check the loaded path with `ldd /usr/bin/prismos-mail | grep sqlite`.

### Measurements

Linux 7.4.0-prism-beta1, Intel Core i7-14700KF, same NVMe Btrfs filesystem, three rotating runs per variant. The same dynamically linked SQLite 3.55 speedtest1 runner used size 1000 and a fresh file with quick_check after every run. The two libraries have different builds as well as different versions. The original upstream test and Ubuntu used other environments. These figures do not establish a comparison with Ubuntu or isolate the cost of snapshots.

| Configuration | Round 1 (s) | Round 2 (s) | Round 3 (s) | Median (s) |
|---|---:|---:|---:|---:|
| Debian 3.46.1 | 119.755 | 120.120 | 119.875 | 119.875 |
| Prism 3.55.0 | 74.501 | 74.703 | 74.726 | 74.703 |
| Prism 3.55.0 with WAL and checkpoints | 71.987 | 71.902 | 72.313 | 71.987 |

The OR-index query alone dropped from a median 53.258 to 14.672 seconds. The overall reduction was 37.7% with the private build. Reproduce with `bash tools/benchmark-prism-sqlite.sh /path/to/sqlite-src-3550000` after generating sqlite3.h and installing the package.

The separate write test inserted 1,000 rows with 512-byte payloads and synchronous FULL. Median milliseconds across three files per case include a final WAL checkpoint.

| SQLite | DELETE individual | DELETE batches of 50 | WAL individual | WAL batches of 50 |
|---|---:|---:|---:|---:|
| Debian 3.46.1 | 12653.06 | 247.86 | 3210.50 | 69.14 |
| Prism 3.55.0 | 12768.93 | 252.22 | 3251.75 | 72.38 |

Run `python3 tools/test-sqlite-commits.py` with and without `LD_LIBRARY_PATH=/usr/lib/prismos/sqlite` on a scratch directory. All 24 databases retained the last committed row and discarded a pending deletion after abrupt writer exit. A process exit does not simulate power loss.

### Performance policy

Keep filesystem copy-on-write, checksums and restore points. Group related writes inside short transactions when the operation can commit as a unit. Keep separate durability boundaries for independent user actions. Use [WAL](https://sqlite.org/wal.html) for suitable local databases and keep [FULL synchronization](https://sqlite.org/pragma.html#pragma_synchronous) for durable data. Mail already uses WAL with NORMAL for its rebuildable search cache. The new code skips redundant schema-version writes and avoids replacing unchanged folder entries. The placement test in `packages/prismos-mail/tests` checks that 1,000 repeated placements create no WAL frames and a changed text ID still updates.

## Rollback on the development PC

Close Mail and Calendar. From `/var/tmp/prism-sql355` the following transaction was simulated successfully. Retain the two downloaded packages until the trial ends.

```sh
sudo apt-get --allow-downgrades install ./prismos-mail_0.2.54_amd64.deb ./prismos-ui_0.1.80+prism1+r1683_amd64.deb prismos-sqlite-
```

Removing only prismos-sqlite makes the new Mail binary fall back to Debian on the next launch. No data migration or database format conversion is required. The full integration needs ISO, boot, installer and hardware regression testing before release.
