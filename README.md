# Ventoy ISO Updater

Portable tool that lives on a [Ventoy](https://www.ventoy.net) USB drive and keeps its ISO images up to date.

- Inventories the `.iso` / `.img` files on the drive and checks that each one is intact.
- Checks every image against DistroWatch, endoflife.date and official sites (scrape, RSS, GitHub, SourceForge).
- Labels each one **Current**, **Previous** (newer exists but still supported), **Outdated** or **Abandoned**.
- Downloads the new version (resumable, parallel, SHA256-verified) and lets you **archive**, **replace** or **keep both** — handy for LTS / LTSC.
- Removes images without a replacement (archive, recycle bin or permanent delete).
- Manual download links for images that are not in the catalog.
- Rewrites `ventoy/ventoy.json` references to the new file (with a backup).
- Detects Windows ISO builds by reading the WIM metadata.
- UI in the Windows language (Spanish and English included; add more in `lang\`).

Requires only Windows 10/11 (Windows PowerShell 5.1 and `curl.exe`). Nothing to install.

## Usage

Copy the folder to the root of the Ventoy drive (e.g. `D:\ISOUpdater`) and double-click `ISOUpdater.cmd`.
For a console report: `ISOUpdater.cmd -Reporte`.

Edit `config.psd1` to choose which folders to scan or exclude, and `catalogo.psd1` to add distributions.

Full documentation in Spanish: [LEEME.md](LEEME.md).

## License

MIT
