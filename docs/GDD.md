# Drop a Drill — Game Design Document

## High Concept
**Drop a Drill** is a vertical *Throw a Seed*-inspired incremental excavation simulator on Roblox. Players train Excavation Power at a Quarry Test Boulder, buy consumable Drill Bits from a global rotating shop, time a 1-tap Power Gauge to plunge a drill down a protruding 8-layer cutaway earth column, unearth rare Fossils, Crystals, and Relics with Mutations, and display them on Museum Pedestals to generate passive Cash/sec (including offline earnings).

## Core Gameplay Loop
1. **Train (Quarry Test Boulder)**: Stand on your plot's Quarry Pad to AFK-drill a Test Boulder (`Sandstone → Limestone → Granite → Basalt → Obsidian → Adamantium`) to permanently build **Excavation Power**. Upgrade the Test Boulder with Cash for faster Power/sec.
2. **Stock Up (Global Rotating Bit Shop)**: Spend Cash at the central Bit Shop for consumable **Drill Bits** (8 tiers from the free unlimited **Rust Auger** up to the **Mythic Void Core**). Higher-tier bits multiply Luck, Depth Reach, and Mutation odds. Global shop stock refreshes every 4 minutes.
3. **Launch & Plunge (Cutaway Earth Column)**: Step up to your Drill Rig and tap the **Power Gauge** sweet spot. The camera frames the front cutaway of your protruding 8-stratum earth column while your drill plunges downward:
   - **Topsoil** (0–50m) — `1.0x` Luck
   - **Shale** (50–130m) — `1.5x` Luck
   - **Sandstone** (130–250m) — `2.5x` Luck
   - **Quartz** (250–420m) — `4.5x` Luck
   - **Cavern** (420–650m) — `8.0x` Luck
   - **Deep Slate** (650–950m) — `15.0x` Luck
   - **Basalt** (950–1350m) — `30.0x` Luck
   - **Earth's Core** (1350–2000m) — `65.0x` Luck
4. **Reveal & Display (Museum Yard & Vault)**: At final depth, roll a Find (64 species across Fossils, Crystals, Relics; 6 rarities; 4 Mutations: `Golden`, `Crystalline`, `Molten`, `Void`). Place finds onto Museum Pedestals (4 → 12 unlockable slots) manually via ProximityPrompts or via **Place Best**. Step onto your glowing **Cash Vault Pad** to collect accumulated passive Cash/sec and 24h-capped Offline Earnings.
5. **Reinvest & Rebirth**: Complete **Museum Index** milestones for permanent Luck bonuses, expand Pedestal slots, and **Rebirth** for permanent Cash & Power multipliers.

## Monetization Hooks (Placeholder IDs)
- **GamePasses**: `2x Power`, `2x Luck`, `Auto-Drill`
- **DevProducts**: `Force Shop Restock`
- All IDs live in `ReplicatedStorage.Shared.GameConfig` ready for real Roblox asset IDs.
