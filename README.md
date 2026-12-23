# DrillBlocks-Brutal

Rayfield Gen2 cheat for **Drill Blocks for Brainrots** (placeId 78177131121429).

## Load

`lua
loadstring(game:HttpGet('https://raw.githubusercontent.com/altzql8-hue/DrillBlocks-Brutal/main/drill-blocks-brainrots.luau'))()
`

## What it does

- **Brutal Auto Farm** - teleports character to other plots' enabled StealProximityPrompts, fires ireproximityprompt, then teleports to your base and fires PlaceProximityPrompt in an empty slot, looping with backoff (server steal cooldown/target protection respected; retries automatically). Optional wild brainrot fallback teleports to workspace.Items and fires their Carry prompt.
- **Spin Wheel Smart Rapid Fire** - reads SpinWheelData and fires SpinWheel(true) only while PaidSpins > 0 or a free spin is ready, then idles until the ~22 min cooldown recharges. Verified cash-out (5 spins paid 10M+).
- **Auto Collect Own Pads** - fires RequestCollectCash on every funded Money pad in your own base (verified).
- **Auto Buy Strength** - fires IncrementStrength while above your money reserve.
- **Brainrot ESP + Tracers** - labels every workspace.Items brainrot with name, mutation, traits, distance, color-coded, plus tracer lines to bottom-center.
- **Teleport to My Base / Nearest Brainrot**, Speed Hack, Jump Power, Infinite Jump.
- **Remotes & Shovels** - Sell All, Inventory, Rebirth, Strength refresh, Equip/Buy drill dropdown.
- **Dev Tools** - check/load KrakenM0dz's Cobalt spy (getgenv().Cobalt) for remote inspection. Cobalt is a developer remote spy, not needed for the farm itself; it can lower FPS while active.

Use Read Spin Wheel Status to see PaidSpins, FreeAvailable and CooldownRemaining.
Use the Brutal Auto Farm tab buttons Run One Farm Cycle / Place Carried Brainrot Now for manual control.

## Cobalt

Cobalt (KrakenM0dz/Cobalt-Spy-Reimagined) is accessible as getgenv().Cobalt / getgenv().CobaltAPI when loaded. It is a remote-spy developer tool for inspecting FireServer/OnClientEvent traffic (useful for finding new exploits). It is optional and not part of the farm runtime.