# Prism OS release policy

Use the `beta` branch and Beta update channel for ongoing development.
Only update the `stable` branch, promote packages to Stable, or replace
Stable ISOs and recovery media when the user explicitly requests a Stable release.
Keep public Stable download links on the approved release during Beta testing.

Whenever publishing an ISO, also publish the corresponding signed package
update to every channel receiving that ISO. Test upgrades from the previously
published installed systems through Settings, verify the public APT indexes and
package downloads, and document any restart or review steps. Keep migrations
that remove apps behind an explicit review. Report any outstanding channel
work separately from ISO publication.
