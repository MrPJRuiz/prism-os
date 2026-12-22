# Prism OS Beta performance notes, December 22, 2026

## What changed

The Beta merge integrates 87 upstream commits from `e993e10a..b5ddf6ef` against Prism `3ccc716d`. Run `git log --reverse --oneline e993e10a..b5ddf6ef` to see the complete list. The changes cover localization, installer and live media, Files, network profiles, driver enrollment, Windows Mode, controller support, office integration and build isolation.

Prism keeps its package and service names, artwork, US default, encryption choice, account selector and [static boot selector](beta-boot.md). The browser workaround for affected Radeon and nouveau displays runs through Chromium. The two upstream lock clocks map to the shared Prism header. SSH remains restricted to Home by the Prism helper. Calamares builds its translations from source. The old kernel and boot selector remain available.

For 7.4 and newer, the base package enables Intel HWP dynamic boost at startup with AC power, an active Intel P-state driver and writable hardware support. This allows a short boost when work resumes after I/O. The development PC already has the local override, so the packaged unit skips that machine. This feature predates 7.4. No kernel-to-kernel speedup was measured. The test host had MGLRU enabled (0x7), 8 GiB zstd zram, NVMe scheduler none, and Btrfs with noatime and zstd:1 compression.

## SQLite system upgrade

Beta now uses [Debian's SQLite 3.55.0 source package](https://packages.debian.org/sid/libsqlite3-0), rebuilt for Debian 13 as `3.55.0-1~prismos1`. The system library serves dynamically linked clients, including Mail. The separate Mail library is retired. Programs that embed SQLite manage their own copies. The existing Plasma runtime under /opt/prism68 already carries 3.55.0.

The new build retained all public sqlite3_ symbols. None of 31 consumers checked on the development PC imported any of the seven removed internal symbols. Python, Qt SQL linkage, Mail placement, WAL, full-text search, DELETE LIMIT and integrity checks passed. The 64-bit and 32-bit libraries and development packages installed together in a disposable trixie environment. The container was then rolled back to Debian's original version. The live PC only needed amd64.

The Debian build took 88.362 seconds staged and 88.996 seconds installed on speedtest1 size 1000, about 26% lower elapsed time than the earlier system median. Its compatibility build is slower on this workload than the original private amalgamation. These are individual retests. The tables below document the earlier trial.

### Building and maintaining Beta

Run `build-iso.sh` on beta or set `PRISMOS_PACKAGES_CHANNEL=beta` for detached CI. A disposable builder downloads the pinned source files, builds both architectures and validates the libraries. The build caches the results under out/sqlite-beta. Install libsqlite3-0, sqlite3 and prismos-sqlite together. The companion package provides the prism-sqlite3 alias and a signed local APT source for matching 32-bit, development and extension packages. No unstable binary repository is added. Run apt update after installation.

Prism must track Debian and SQLite security fixes because this version sorts above trixie's 3.46.1 packages. For each update refresh the source digests from Debian's signed Sources index, advance the package revision, rebuild both architectures and rerun ABI, dependency, rollback and database tests before release. Do not publish an independently rebuilt companion under a previously published version.

### Earlier private runtime measurements

Linux 7.4.0-prism-beta1, Intel Core i7-14700KF, same NVMe Btrfs filesystem, three rotating runs per variant. The same dynamically linked SQLite 3.55 speedtest1 runner used size 1000 and a fresh file with quick_check after every run. The two libraries have different builds as well as different versions. The original upstream test and Ubuntu used other environments. These figures do not establish a comparison with Ubuntu or isolate the cost of snapshots.

| Configuration | Round 1 (s) | Round 2 (s) | Round 3 (s) | Median (s) |
|---|---:|---:|---:|---:|
| Debian 3.46.1 | 119.755 | 120.120 | 119.875 | 119.875 |
| Prism 3.55.0 | 74.501 | 74.703 | 74.726 | 74.703 |
| Prism 3.55.0 with WAL and checkpoints | 71.987 | 71.902 | 72.313 | 71.987 |

The OR-index query alone dropped from a median 53.258 to 14.672 seconds. The overall reduction was 37.7% with the private build. Compare the installed system build with the old library using `bash tools/benchmark-prism-sqlite.sh /path/to/sqlite-src-3550000 /path/to/extracted-debian-3.46.1-libdir` after generating sqlite3.h and installing the package.

The separate write test inserted 1,000 rows with 512-byte payloads and synchronous FULL. Median milliseconds across three files per case include a final WAL checkpoint.

| SQLite | DELETE individual | DELETE batches of 50 | WAL individual | WAL batches of 50 |
|---|---:|---:|---:|---:|
| Debian 3.46.1 | 12653.06 | 247.86 | 3210.50 | 69.14 |
| Prism 3.55.0 | 12768.93 | 252.22 | 3251.75 | 72.38 |

Run `python3 tools/test-sqlite-commits.py` with and without LD_LIBRARY_PATH pointing to the extracted old library on a scratch directory. All 24 databases retained the last committed row and discarded a pending deletion after abrupt writer exit. A process exit does not simulate power loss.

### Performance policy

Keep filesystem copy-on-write, checksums and restore points. Group related writes inside short transactions when the operation can commit as a unit. Keep separate durability boundaries for independent user actions. Use [WAL](https://sqlite.org/wal.html) for suitable local databases and keep [FULL synchronization](https://sqlite.org/pragma.html#pragma_synchronous) for durable data. Mail already uses WAL with NORMAL for its rebuildable search cache. The new code skips redundant schema-version writes and avoids replacing unchanged folder entries. The placement test in `packages/prismos-mail/tests` checks that 1,000 repeated placements create no WAL frames and a changed text ID still updates.

## System SQLite rollback on the development PC

Close programs using SQLite. From /var/tmp/prism-sql355 use the cached packages below. The transaction was simulated on the live PC. If additional SQLite packages have since been installed, review the simulation again and include matching versions of those packages.

```sh
sudo apt-get --allow-downgrades install ./libsqlite3-0_3.46.1-7+deb13u2_amd64.deb ./prismos-sqlite_3.55.0-1~beta1_amd64.deb sqlite3-
sudo apt-get update
```

This returns the system to the prior Debian runtime and restores the previous private package. Restart affected applications to reload libraries. The full ISO, boot path and installer remain untested for this revision.
