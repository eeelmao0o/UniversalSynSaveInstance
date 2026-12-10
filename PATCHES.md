# Local patches

eeelmao SaveInstance is based on UniversalSynSaveInstance https://discord.gg/wx4ThpAsmw
(source: https://codeberg.org/phoriah/UniversalSynSaveInstance, AGPL-3.0). This file lists what changed.

## 1. Union geometry lost (`PartOperation.Content`)

**Symptom:** unions, even ones right next to the player, open in Studio as empty or invisible.

**Cause:** the `PartOperation.Content` fix only called `gethiddenproperty_fallback(instance, "AssetId")`.
That fallback is `nil` by default (`RiskyServicesDisabled.UGC = true`), so the call errored. After the
first error `readProperty` sets `property.Fallback = nil`, so every union after that was saved without geometry.

**Fix** (in both `saveinstance.luau` and `saveinstance.lua`, search for `PATCH:`):
- read `AssetId` with the executor's `gethiddenproperty` first, then the UGC fallback
- a union that still cannot be read returns `__BREAK` (skips only that union), and `readProperty`
  keeps the fallback for the next union

Not tested in Roblox yet.

## 2. Branding

`saveinstance.luau` / `saveinstance.lua`: header and the notices written into every save say
"eeelmao SaveInstance (based on UniversalSynSaveInstance https://discord.gg/wx4ThpAsmw)".
The credit string is required by LICENSE section 7(b).

## 3. Menu and Laporan Asset

- `menu.luau`: window with the "Save Place" and "Laporan Asset" tabs. Loads the other files from GitHub,
  falls back to `ussi_dev/` in the executor workspace.
- `dev/asset_report.luau`: lists every asset ID in the place, looks up the owner with
  `MarketplaceService:GetProductInfo`, flags assets not owned by the game owner. Runs standalone or inside the menu
  (pass a Frame as the first chunk argument).

## Workflow

```powershell
# copy edits to the executor (clear ussi_cache after a fix):
.\dev\sync.ps1 -Workspace "C:\path\to\executor\workspace" -ClearCache
```

In the executor: `getgenv().ESI_PREFER_LOCAL = true`, then load `ussi_dev/menu.luau`.
