# Drop a Drill

A vertical *Throw a Seed*-inspired incremental excavation simulator on Roblox. Train Excavation Power at your Quarry Test Boulder, buy consumable Drill Bits from the rotating shop, time your Power Gauge plunge down an 8-layer cutaway earth column, and display rare Fossils, Crystals, and Relics on Museum Pedestals for passive Cash/sec.

See [docs/GDD.md](docs/GDD.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the game design and module architecture.

## Repository Layout

```text
drop-a-drill/
├── docs/
│   ├── ARCHITECTURE.md
│   └── GDD.md
├── src/
│   ├── ReplicatedStorage/
│   │   └── Shared/
│   ├── ServerScriptService/
│   ├── ServerStorage/
│   │   └── UnitTest/
│   └── StarterPlayerScripts/
├── .gitignore
└── README.md
```

## Connecting Roblox Studio (Script Sync) & GitHub

1. **Sync folders in Roblox Studio** (keep the target folders under `src/` empty before syncing so Studio does not raise a conflict prompt):
   In Roblox Studio's **Explorer**, right-click each service/folder below → **Sync to…** (or **Script Sync → Sync with Directory…**) and select the matching directory:
   - `ServerScriptService` → `src/ServerScriptService`
   - `ReplicatedStorage.Shared` → `src/ReplicatedStorage/Shared`
   - `StarterPlayer.StarterPlayerScripts` → `src/StarterPlayerScripts`
   - `ServerStorage.UnitTest` → `src/ServerStorage/UnitTest`

## Team Create-First Collaboration Workflow

1. **Source of truth:** Roblox **Team Create** is the live workspace, and GitHub `main` is the single branch used for version history, backups, and code review. This works out of the box with Studio's default **Live Scripting** mode (edits apply immediately — just verify nobody is mid-edit before pushing) or optionally with **Collaborative Editing (Drafts)** enabled under **Game Settings → Options** (commit drafts in **View → Drafts** before syncing).
2. **Sync policy (no parallel feature branches):** Do not create or switch to feature branches while Script Sync is connected to Team Create.
   - **Recommended (Single-Syncer):** Only one developer runs Script Sync on `main` and pushes snapshots to GitHub; other collaborators work directly in Studio.
   - **Shared Sync (if multiple people edit locally):** Everyone stays on `main`. Confirm everyone is done editing (or has committed any Drafts) first, have one person commit and `git push origin main`, and have everyone else **close Studio (or pause Script Sync)** before running `git pull origin main` and reopening Studio.
3. **Pushing a snapshot to `main`:**
   ```powershell
   git status
   git add -A
   git commit -m "feat: describe changes"
   git push origin main
   ```
4. **Safety rules:**
   - Never run `git checkout` or switch branches while Roblox Studio is open with Script Sync active.
   - `.gitattributes` keeps `.luau`, `.lua`, and `.md` files on LF so Git on Windows does not fight Roblox Studio's line endings.
   - **Rollbacks:** Close Studio, run `git revert <commit>`, then reopen Studio to sync the fix back into Team Create. For full-place rollbacks (including 3D assets and UI instances outside `src/`), use Roblox Creator Hub's **Place Version History**.
