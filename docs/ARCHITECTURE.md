# Drop a Drill — Technical Architecture

## Authority & Module Map
- `ReplicatedStorage.Shared.GameConfig`: Central static definitions for Strata, Drill Bits, Quarry Boulders, Finds Catalog, Mutations, Pedestal Slot costs, Index Milestones, Rebirth rules, and placeholder Monetization IDs.
- `ReplicatedStorage.Shared.DrillMath`: Pure deterministic math module for depth calculation, effective luck, weighted RNG rolling (injectable RNG for unit testing), Cash/sec income, offline earnings (24h cap), and number formatting.
- `ReplicatedStorage.Shared.ModelFactory`: Procedural 3D low-poly builders for Drill Bits, Fossils, Crystals, Relics, Test Boulders, and Mutation visual effects.
- `ServerScriptService.WorldBuilder`: Idempotent Edit/Runtime world generator building the Spawn Plaza, Central Bit Shop, Index/Rebirth Monument, and 6 Side-by-Side Player Plots with protruding 8-layer Cutaway Earth Columns (`Workspace.DropADrillWorld`).
- `ServerScriptService.DataService`: Session-safe profile manager (`DropADrill_Profiles_v1`) using `DataStoreService` when available and graceful in-memory fallback in unpublished Studio sessions.
- `ServerScriptService.ShopService`: Global 240-second rotating Drill Bit stock manager.
- `ServerScriptService.MuseumService`: Authoritative Museum Pedestal placement, slot unlocking, Find selling, duplicate selling, and Vault Cash collection logic.
- `ServerScriptService.GameServer`: Authoritative server coordinator for plot assignment, Quarry AFK training, Drill Launch validation & roll resolution, Museum/Vault delegation, Rebirth, and MarketplaceService placeholder hooks.
- `ServerScriptService.UnitTestRunner`: Manual Play-mode entry point invoking `ServerStorage.UnitTest.RunUnitTest`.
- `StarterPlayer.StarterPlayerScripts.DropADrillClient`: Client HUD (`DropADrillHUD`), world ProximityPrompts, Drill Launch triggers, and UI coordination.
- `StarterPlayer.StarterPlayerScripts.ClientModules`:
  - `UiKit`: Stylized low-poly simulator UI builders.
  - `CutawayDirector`: Cutaway Plunge camera & VFX director and Find Reveal sequencing.
  - `Modals`: Bit Shop, Museum/Index, Quarry Upgrade, Rebirth, and Offline Earnings modals.
  - `TrainingAnimator`: Quarry Test Boulder drilling animation and spark VFX.
- `ServerStorage.UnitTest`:
  - `RunUnitTest`: Lightweight Luau test runner.
  - `Cases.DrillMath_Test`: Unit tests for `DrillMath`.
  - `Cases.MuseumService_Test`: Unit tests for `MuseumService`.

## Security & Validation
- All Cash, Power, Bits, Finds, Pedestal placements, and Restock timers are server-authoritative.
- `LaunchDrill` validates bit ownership, drill cooldown, and clamps `timingScore` to `[0, 1]`.
- `TrainAction` verifies player proximity to their own plot's Quarry Pad before accruing Power.
- `MuseumAction` verifies ownership of `findUid` and unlocked `slotIndex` bounds.
