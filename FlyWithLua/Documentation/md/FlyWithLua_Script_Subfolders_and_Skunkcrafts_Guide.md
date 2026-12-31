<!-- NOTE: This Markdown (.md) file is the source document used by FlyWithLua's built-in in-sim documentation viewer and PDF generator. -->
<!-- For standalone reading outside X-Plane, please open the formatted PDF version at FlyWithLua/Documentation/Guides/FlyWithLua_Script_Subfolders_and_Skunkcrafts_Guide.pdf instead. -->
<!-- doc-style-pdf: preset=manual -->
<!-- doc-style-ui: h1-scale=1.28 h2-scale=1.15 h3-scale=1.04 h4-scale=1.00 -->

# FlyWithLua Script Subfolders & SkunkCrafts Updater Guide

**FlyWithLua 2.9.2+ -- SkunkCrafts Updater v4.2.7+ (v4.2.23+ for Disabled/Quarantine)**  
*Official Architecture Reference, User Guide, and Developer Best Practices*

> **Date:** December 2026  
> **Target Release:** FlyWithLua 2.9.2+ (Built against Dear ImGui 1.92.8 & ImgWindow v2.8.0)  
> **Audience:** End-Users, Aircraft Developers, and Lua Script Authors  

---

## 1. Executive Summary & Background

Historically, FlyWithLua loaded script files strictly from the root of `Resources/plugins/FlyWithLua/Scripts/`. Any `.lua` files placed inside subdirectories were completely ignored during simulator startup.

While this flat layout originally prevented companion or private helper files from executing unintentionally, it created major challenges for modern addon ecosystems:
1. **Root Script Clutter:** Complex addons with multiple auxiliary `.lua` files, textures, sound effects, and configuration files flooded the top-level `Scripts/` directory.
2. **SkunkCrafts Updater Collisions:** The **SkunkCrafts Updater** requires its tracking manifest, `skunkcrafts_updater.cfg`, to live in the same directory as the payload files it manages. In a flat `Scripts/` directory, only one single addon could ever use SkunkCrafts before file name collisions broke updating for all other addons.

Starting with **SkunkCrafts Updater v4.2.7** and **FlyWithLua 2.8.20+**, FlyWithLua now natively supports **controlled 1-level script subfolders**. Furthermore, SkunkCrafts Updater v4.2.7 no longer recognizes `.cfg` files placed at the top level of `Scripts/` -- preventing any single addon from monopolizing the root directory.

