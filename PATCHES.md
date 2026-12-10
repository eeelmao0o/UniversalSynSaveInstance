# Local patches

Fork of [UniversalSynSaveInstance](https://codeberg.org/phoriah/UniversalSynSaveInstance) (AGPL-3.0).
Upstream remote: `upstream`. This fork: `origin`.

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

## Workflow

```powershell
# edit saveinstance.luau, then copy it to the executor (clear ussi_cache after a fix):
.\dev\sync.ps1 -Workspace "C:\path\to\executor\workspace" -ClearCache
```

In the executor run `dev/loader_local.luau` (copied to `ussi_dev/loader_local.luau`).

Pull upstream updates:

```powershell
git fetch upstream
git merge upstream/main
```
