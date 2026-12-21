#pragma once

// Backup without a window, for other apps: Files' Rewind and Settings >
// System > Backup and Rewind. Each prints one JSON object on standard
// output and never asks anything of the person: no password prompt, no
// polkit dialog to mount the drive. A drive that isn't plugged in, a
// repository another backup has locked or a keyring without the password
// comes back as a `state` straight away.
//
//   prismos-backup --rewind-status
//       { state, driveName, lastBackup, driveUsed, driveTotal, cached,
//         snapshots: [{ id, time }] }   oldest first; from the drive when
//         plugged in, else as last seen
//   prismos-backup --versions PATH
//       { state, versions: [{ snapshot, time, type, size, mtime }] }
//         every backup holding PATH, oldest first
//   prismos-backup --list-folder SNAPSHOT PATH
//       { state, entries: [{ name, type, size, mtime }] }
//   prismos-backup --restore-version SNAPSHOT PATH TARGET
//       { state }   PATH as it was in SNAPSHOT, written to TARGET, which
//         must not exist yet
//
// state is "ready", "notSetUp", "noDrive", "noBackups", "needPassword",
// "locked" or "failed" (then also `error`, a sentence for the person).
namespace RewindCli
{
bool wanted(int argc, char *argv[]);
int run(int argc, char *argv[]);
}
