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

2. **Create an empty GitHub repository** named `drop-a-drill` (do not initialize it with a README or `.gitignore` on GitHub).

3. **Commit the synced scripts and push to GitHub:**
   ```bash
   git add .
   git commit -m "feat: sync Drop a Drill scripts from Roblox Studio"
   git remote add origin https://github.com/<your-username>/drop-a-drill.git
   git push -u origin main
   ```

4. **Update the Experience Title in Roblox Studio:**
   Open **Home → Game Settings → Basic Info** and rename the place from `Drill it` to **Drop a Drill**.
