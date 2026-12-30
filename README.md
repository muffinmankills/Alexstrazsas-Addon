# Alexstrazsas-Addon

**World of Warcraft Retail · Version 1.0**

Track PvP matches, rating and MMR, teammates, opponents, and battleground objectives. Supports Solo Shuffle, Arenas, Rated Battlegrounds, Blitz, and Skirmishes.

## Download

| Choose one | What's included |
| --- | --- |
| **[Download addon](https://raw.githubusercontent.com/muffinmankills/Alexstrazsas-Addon/downloads/Alexstrazsas-Addon-1.0.zip)** | Recommended for most players. One folder ready for WoW. |
| **[Download addon + Windows helper](https://raw.githubusercontent.com/muffinmankills/Alexstrazsas-Addon/downloads/Alexstrazsas-Addon-1.0-Complete.zip)** | Same addon plus the optional Check-PvP tray app. |

## Install

1. Close WoW. Download one ZIP above and extract it.
2. Find the **Alexstrazsas-Addon** folder that contains **Alexstrazsas-Addon.toc**. With the helper bundle, open **Alexstrazsas-Addon 1.0** first.
3. Copy just **Alexstrazsas-Addon** into `World of Warcraft\_retail_\Interface\AddOns\`.
4. Start WoW, enable **Alexstrazsas-Addon** in the AddOns list at character selection, then type **/bg** in game.

**If the addon doesn't appear**, check that the file path ends exactly like this. An extra folder or a ZIP left in AddOns prevents WoW from finding it.

```text
_retail_\Interface\AddOns\Alexstrazsas-Addon\Alexstrazsas-Addon.toc
```

## Optional Windows helper

Keep **Alexstrazsas-Addon Helper.exe** in a permanent folder outside AddOns. Launch it to see a shield in the Windows notification area. Right-click a player in the addon and choose **Open CheckPvP**. The helper reads a small visual code in the upper-left corner of WoW to open the player page in your browser. Leave that corner visible. The addon works without the helper.

## Getting started

| Command | What it opens |
| --- | --- |
| `/bg` | PvP dashboard |
| `/bg settings` | Settings and themes |
| `/bg edit` | Move on-screen panels |
| `/bg setup` | Save or load a character setup |

**Updating?** Close WoW and replace the addon files. Leave your WTF folder untouched to keep your match history and settings. Back up any locally generated Profiles.lua and LocalArena.lua files first if you use profile sync.

[Read the full addon guide](Alexstrazsas-Addon/README.md)