Developers can now package their entire addon into a clean, self-contained subfolder that SkunkCrafts tracks, verifies, and updates in-place. If you want a working, ready-to-adapt SkunkCrafts Updater repository hosted for free on GitHub Pages, see **Section 7** below and our official reference project at [github.com/slgoldberg/FlyWithLua-CockpitNotes](https://github.com/slgoldberg/FlyWithLua-CockpitNotes).

---

## 2. End-User Installation Guide

If you are an X-Plane pilot installing an addon or script designed for FlyWithLua and SkunkCrafts Updater, follow these simple rules:

### How to Install
1. **Keep the Folder Intact:** When you download or extract a subfolder-compatible package, do **not** pull individual `.lua` files out of their parent folder.
2. **Place Directly Inside `Scripts/`:** Move or copy the entire folder directly into:
   ```text
   X-Plane 12/Resources/plugins/FlyWithLua/Scripts/<Addon_Folder_Name>/
   ```
3. **Flexible Folder Naming (No Redundant Nesting):** For SkunkCrafts-managed packages, the outer folder name does **not** need to match the script name. For instance, rather than creating awkward redundant paths like `Simple_Ground_Equipment_and_Services/Simple_Ground_Equipment_and_Services/`, you can use a clean, concise folder name like `SGES/`.
4. **Verify Contents:** Look inside the folder. It should contain either:
   * A script whose name matches the folder (e.g., `Scripts/MyScript/MyScript.lua`), OR
   * A `skunkcrafts_updater.cfg` file alongside the addon's main `.lua` scripts (or even by itself in a fresh bootstrap folder before your first SkunkCrafts update downloads the payload).
5. **Managing Add-ons from the Developer Console (`v2.9.2+`):** In the Developer Console, **Run File > Scripts (disabled)/ ...** recognizes depth-1 subfolder add-ons as atomic `[ADDON]` bundles (selecting the folder as a single item rather than descending inside it) and lets you either **Run Once** or **Move to Scripts/ & Run** in place without reloading your other scripts. Right-clicking any row in **Loaded Scripts** also lets you move an entire subfolder add-on cleanly to `Scripts (disabled)/`.

### Directory Structure Example
```text
X-Plane 12/
\-- Resources/
    \-- plugins/
        \-- FlyWithLua/
            \-- Scripts/
                |-- classic_script.lua                         <-- Runs (Root script)
                |-- another_root_mod.lua                       <-- Runs (Root script)
                |
                |-- SGES/                                      <-- Clean SkunkCrafts Subfolder
                |   |-- skunkcrafts_updater.cfg                <-- SkunkCrafts marker
                |   |-- Simple_Ground_Equipment_and_Services.lua <-- Runs (Entry point)
                |   \-- Simple_Ground_Equipment_and_Services/  <-- Nested companion files (Protected)
                |       |-- Front_Line.lua
                |       |-- Threat.lua
                |       \-- Sounds/
                |
                \-- MyCustomHUD/                               <-- Standalone Subfolder Mod
                    |-- MyCustomHUD.lua                        <-- Runs (Base name matches folder)
                    \-- lib_helper.lua                         <-- Private helper (NOT auto-loaded)
```

---

## 3. Discovery Architecture & Loading Rules

FlyWithLua inspects `Scripts/` and immediate 1-level subdirectories during startup or script reload. Discovery operates under three definitive rules:

### Rule 0: Classic Root Scripts (100% Backward Compatible)
Any valid `.lua` file placed directly in `Scripts/` runs exactly as it always has. Existing scripts require zero modifications.

### Rule 1: Standalone Named Subfolder (Single-Script Mod)
If a subfolder does **not** contain `skunkcrafts_updater.cfg`, FlyWithLua only loads the script whose base name matches the folder name:
* `Scripts/WeatherRadar/WeatherRadar.lua` -> **LOADED**
* `Scripts/WeatherRadar/radar_math.lua` -> **SKIPPED** (Can be loaded via `dofile()` or `require()`)
* `Scripts/MyMod.lua/MyMod.lua` -> **LOADED** (Folder extensions like `.lua` are stripped before matching)

This allows standalone script developers to package private modules, images, and config files cleanly in a dedicated directory without auxiliary files executing prematurely.

### Rule 2: SkunkCrafts Updater Subfolder (Multi-Script Addon)
If an immediate subfolder contains `skunkcrafts_updater.cfg` (case-insensitive):
* **All valid `.lua` files located directly inside that 1-level subfolder are loaded as top-level entry points.**
* Non-script files (`.cfg`, `.txt`, `.json`, `.ini`) are ignored by the loader.
* **Sub-subfolders Are Strictly Protected:** Files located in nested subdirectories (e.g., `Scripts/SGES/Simple_Ground_Equipment_and_Services/Front_Line.lua` or `Scripts/MyAddon/modules/extra.lua`) are **never** auto-loaded, ensuring companion and private libraries remain isolated.

### Shared Library Subfolders in `Modules/`
Starting with FlyWithLua v2.9.0+, Lua's module loader (`package.path` in `Internals/FlyWithLua.ini`) also searches `Modules/<LibraryName>/<LibraryName>.lua` (in addition to `Modules/<LibraryName>.lua` and `Modules/<LibraryName>/init.lua`). This lets third-party shared libraries live cleanly in their own `Modules/<LibraryName>/` subfolder alongside helper files and updater manifests while scripts continue to call `require("LibraryName")`.

---

## 4. Defensive Safeguards & Troubleshooting

To prevent accidents, broken updates, and conflicts, FlyWithLua implements several defensive layers:

### 1. Global INI Master Toggle
In `Resources/plugins/FlyWithLua/fwl_prefs.ini`:
```ini
;EnableScriptSubfolders = 0 Disabled (strictly load Scripts/ root files only)
;EnableScriptSubfolders = 1 Enabled (allow 1-level subfolders for standalone scripts and SkunkCrafts Updater)
EnableScriptSubfolders = 1
```
Setting `EnableScriptSubfolders = 0` acts as an immediate master killswitch, strictly reverting FlyWithLua to classic root-only loading without code changes.

### 2. Folder Exclusion Markers
FlyWithLua will immediately skip any subfolder that contains any of the following marker files:
* `.no_run`
* `.norun`
* `.disabled`
* `no_run.txt`

Additionally, any directory whose name ends with `(disabled)` or `[disabled]` is skipped automatically.

### 3. Root Script Shadow Guard
If a script already exists at the root level (e.g. `Scripts/steve-cool.lua`), FlyWithLua will **not** auto-load `Scripts/steve-cool/steve-cool.lua` under Rule 1. This prevents companion data/asset subfolders that share the root script's name from accidentally double-executing.

### 4. Quarantine Recovery & Troubleshooting
If a script in a subfolder encounters a syntax error or crashes at startup or runtime:
* Starting with v2.9.1, FlyWithLua moves the **entire 1-level subfolder** atomically into `Scripts (Quarantine)/<Subfolder>/` (preserving `skunkcrafts_updater.cfg`, user data, helper modules, and assets intact).
* **Remote Repair While Quarantined (`SkunkCrafts Updater 4.2.23+`):** SkunkCrafts Updater `4.2.23+` scans 1-level addon subfolders across `Scripts/*/`, `Scripts (disabled)/*/`, and `Scripts (Quarantine)/*/` -- so developers can push a hotfix and users can repair a quarantined or disabled add-on in place before returning it.
* **First-Time Installation Check:** If an addon script is quarantined upon first install, always inspect `Log.txt` or `FlyWithLua_Debug.txt`. Because the script resides 1 level deeper in the filesystem, legacy scripts that hardcode relative paths (e.g. `../../../../`) may fail to find external scenery or assets.
* Point the script to the proper globals (`CURRENT_SCRIPT_DIRECTORY` for its own folder, or `ROOT_SCRIPT_DIRECTORY` for root `Scripts/`), or report the issue to the author for a permanent update.
* Clicking **Return All Quarantined Scripts & Reload** in the Developer Console (or `Plugins > FlyWithLua > Return all quarantined Lua scripts`) moves the entire addon folder cleanly back to `Scripts/<Subfolder>/`.

---

## 5. Lua Directory Path Globals

FlyWithLua provides comprehensive globals to give script authors clean, reliable access to files:

| Global Variable | Type | Behavior & Purpose |
| :--- | :--- | :--- |
| `SCRIPT_DIRECTORY` / `SCRIPTS_DIRECTORY` | String | **Dynamic by Default (Option A):** Points to the currently executing script's subfolder (with trailing slash) while loading. Automatically captured as a file-local upvalue so callbacks permanently retain their path. Restored to root `Scripts/` when startup finishes. (`SCRIPTS_DIRECTORY` plural alias added in v2.9.1.) |
| `ROOT_SCRIPT_DIRECTORY` | String | **Constant Static Root:** Always points strictly to `Resources/plugins/FlyWithLua/Scripts/`. Use this whenever your script needs to verify or interact with other installed scripts or root resources. |
| `SCRIPTS_DISABLED_DIRECTORY` | String | **Disabled Scripts Root (v2.9.1+):** Always points to `Resources/plugins/FlyWithLua/Scripts (disabled)/` (with trailing slash). Ideal for lightweight `run_script()` launcher stubs. |
| `CURRENT_SCRIPT_DIRECTORY`| String | **Explicit Script Folder:** Points to the directory containing the currently running script (e.g. `.../Scripts/SGES/` or `.../Scripts (disabled)/CockpitNotes/` for subfolder add-ons, or `.../Scripts/` for root scripts). |
| `SCRIPT_SUBDIRECTORY` | String | **Relative Subfolder Path:** Contains the relative folder name with trailing slash (e.g. `"SGES/"` for subfolder scripts, or `""` for root scripts). |
| `SYSTEM_DIRECTORY` | String | **X-Plane Root:** Points to the main X-Plane installation directory (e.g. `.../X-Plane 12/`). |
| `PLUGIN_MAIN_DIRECTORY` | String | **FlyWithLua Root:** Points to `.../Resources/plugins/FlyWithLua/`. |

---

## 6. Developer Best Practices: Dos and Don'ts

### DO: Use `SYSTEM_DIRECTORY` for X-Plane Root Paths
**Do this:**
```lua
-- Clean, reliable across root and subfolders
local scenery_ini = io.open(SYSTEM_DIRECTORY .. "Custom Scenery/scenery_packs.ini", "r")
```
**Don't do this:**
```lua
-- FRAGILE! Hardcodes 4 directory levels up from Scripts/
-- Breaks immediately if your script is moved into a subfolder!
local scenery_ini = io.open(SCRIPT_DIRECTORY .. "../../../../Custom Scenery/scenery_packs.ini", "r")
```

### DO: Place Private Modules in a Nested Folder Under SkunkCrafts
When your addon includes `skunkcrafts_updater.cfg`, Rule 2 causes FlyWithLua to run **all** `.lua` files in that immediate subfolder.
* **Good Layout:**
  ```text
  Scripts/MyAircraftMod/
  |-- skunkcrafts_updater.cfg
  |-- MyAircraftMod.lua          <-- Auto-runs (Entry point)
  \-- modules/                   <-- Nested folder! (Safe from auto-run)
      |-- fuel_system.lua        <-- Loaded via require() or dofile()
      \-- navigation_math.lua    <-- Loaded via require() or dofile()
  ```
* **Dangerous Layout:**
  ```text
  Scripts/MyAircraftMod/
  |-- skunkcrafts_updater.cfg
  |-- MyAircraftMod.lua          <-- Auto-runs
  |-- fuel_system.lua            <-- Auto-runs independently at startup! (May crash if it needs setup)
  \-- navigation_math.lua        <-- Auto-runs independently at startup!
  ```

### DO: Use `ROOT_SCRIPT_DIRECTORY` to Check for Other Plugins
If your script wants to detect whether an optional utility (like an FPS counter or another script) is installed:
```lua
local other_script = io.open(ROOT_SCRIPT_DIRECTORY .. "fps_counter.lua", "r")
if other_script then
    io.close(other_script)
    -- Utility is present!
end
```

### DO: Use `run_script()` for Safe On-Demand Script Launching
If you want to launch a standalone or disabled script interactively (or from the Developer Console's **Run File** picker), prefer `run_script("Scripts (disabled)/MyDemo.lua")` over raw `dofile()`. `run_script()` shares FlyWithLua's per-session loaded-script registry (covering both root `Scripts/` and 1-level addon subfolders), prevents accidental double-loading of macros/commands/callbacks, logs to `Log.txt`, and reports any registered macros or commands right in the Developer Console (see Reference Manual Section 2.2.55).

### DO: Use Clean Relative Paths Inside Your Addon
With Option A active by default, you can simply write:
```lua
dofile(SCRIPT_DIRECTORY .. "modules/fuel_system.lua")
local bg_image = float_wnd_load_image(SCRIPT_DIRECTORY .. "textures/hud.png")
```
This code works identically whether your addon is installed inside a subfolder or directly in classic root `Scripts/`!

---

## 7. Setting Up Your Own SkunkCrafts Updater Depot (Reference Project)

If you want to publish and update your own FlyWithLua subfolder add-on with **SkunkCrafts Updater (v4.2.18+ / v4.2.23+)** without running a private web server, Apache/Nginx host, or FTP server, we maintain an official, copy-and-adapt reference repository on GitHub:

* **Reference Repository:** [https://github.com/slgoldberg/FlyWithLua-CockpitNotes](https://github.com/slgoldberg/FlyWithLua-CockpitNotes) (`CockpitNotes`, which is also bundled with FlyWithLua under `Scripts (disabled)/CockpitNotes/`)

It demonstrates a complete, free **GitHub Actions + GitHub Pages** publishing pipeline supporting both **Stable** and **Latest** update channels, automatic CRC32 manifest generation, protected user files (`oncelist`), and zero-rebuild channel promotion.

### The 3-Tier Publishing Pipeline

Your source code repository does not have to match the final installed folder layout -- a lightweight staging script prepares a clean per-channel payload, and `xpdepot.py` generates the public depot files on GitHub Pages (`gh-pages`):

```text
  LAYER 1: SOURCE REPOSITORY (Your GitHub Repo)
  |-- CockpitNotes.lua                     <-- Master Lua entry point (version constant)
  |-- notes/                               <-- Starter user files (protected via oncelist)
  |-- changelog.txt / readme.txt           <-- SCU Changelog & Readme tab files
  |-- deploy/                              <-- Staging configs, manifests & generator
  |   |-- channels/
  |   |   |-- release_config.txt           <-- Canonical Stable/Latest SCU 4.2.18+ config
  |   |   \-- beta_config.txt              <-- Canonical Stable/Latest SCU 4.2.18+ config
  |   |-- skunkcrafts_updater_oncelist.txt
  |   |-- skunkcrafts_updater_blacklist.txt
  |   |-- stage.sh                         <-- Local/CI staging & version-stamping runner
  |   \-- xpdepot.py                       <-- Manifest & CRC32 generator
  |-- .github/workflows/
  |   |-- scu_publish.yml                  <-- Manual publish (Latest / Stable / promote / both)
  |   \-- scu_beta2release.yml             <-- Zero-rebuild Latest -> Stable promotion
  \-- README.md
            |
            v  (./deploy/stage.sh <channel> --build-depot)
  LAYER 2: STAGING GROUND (Temporary Build Directory)
  build/staging/<channel>/CockpitNotes/
  |-- CockpitNotes.lua
  |-- notes/
  |-- changelog.txt / readme.txt
  |-- skunkcrafts_updater_config.txt       <-- Version-stamped generator config
  \-- skunkcrafts_updater_oncelist.txt
            |
            v  (deploy/xpdepot.py via GitHub Actions workflow_dispatch)
  LAYER 3: PUBLIC DEPOT (GitHub Pages / Fastly CDN on gh-pages)
  https://<username>.github.io/<repo>/depot/<channel>/CockpitNotes/
  |-- CockpitNotes.lua
  |-- notes/
  |-- changelog.txt / readme.txt
  |-- skunkcrafts_updater.cfg              <-- Client-facing manifest (ships in user ZIP)
  |-- skunkcrafts_updater_whitelist.txt    <-- File list + CRC32 (oncelist files get CRC -1)
  |-- skunkcrafts_updater_sizeslist.txt
  \-- skunkcrafts_updater_blacklist.txt
```

### Key SkunkCrafts Updater 4.2.18+ / 4.2.23+ Rules

1. **Canonical Two-Channel Config (`main_name|Stable` + `channel.Latest`):**
   Both `release_config.txt` and `beta_config.txt` always set `module|` to the canonical **Stable** (`depot/release`) URL, never point `module|` to `depot/beta`, never emit `channel.release|`, and declare the pre-release track as `channel.Latest|` (avoiding `channel.beta`, which collides with legacy `beta.cfg` files):
   ```ini
   zone|custom
   disabled|false
   module|https://<user>.github.io/<repo>/depot/release/MyAddon
   name|MyAddon
   version|1.0.0
   locked|false
   main_name|Stable
   channel.Latest|https://<user>.github.io/<repo>/depot/beta/MyAddon
   changelog|changelog.txt
   ```
   Because the channel declarations are identical in both depots, promoting **Latest** (`depot/beta`) to **Stable** (`depot/release`) is a pure wholesale directory copy on `gh-pages` with zero rebuilds or re-stamping.

2. **Explicit Manual Publishing (`workflow_dispatch`):**
   Pushing commits to `master` does **not** automatically overwrite live user depots. When you are ready to release, open the **Actions** tab on GitHub and trigger either:
   * **SkunkCrafts: Publish latest build...** (`scu_publish.yml`) -- publish `master` to `Latest`, `Stable`, promote `Latest->Stable` then publish `Latest`, or publish to both, with an optional GitHub Release and client `.zip`.
   * **SkunkCrafts: Copy "Latest" to "Stable"** (`scu_beta2release.yml`) -- promote your already-tested `Latest` depot (`depot/beta`) wholesale to `Stable` (`depot/release`).

3. **Server Config vs. Client Manifest:**
   In Staging (Layer 2), the template config is named `skunkcrafts_updater_config.txt` (version-stamped automatically from your Lua source). When `deploy/xpdepot.py` builds the Public Depot (Layer 3), it translates that into the client-facing `skunkcrafts_updater.cfg` along with the CRC32 whitelist and size tables.

4. **Protecting User Files via `oncelist.txt`:**
   Any starter file listed in `skunkcrafts_updater_oncelist.txt` (such as default notes, presets, or user `.ini` settings) gets a CRC of `-1` in `skunkcrafts_updater_whitelist.txt`. SkunkCrafts Updater installs it on first setup, then **never overwrites it** on later updates.

5. **Minimal Bootstrap Install (Optional):**
   Because SkunkCrafts Updater downloads everything listed in the remote whitelist, you can even distribute a tiny bootstrap folder containing only `Scripts/<MyAddon>/skunkcrafts_updater.cfg`. FlyWithLua treats a depth-1 folder with `skunkcrafts_updater.cfg` as a valid add-on bundle even before any `.lua` files exist, and the user's first SkunkCrafts update fills in the complete add-on.

### Quickstart: Adapting the Reference Template

1. **Fork or use the template:** Open [https://github.com/slgoldberg/FlyWithLua-CockpitNotes](https://github.com/slgoldberg/FlyWithLua-CockpitNotes) and click **Use this template** (or fork it).
2. **Enable GitHub Pages:** In your repository settings, go to **Settings -> Pages -> Build and deployment -> Source: Deploy from a branch (`gh-pages` / root)**.
3. **Point the channel configs to your repo:** Update `module|`, `channel.Latest|`, and `name|` in `deploy/channels/release_config.txt` and `deploy/channels/beta_config.txt`, and update `deploy/stage.sh` with your add-on's folder name and payload files.
4. **Publish from GitHub Actions (or test locally):**
   ```bash
   # Optional local dry-run: stage and generate depot manifests for both channels
   ./deploy/stage.sh all --build-depot

   # Package a clean client release zip locally
   ./deploy/stage.sh release --build-depot --package-zip
   ```
   When ready, push to `master` and run **SkunkCrafts: Publish latest build...** in the **Actions** tab.

---

## 8. Preference Configuration: Option A vs Option B

In `Resources/plugins/FlyWithLua/fwl_prefs.ini`, authors and advanced users can configure how `SCRIPT_DIRECTORY` behaves:

```ini
;SubfolderSetsScriptDirectory = 0 Option B: SCRIPT_DIRECTORY strictly points to Scripts/ root (use CURRENT_SCRIPT_DIRECTORY for subfolders)
;SubfolderSetsScriptDirectory = 1 Option A (default): SCRIPT_DIRECTORY dynamically points to the script's subfolder during execution
SubfolderSetsScriptDirectory = 1
```

* **Option A (`1`, Default):** `SCRIPT_DIRECTORY` dynamically points to the script's subfolder during loading and is captured by subfolder scripts. Existing legacy packages run out-of-the-box with zero code changes.
* **Option B (`0`, Legacy Fallback):** `SCRIPT_DIRECTORY` is kept static at root `Scripts/`. Authors must explicitly use `CURRENT_SCRIPT_DIRECTORY` to find their companion files.
