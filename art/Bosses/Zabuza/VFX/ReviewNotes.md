# Zabuza Water Dragon — Review Notes

Updated after Oleada 1 Frente 1 (Codex), Frente 2 (Antigravity), live `SalvandoDimensiones_Offline.rbxlx` playtest + `BeamVerify_1` visual proof, Asset Manager upload, and live Playtest verification on `placeId: 71010396569731` (`universeId: 10789141073`).

## Resolved and verified in code + Studio

- **Lower and shape the flight path.** Smoothstep emerge-swim-dive curve in `ZabuzaVFX.luau` (emerges at `2.4` studs, crests at `5.2–6.6` studs, dives to `~2.8` studs into the terminal splash), tightened sway (`2.0` studs) and FK joint amplitudes inside the `7.2`-stud hit lane.
- **Match the visual endpoint to the server impact.** `ZabuzaAttack.luau` clips the Water Dragon against `ArenaBounds` (`Circle` / `Rect` + `FloorY`) and sends a frozen `DragonPayload` (`AttackId`, `Origin`, `Direction`, `EndPosition`, `FloorY`, `StartTime`, `LaunchTime`, `Speed`). `ZabuzaVFX.luau` animates and telegraphs strictly from `Origin` to `EndPosition`, waiting for authoritative `WaterDragonImpact` / `WaterDragonCancel`.
- **Shared primitives and deterministic cleanup.** Migrated `ZabuzaVFX.luau` onto `VFXPrimitives.luau` (`CreateEffectScope` with particle cap `240` and sound cap `6`, `CreateAnchor`, `GroundTelegraph`, `EmitBurst`, `Shockwave`, `PlaySpatialSound` with `±8%` pitch variation and `MaxConcurrent = 2`, `CameraImpulse`, and `HighlightPulse`). All temporary `PointLight` instances set `Shadows = false`.
- **Segment geometry & manifest alignment.** All 6 `MeshPart` segments in `ZabuzaWaterDragonAsset.rbxmx` match `ZabuzaConfig.WaterDragonSegments` `InitialSize` and `MeshId` with overlapping `SpineDist` bounds at rest (scale `2.25x`). All 4 attacks (`HeavySpinSlash`, `SilentKill`, `WaterPrison`, `WaterDragon`) are registered with verified frame counts and canonical markers in `art/Bosses/Zabuza/Motion/MotionManifest.json`.
- **Isometric visual inspection in Studio (`ScreenCapture_3_DiagDragon`, `Offset = (42, 58, 42)`, `FOV = 32`).** All 6 articulated Water Dragon segments align cleanly at `2.25x` scale with zero visible gaps along the lowered curve (`Y = 4.41..7.35`).
- **`GroundTelegraph` fallback fix CONFIRMED visually (`BeamVerify_1`).** Side-by-side isometric capture proved the old radial fallback rendered 6 faint dots while `laneTexture = ""` with existing `VFXPrimitives.GroundTelegraph` orientation renders a crisp solid danger lane (no edits needed in `VFXPrimitives.luau`).
- **Etapa A provisional arena playtest (8/8 PASS, `SalvandoDimensiones_Offline.rbxlx`).**
  - `ResolveArenaBounds`: PASS (`Circle`, `R=62`, `FloorY=0`).
  - Scenario 1 (`HeavySpinSlash`): PASS (`Slash=true`, `Slam=true`, `Ally3Dmg=57.0`).
  - Scenario 2 (`WaterDragon` center cast): PASS (clipped to `R=62.00`).
  - Scenario 3 (`WaterDragon` edge-of-arena cast from `X=42`): PASS (`dist=20.00`, `endX=62.00`).
  - Scenario 4 (`WaterPrison` + immunity): PASS (`dmg=93.0`, `regrabBlocked=true`).
  - Scenario 5 (Phase 2 at 50% HP + `KirigakureMist`): PASS (`HP=1852/4115`, `ZabuzaPhase2=true`).
  - Scenario 6 (Mid-cast cancel before launch, no competing AI): PASS (`returned=false`, `h1=h2=h3=500`).
  - Scenario 7 (4-player co-op non-duplicate piercing hit, no competing AI): PASS (`d1=d2=d3=38.0`).
  - Scenario 8 (Cleanup): PASS (`ActiveVFXFolders=0` after TTL expiry).
- **All 7 custom assets imported via Asset Manager and wired in `ZabuzaConfig.luau`:**
  - `WaterDragonTextures`: `Stream = 136412761231630`, `Splash = 118904873323493`, `Mist = 106958106488133`, `WaveRing = 127084944223822` (`PreloadAsync => Success` in `GameId = 10789141073`).
  - `WaterDragonSounds`: `Charge = 113151412899093`, `Surge = 90849144745637`, `Impact = 89211550867423` (uploaded by `Aguerope06`, `userId: 5689388175`).

## Runtime access note (Creator Hub permission, 1 click)

- The 3 audio IDs were uploaded to `Aguerope06` (`userId: 5689388175`), while `universeId: 10789141073` is owned by `userId: 11272439446`. During Playtest, Studio logged `Requester does not have permission for Asset.` on those 3 IDs. Grant permission for **Experience `10789141073`** in Creator Hub → Creations → Development Items → Audio (for `113151412899093`, `90849144745637`, `89211550867423`) so they play with zero code changes.
- Freshly uploaded image IDs `136412761231630`, `106958106488133`, `127084944223822` returned `PreloadAsync => Success` with a transient `No asset content representation found while do_not_fallback_to_baseline is set to true.` console notice while Roblox finishes processing mip representations (re-check visually once processed).
