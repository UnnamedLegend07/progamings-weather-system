# Progaming's Weather System

A dynamic weather system for Roblox: weighted random weather cycles, server-controlled
rain synced to every player, close/far lightning strikes, and a screen rain effect
(water droplets on the player's screen during storms).

Built for INA 1940s (Indian Military Roleplay) by the BichhuGang team.

## What this is

An optimized rebuild of the **Tempest** weather model (same part placement as the
original), rewritten and extended for our game.

### What I changed / added vs the original

- **Better optimized** - object pooling (`ObjectPool` module) so screen droplets are
  reused instead of created and destroyed constantly
- **Lowered fog** for better visibility during overcast/storm states
- **Rain screen effect** - droplets on the player's screen, intensity synced with the
  weather state (light rain = light droplets, storm = drenched screen)
- **Lightning-safe v3** - if the lightning models, sounds or flash effect are missing,
  the system warns and keeps running the weather cycle instead of erroring
- **Per-player sync** - late joiners get the current weather state immediately
  (attribute-guarded so nobody gets double-fired)
- Weighted weather picker - tune how often each weather type happens in one config table

## Credits (do not remove)

- **Tempest** - base system; part placement follows the original model
- **Rain module** by buildthomas (July 2018) - Apache License 2.0. The license notice
  in the source file must stay in any copy. [License](http://www.apache.org/licenses/LICENSE-2.0)
- **ScreenRain** by boatbomber - Mozilla Public License 2.0
  ([source](https://github.com/boatbomber/Distortion-Screen-Rain)), modified by me to
  auto-sync with the weather remote (modification noted in the file header)
- Server controller v3, client sync, weighted picker and config - **Pro2021Gaming** (me)

## Setup

Explorer placement (same skeleton as Tempest where noted):

```
ReplicatedStorage
  ModuleScript  "Rain"                        <- buildthomas rain module (keep its header!)
  RemoteEvent   "Prog2021gamingWeatherRemote" <- auto-created by the server if missing

ServerScriptService
  Script        "WeatherServer"               <- the v3 controller (config at the top)

StarterPlayer > StarterPlayerScripts
  LocalScript   "WeatherClient"               <- syncs rain visuals to server state
  LocalScript   "ScreenRain"                  <- boatbomber screen droplets (modified)
    ModuleScript "ObjectPool"                 <- child of ScreenRain

SoundService
  SoundGroup    "__ThunderCloseGroup"         <- close thunder Sound objects
  SoundGroup    "__ThunderFarGroup"           <- far thunder Sound objects

Lighting
  ColorCorrectionEffect "__LightningFlash"

Workspace  (same placement as Tempest)
  Model  "ColorLightning"  -> Beam "Beam", Attachments "AttachmentTop" + "AttachmentBottom"
  Model  "Lightning"       -> Beam "Beam", Attachments "AttachmentTop" + "AttachmentBottom"
```

All timings, weather weights, rain look, lightning frequency and the strike zone are in
the `Config` table at the top of WeatherServer - tweak everything there.

## WARNING - before testing in your own game

**Lower the volume of the lightning strike sounds first.** The close-thunder sounds are
loud, and testing with headphones at full volume is not a fun time. The rain volume is
controlled server-side in `Config.Rain.LightVolume` / `HeavyVolume`.

## Structure

```
src/
  server/  WeatherServer.server.luau   (weighted picker, lightning, remote sync)
  client/  WeatherClient.client.luau   (rain visual sync)
  client/  ScreenRain.client.luau      (screen droplets, MPL 2.0, modified)
  client/  ObjectPool.luau             (object pooling)
  shared/  Rain.luau                   (buildthomas rain module, Apache 2.0)
```

If you find a bug or use this in your own game, tell me or contact me - and keep the
credits section intact.
