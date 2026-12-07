 <div align="center">

<table>
<tr>
<td align="center">

# 👑 ⚔️ GALLIONAIRE ⚔️ 👑

### The Ultimate Sortie Companion

![Version](https://img.shields.io/badge/Version-2.7.1-success?style=for-the-badge)
![Windower](https://img.shields.io/badge/Windower-4-blue?style=for-the-badge)
![FFXI](https://img.shields.io/badge/Final_Fantasy-XI-purple?style=for-the-badge)

[![Download Gallionaire](https://img.shields.io/badge/Download-Gallionaire_v2.7.1-2ea44f?style=for-the-badge&logo=github)](https://github.com/staticvoid0/Gallionaire/releases/download/2.7/Gallionaire.zip)

*Developed by Staticvoid*

</td>
</tr>
</table>

</div>

---

## 💡 Overview

**Gallionaire** is an all-in-one Sortie companion for Final Fantasy XI, designed to provide real-time information, party awareness, progression tracking, and quality-of-life improvements.

Spend less time monitoring the little things and more time focusing on your run.

---

## ✨ Features

### 💰 Gallimaufry Tracking

- Tracks total accumulated Gallimaufry.
- Tracks Gallimaufry earned during the current Sortie run.
- Records your highest Gallimaufry gain.

### 🚪 Automatic Door Opening

- Automatically opens closed doors without requiring the player to target them.
- Ignores doors that are already open.
- Can be toggled on or off.

### 👑 Party Awareness & Boss-Pull Indicator

- Dynamically changes the Gallionaire logo color based on the lowest HP of any living party member.
- Displays a green logo when all six party members are within 15 yalms and no living party member has low HP.
- Provides an immediate visual indication of party readiness.
- Detects and warns of dangerous yellow HP conditions near relevant enemies in Sectors C and G.

### ❤️ Emergency Auto-Cure

- Optional auto-curing functionality for **Paladin main jobs only**.
- Attempts to cure party members whose HP falls below 50%.
- Enforces a 15-second interval between cure attempts, regardless of whether the previous attempt succeeded.
- Automatically suspends auto-curing near detected magic-aggro enemies.
- Saves your auto-cure preference between sessions.

This feature is intended as an emergency safeguard against unexpected drops in party member HP, not as a replacement for a dedicated healer.

### 🧭 Sortie NPC Tracking

- Tracks important Sortie NPCs and displays their known locations.
- Provides descriptive room and location names rather than relying solely on map coordinates.
- Displays the distance to the nearest tracked NPC.
- Upstairs: Distance is always displayed for the nearest tracked NPC.
- Basement: Distance is displayed only for current sector or an NPC within 120 yalms if sector is unknown on account of inside load / reload.
- Distinguishes overlapping map coordinates using additional location data.

### ⚔️ Aminon TP Monitoring

- Tracks and displays Absorb-TP spells cast specifically on Aminon.
- Tracks Aminon's TP through the dedicated TP readout.
- Provides notifications for potentially problematic conditions, including:
  - Party members engaged with Aminon, excluding Monk main jobs.
  - Failed Absorb-TP spells, potentially indicating missing Frazzle III or Dark Threnody II.
  - The tank taking damage.
  - Other unexpected combat conditions.

### ⏳ Plate Timers

- Tracks and displays the Ruspix Plate timer.
- Tracks and displays the Shiny Plate timer.
- Supports manual timer synchronization when necessary.

---

## 🎨 Gallionaire Logo — Color Definitions

The Gallionaire logo acts as a real-time visual indicator of party health and readiness.

| Logo Color | Status | Description |
| :--- | :--- | :--- |
| 🔴 **Red** | Critical | Any living party member below 25% HP. |
| 🟠 **Orange** | Danger | Any living party member at 25–49% HP. |
| 🟡 **Yellow** | Caution | Any living party member at 50–74% HP. |
| 🟢 **Green** | Ready | All six party members within 15 yalms, with no low HP. |
| 🔵 **Blue** | Standby | Party not gathered, zoning, or not actively polling. |

HP warning colors reflect the lowest HP of any living party member.

> **Green means your party is gathered and ready for the next pull.**

---

## ⚙️ Installation

1. [Download the latest version of Gallionaire.](https://github.com/staticvoid0/Gallionaire/releases/download/2.7/Gallionaire.zip)
2. Extract the Gallionaire folder into your Windower addons directory.
3. Ensure that the folder is named `Gallionaire`.

Your directory structure should look like this:

```text
Windower4/
└── addons/
    └── Gallionaire/
        └── Gallionaire.lua
```

Load the addon using the following in-game command:

```lua
//lua load Gallionaire
```

---

## 🧭 Commands

All commands use the `//ga` prefix.

| Command | Alias | Description |
| :--- | :--- | :--- |
| `//ga reset` | — | Reset the current instance Gallimaufry counter to zero. |
| `//ga togglesound` | `//ga ts` | Toggle sound effects. Enabled by default. |
| `//ga reload` | `//ga r` | Reload the addon. |
| `//ga show` | — | Show the Gallionaire display. |
| `//ga hide` | — | Hide the Gallionaire display. |
| `//ga tp` | — | Toggle visibility of the Aminon Absorb-TP readout. |
| `//ga tpreset` | — | Reset the Aminon Absorb-TP readout data. |
| `//ga autocure` | — | Toggle emergency auto-curing for PLD main jobs and save your preference. |
| `//ga auto on` | — | Enable automatic door opening. |
| `//ga auto off` | — | Disable automatic door opening. |
| `//ga setruspix <seconds>` | — | Manually synchronize the Ruspix Plate timer. |
| `//ga pickup` | — | Manually start the Shiny Plate timer. |
| `//ga resettimer` | — | Manually clear the Shiny Plate timer. |
| `//ga help` | — | Display command information in the in-game chat log. |

### Ruspix Plate Synchronization

Upon entering Sortie, the game provides the amount of time accumulated on your Ruspix Plate in seconds.

If your Gallionaire timer needs to be synchronized, enter that value using:

```lua
//ga setruspix 3600
```

Replace `3600` with the number of seconds provided by the game.

---

## 📋 Changelog

### 👑 Version 2.7.1

#### New Features

- Added a real-time distance indicator for the nearest tracked NPC.
  - Always displayed upstairs.
  - Displayed sector specific while downstairs.
- Added yellow HP detection and warning notifications for dangerous conditions in Sectors C and G.
- Added dynamic Gallionaire logo colors based on the lowest HP of any living party member.
- Added optional emergency auto-curing for Paladin main jobs.
  - Triggers when a party member falls below 50% HP.
  - Enforces a 15-second interval between attempts.
  - Automatically suspends near detected magic-aggro enemies.
- Added the `//ga autocure` command with persistent preference saving.

#### Bug Fixes

- Fixed an issue where the Sector F Bitzer was incorrectly identified as being in the southeast corner of the boss room when it was actually in the northwest corner of the off-path room.
- Resolved the shared map coordinate ambiguity between the Vampire Room and Elemental Room.
  - Sector G NPCs are now correctly associated with the Vampire Room.
  - The potential Porxie location is correctly associated with the Elemental Room.

#### Improvements

- Reworked the Ruspix Plate timer update logic.
- Updated in-game help text and command descriptions.
- Improved overall NPC location accuracy.

---

## 🐛 Known Issues

No known issues at this time. 🙂

If you encounter an issue or have a feature suggestion, please report it through the [GitHub Issues](https://github.com/staticvoid0/Gallionaire/issues) page.

---

<div align="center">

### 👑 Gallionaire 👑

**Built for Sortie. Built for efficiency.**

Developed and maintained by **Staticvoid**

[![GitHub](https://img.shields.io/badge/GitHub-Staticvoid-black?style=for-the-badge&logo=github)](https://github.com/staticvoid0)

*Happy Gallimaufry hunting!*

</div>
