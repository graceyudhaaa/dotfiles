---
name: linux-desktop-app-management
description: Use when installing Linux apps or setting defaults.
version: 0.1.0
platforms: [linux]
---

# Linux desktop application management

Install desktop applications, integrate AppImages with Gear Lever, and change per-user application defaults. Use live discovery rather than assuming the desktop, architecture, install scope, or application identity.

## When to use
- Install a Linux desktop application from an upstream release or Flatpak.
- Import existing AppImages into Gear Lever without redundant integrations.
- Change the default browser and verify link and file associations.

## Prerequisites and discovery
Use `terminal` to inspect `uname -m`, `$XDG_CURRENT_DESKTOP`, available commands, Flatpak remotes, and existing applications. Use `search_files` for desktop entries and AppImage filenames; inspect user application directories as well as relevant system directories. Include hidden directories and case-insensitive `.AppImage` extensions where needed; avoid costly cache and dependency trees.

Resolve ambiguous application names before downloading. Distinct upstream projects can share the same display name and both publish AppImages. Ask a short choice question when repository descriptions show genuinely different apps. Do not select solely by search ranking.

## Gear Lever workflow
1. Discover whether Gear Lever is installed. With an existing Flathub remote, the demonstrated per-user install is `terminal(command="flatpak install --user --noninteractive flathub it.mijorus.gearlever", timeout=600)`. Confirm remote scope before installing; do not change system configuration unnecessarily.
2. Inspect current CLI using `flatpak run it.mijorus.gearlever --help` and integration flags using `flatpak run it.mijorus.gearlever --integrate --help` through `terminal`.
3. Inventory before writing: `flatpak run it.mijorus.gearlever --list-installed --json`. The JSON has `schema_version` and an `installed` array. Entries include name, path, desktop ID, version, update manager, and embedded-source status.
4. Compare the inventory with discovered AppImages. Gear Lever can recognize apps previously integrated by AppImageLauncher automatically. Import only missing apps rather than blindly re-integrating every file.
5. For new downloads, resolve the selected upstream's current release and architecture-specific asset. Download the AppImage and publisher checksum manifest, if provided. Verify SHA-256 against the exact asset basename before integration. Download data to files; never execute network response content as code.
6. Integrate each missing app with `flatpak run it.mijorus.gearlever --integrate <absolute-path> --yes`. Use confirmed live CLI flags; replacement is not implicit permission to overwrite an existing app.
7. Re-run `--list-installed --json`. Verify every intended app appears and record its resulting path and desktop ID. Integration can place files under `~/AppImages` with normalized lowercase `.appimage` names; do not assume the download path remains the installed path.
8. Report what was integrated versus already detected. State exclusions explicitly. Installer copies and AppImage-management helpers should not silently be counted as ordinary apps; leave them untouched unless requested.

## Default browser workflow
1. Read existing default with `xdg-settings get default-web-browser` through `terminal`.
2. Locate the installed browser's actual `.desktop` ID with `search_files`, including user and system application directories. A command name is not necessarily the desktop ID.
3. Through `terminal`, set `xdg-settings set default-web-browser <desktop-id>` and use `xdg-mime default <desktop-id> <mime-type>` for `x-scheme-handler/http`, `x-scheme-handler/https`, and `text/html`.
4. Read back `xdg-settings get default-web-browser` and `xdg-mime query default <mime-type>` for all three types. Report success only if they match.

## Pitfalls
- Flatpak and AppImage installations of the same app are distinct. Do not uninstall either as incidental cleanup.
- Do not remove an older AppImage manager or its helper while importing apps unless the user requests it.
- Inventory recognition is evidence of integration, not evidence that the GUI launches successfully.
- An updater listed as `GithubUpdater` with `embedded_source: true` demonstrates update-source detection, not that updates were downloaded, enabled on a schedule, or tested.
- Check return codes and resulting inventory rather than trusting a final shell command that may mask an earlier failure.
- Installed versions and paths from a prior session are examples, never current release discovery.

## Verification
A successful import has a Gear Lever inventory entry for the intended upstream app, a real installed path, and a desktop ID. Distinguish checksum verification, integration verification, and GUI launch verification in the final answer; do not claim a launch test that was not performed.

## References
See `references/gear-lever-and-release-identity.md` for the demonstrated CLI behavior and a same-name upstream disambiguation example.
