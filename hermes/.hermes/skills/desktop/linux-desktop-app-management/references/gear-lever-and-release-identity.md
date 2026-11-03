# Gear Lever: demonstrated integration and release identity

## Authoritative starting points
- Gear Lever documentation: https://gearlever.mijorus.it
- Upstream README and CLI overview: https://github.com/mijorus/gearlever
- Flatpak application ID: `it.mijorus.gearlever`

Consult current `--help` rather than assuming flags remain unchanged.

## Validated behavior
The following commands successfully installed and integrated applications in the source session:

```sh
flatpak install --user --noninteractive flathub it.mijorus.gearlever
flatpak run it.mijorus.gearlever --help
flatpak run it.mijorus.gearlever --integrate --help
flatpak run it.mijorus.gearlever --list-installed --json
flatpak run it.mijorus.gearlever --integrate /absolute/path/to/app.AppImage --yes
```

Run these via `terminal`. Six applications integrated by AppImageLauncher already appeared in Gear Lever immediately after installation. Two other AppImages required explicit integration. The inventory included both older `appimagekit_*.desktop` IDs and newly created plain IDs. This is why the inventory should be checked before bulk importing or rewriting launchers.

Integration of downloaded `figcraft-0.13.1-linux-x86_64.AppImage` returned `~/AppImages/figcraft.appimage`, desktop ID `figcraft.desktop`, version `0.13.1`, manager `GithubUpdater`, and `embedded_source: true`. This is historical verification, not a current version recommendation. No GUI launch was tested.

## Same-name projects: FigCraft
Two real projects both published Linux AppImages:
- `storytold/figcraft`: open-source interface design and prototyping in Rust.
- `xflow-lab/figcraft-app`: AI image-creation agent.

The user explicitly chose the first project. For another user's ambiguous request, confirm identity rather than assuming that choice transfers.

GitHub release discovery endpoints:
- `https://api.github.com/repos/storytold/figcraft/releases/latest`
- `https://api.github.com/repos/xflow-lab/figcraft-app/releases/latest`

The demonstrated storytold release had architecture-specific assets and a `SHA256SUMS.txt` manifest. Match the manifest line by the exact asset basename, compare a computed SHA-256, and abort on mismatch before integrating. Select the release dynamically; never freeze `v0.13.1` as latest.

## Scope and reporting
AppImageLauncher Lite's installed helper and a duplicate installer were left untouched and explicitly excluded from the ordinary-app inventory. Obsidian existed as both a Flatpak and an AppImage; neither was removed. These are scope-preservation examples, not reasons to force a particular installation layout.
