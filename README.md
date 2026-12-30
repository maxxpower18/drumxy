# DrumXY — iPadOS AUv3 Session Drummer MIDI FX

**Developer:** `maxxpower18`  
**AUv3 Component:** `aumi` / `dmxy` / `Mx18` (`maxxpower18: DrumXY`)  
**Target:** iPadOS 27 (and iPadOS 17+) · Optimized for **REM DAW** + **Klevgrand OneShot**

## Features
- **13 Genres × 3 Unique Drummers = 39 Drummers**: Rock, Heavy Rock, Indie Rock, Indie Pop, Post Punk, Pop Rock, Grunge, Black Metal, Gothic Metal, Synthpop, Industrial, EDM, and **Percussion** (Middle Eastern, Folk, Asian).
- **780 Named Patterns**: 15 Genre Patterns + 15 Drummer-Unique Patterns per drummer.
- **Session Drummer Controls**: XY Pad (`Simple ↔ Complex` × `Soft ↔ Loud`), 5 Macro Knobs (`Humanize`, `Swing`, `Fill Amount`, `Fill Complexity`, `Ghost Notes`), Time Feel (`½× | 1× | 2×`), Lead Hand & Rate overrides, Fill Style picker (`Auto | Snare | Toms | Linear | Build | Stop`), Crash Placement (`Auto | Off | Bar 1 | 4 Bars | 2 Bars`), and Snare Flams + natural R/L hand dynamics.
- **Regenerate Engine**: Mutates hi-hats, toms, kick pickup/ghost notes, and snare ghost notes while keeping the core beat spine intact.
- **Full 4-Bar / 8-Bar Sequencer**: Visualizes all 64 or 128 steps (with highlighted Fill/Stop zones) and direct `LOUD | NORMAL | GHOST | ERASE` touch drawing on **Kick & Snare only**.
- **Per-Part Mute / Solo**: Turn off any kit part for instant snare-only or stripped grooves.
- **Kit Map for Klevgrand OneShot**: 10 Base Kit Parts (**Kick, Snare, Open Hi-Hat, Closed Hi-Hat, Hi-Hat Pedal Closed, High Tom, Mid Tom, Low Tom, Crash, Ride Cymbal**) + 5 free renameable Custom slots, interactive piano key audition/assignment, Min/Max Velocity bounds, Part Volume (0–200%), C3/C4 octave labeling, and MIDI channel selection.
- **Top-Bar Drag-to-DAW MIDI**: Always-accessible 4-Bar / 8-Bar MIDI drag handle (plus Full Song MIDI drag in Song Mode).
- **Drummer ON/OFF**: Silences drummer output while passing REM DAW timeline MIDI regions straight through to OneShot.
- **20 Renameable Pattern Slots**: Independently store pattern, drummer, macros, XY, feel overrides, variant seed, mutes, and custom Kick/Snare patterns.
- **Song Mode**: Arrange any of the 20 slots with **Smart Transition Logic**, per-block **Build / Crescendo** swells, and **1-Beat / 2-Beat Drop Stop** transitions before Choruses.
- **Saveable Presets & Kit Maps** + full AUv3 `fullState` DAW project recall.
- **Zero-Allocation C++ Real-Time DSP Kernel**: Wait-free triple-buffered timeline, fast-path active note tracking, and sample-accurate MIDI output.

## Sideloading to iPad with Sideloadly
1. Open the **Actions** tab in this GitHub repository and select the latest **Build DrumXY Unsigned IPA** run.
2. Download the **`DrumXY-unsigned-ipa`** artifact and unzip it to get `DrumXY-unsigned.ipa`.
3. Connect your iPad to your computer and open **Sideloadly**.
4. Drag `DrumXY-unsigned.ipa` into Sideloadly, enter your Apple ID, and click **Start**.
   - Sideloadly automatically signs both `DrumXY.app` and its embedded AUv3 extension (`PlugIns/DrumXYExtension.appex`).
5. On your iPad, go to **Settings → General → VPN & Device Management**, trust your developer profile, then launch **DrumXY** once so iPadOS registers the AUv3 plugin.
6. Open **REM DAW**, create an instrument track with **Klevgrand OneShot**, and insert **`maxxpower18: DrumXY`** in the track's **MIDI FX (AUv3)** slot before OneShot.
