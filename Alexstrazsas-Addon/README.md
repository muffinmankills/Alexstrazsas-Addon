# Alexstrazsas-Addon 1.0

## Character setups

1. On your main, open **/bg setup** and click **Save setup** outside combat. One setup is stored per character and active specialization.
2. Log out normally, then sign into an alt on the same WoW account. Choose its specialization first.
3. Open **/bg setup**. Check **Copy from**, click **Select all** for all compatible categories or choose individual ones, then click **Load setup**. Wait for WoW to finish talent changes. Loading can replace occupied slots and bindings.
4. If needed, use **Undo last load** on the destination character and spec before loading again. Each load replaces that backup. New macros, talent builds and layouts are retained.

Save again on the source character after updating. Older setups can mix up combat and Housing shortcuts, so the addon skips those old keybinds on clients that separate them. Use unique macro names. Check chat for skipped slot numbers. Clear Mount Journal filters before loading to include all collected mounts available on the destination character.

**Character settings** includes Blizzard's personal resource display. Loading copies the source character's saved choice. Undo restores the previous choice. Save again on the source character if the old setup lacks this setting.

**Copy talents** and **Copy PvP talents** start off. Enable them before loading on the same specialization. Regular builds require at least the source level. WoW can switch action bars when loading a build. The addon reuses a matching build or requests a new one, then waits for confirmation before placing actions. If confirmation times out, check WoW's Talents window. PvP copying attempts unlocked selections and leaves empty source slots alone. Check any warnings, especially after switching builds or undoing a load.

The setup includes standard and stance action slots, readable macros, listed keybinds, the active WoW Edit Mode layout, writable character-specific console settings and this addon's timer profile. Existing account settings are shared. Changed keybinds are saved on the destination character. **Clear extra slots** is off by default and only applies to the same class. Conflicting macro names, unavailable spells and unsupported actions are skipped. Check the status after loading.

If a talent code is available, click **Select code**, press Ctrl+C and use Import in the WoW Talents window. The addon cannot teach abilities, switch class, transfer gear, copy other addons' private settings or restore every client preference. Vehicle and override bars are excluded. Saved setups contain macro text. Keep your SavedVariables file private. Match history exports and release ZIPs do not include these setups.

Open **/bg players** and select **Teammates** or **Opponents**. Wins, losses and win rate are yours. Damage, healing, killing blows (KB), deaths and objectives are the other player's averages. Choose an objective to compare like stats, click a column to sort, or hover a row for sample counts. A recorded zero counts. Missing values are skipped. Draws count toward games played. Solo Shuffle shows confirmed rounds because the scoreboard combines both teams across the lobby.

Open **/bg settings** for **What's new**. Hover over paused modules and gray controls for help. Open a module to preview its appearance or use its test controls. **Defaults** followed by **Reset now?** restores that module's preferences and position while keeping its on/off state. For timers this affects only the selected profile. Go back to cancel.

Two optional switches in **UI Tweaks** start off. **Auto-confirm purchases** accepts the regular currency or token prompt when you buy something. **Skip mail refund warning** accepts loss of refund eligibility for mail attachments. You still press Send. Hold **Alt** while the prompt opens to review it manually. Combat, high-cost warnings and special purchase warnings keep their normal confirmations.

Open **/bg → Settings → UI Tweaks** and click the gear. **Hide all quests** hides quest and profession sections under All Objectives without changing the watch list. It starts off and applies outside combat. Turn it off to restore those sections.

Under **Show action bars on hover**, turn on any of Blizzard's Action Bars 1–8 to make it transparent until you hover over it. The bars stay clickable and keybinds still work. Both Blizzard Edit Mode and **/bg edit** reveal them for positioning. All eight switches start off. Enable the bars in WoW first.

**Loot alerts** has its own switch. Choose **Preview and move** and drag any sample or live reward to place the stack. Right-click to close the preview or dismiss one live reward. Use **Reset position** to return to the left side. Switch off loot alerts to use Blizzard alerts.

This release candidate targets WoW Retail 12.1.7. See [Install](#install) for upgrade instructions. Open the addon with **/bg** or **/alexstrazsas**.

The overview uses a green crest for Strategist, bronze-orange for Legend and purple for Gladiator. A title requires verified personal completion. Check the rank text to distinguish Gladiator from Elite.

## Settings

Kitty Pop displays a portrait behind the rating graph. Switch themes to hide it.

Choose **Edit mode** in Settings or type **/bg edit** outside instances and combat. Drag panels, roster headers, loot alerts and **Drop flag** to move them. Positions save when you release the mouse. Right-click **Drop flag** in Edit mode to reset its position. Use **Grid** to align panels. **Timers**, **Flag timers** and **Orb timers** switch objective previews. Preview buttons cannot send chat or drop a flag.

TopTarget follows the selected living player's visible nameplate. Edit mode and arenas use the same configured marker size, independent of nameplate zoom. Clear your target to hide it. Adjust offsets in TopTarget settings. **Done** returns to Settings. **Esc** or **/bg edit** closes the preview. Combat and instance entry end the session. Protected roster frames may wait for combat to finish.

Click an open dropdown again to close it. In Players, classes and specs use class colors. Shared spec names show the class in parentheses.

In **/bg settings → Addon window**, choose Classic, Kitty Pop, Alliance, Horde, Graphite or Weed. Classic shows an icy arena beneath the aurora. Alliance shows a blue and gold harbor fortress. Horde shows a red canyon stronghold. Graphite pairs charcoal panels and a gray heart on Home with a portrait and U.S. flag behind the rating graph. Kitty Pop adds a pixel cat to Home. Weed pairs a neon cannabis leaf on Home and a misty green rating graph with lime CR and violet MMR lines. Choose a theme first, then customize the background and accent independently. Selecting a theme again resets both colors. Use **Reset color** to restore just the background.

Use the six buttons at the top to change brackets. The dropdown beside them switches pages, including Overview and Players. The window starts solid. Use **Settings → Addon window → Transparency** to see through it.

With **Follow the Flag** enabled, click **Drop flag** at its saved position in Warsong Gulch, Twin Peaks or Eye of the Storm. The button stays visible throughout the match, even when you have no flag. Toggle it under **Settings → Follow the Flag → Drop flag button**. Changes during combat take effect after combat.

Click a module's name or gear to configure it. Use its switch to turn it on or off. A bright accent marks active tools.

In **Settings → Battleground Enemies**, use **Test** outside an instance to preview both panels. **Row spacing** adjusts the gap between players from 0 to 10 pixels. **Class color opacity** changes the strength of the health bars without fading text or icons. **Frame opacity** affects the entire panel. The defaults are 2 pixels, 78% and 100% respectively.

## Bug log

Open **Settings > Performance dashboard** to see the five most recent incidents. Automatic tracking starts on. The addon keeps up to 40 recent groups and notes locally across normal reloads and clean exits. A crash can lose entries made since the last save. The tracker covers the main addon handlers and selected module callbacks. It cannot catch every error, startup failure or visual glitch.

- **/bg bug Enemy HP stopped updating** saves a timestamped note. Use **/bg bug** alone to mark the time. Notes are included in the report. Avoid private information and stay within 160 bytes.
- **/bg bugs** opens the full selected report. Press Ctrl+C, review it, then paste it into Codex with the map, bracket and steps to reproduce. No automatic uploads.
- **/bg bugs off** pauses automatic collection. **/bg bugs on** resumes it. Manual notes still work while paused.
- **/bg bugs clear** explains how to confirm deletion. Clearing the log leaves match history and the separate debug trace untouched.

Automatic records contain the handler, recognized addon file and line when available, error category, version, first and last times, and repeat count. Raw error text is excluded.

Use **Settings → Battleground objectives → Test timers** outside instances. Right-click the preview to dismiss it. The module pauses if standalone Capping is loaded. This addon has its own implementation and does not bundle Capping.

Blitz Arathi Basin and Deepwind Gorge use a 30-second capture and 45 seconds of scoring. The reopening estimate includes a five-second reset allowance unless WoW supplies a direct timer. A leading ~ marks an estimate. Normal Eye of the Storm uses live data only for capture timing. Reported match scores, objectives and timers can be missing or restricted.

**Minecarts and crystal** shows Silvershard and Deephaul cart owners from the map icons. The right-hand time estimates arrival at the depot. A white marker shows nearby capture progress when available. After matching a cart to the slider, Alliance is on the left and Horde on the right. A grey bar means orientation is unknown. Nearby cart means the exact cart is uncertain. The short countdown estimates the next boundary from recent, consistent ticks. It clears when readings stall or reverse. Test timers includes a simulated Lava example.

Deephaul shows the score difference and falls back to Alliance / Horde totals when individual ownership is unavailable. A delivery can change the score abruptly, so it does not project a finish time. Cart and crystal respawn estimates require a matching score jump and observed objective change. Deephaul arrival estimates use [community route timings](https://us.forums.blizzard.com/en/wow/t/how-to-guide-deephaul-ravine/2300702/19) of 140 seconds initially and 160 on later trips. These are approximate and need live verification.

Rotating brawls and epic BGs use readable map timers and supported timed announcements. Only the solo BG brawl uses Blitz rules. Special modes skip standard base recommendations. Map objectives, scoring and resurrection data vary by mode, so some rows may be absent.

Left-drag INC or a timer row outside combat to move the panel. The position is saved. Use **Settings → Battleground objectives → Lock timer** for click-through rows. Test timers lets you reposition the panel outside instances even when locked.

Capture bars drain toward zero. Set the warning threshold to zero to disable warnings. The optional sound uses WoW's built-in raid warning. The profile button switches between account and character preferences. The master module switch remains account-wide. Reset this profile changes timer settings only.

**Settings → Battleground objectives** controls the HUD. Left-click a location beside INC to run a single instance chat macro, such as `/i Incoming at Blacksmith!`. No Enter key is required. Each click requests a message, subject to WoW chat limits. Button changes during combat apply when combat ends.

Silvershard estimates arrival from observed cart starts. Top, Mid and Lava keep their names after a switch. Long appears once the cart is observed on a diversion. Tracking means the start or movement is uncertain, the estimate has expired or the mode is unsupported. Times use community measurements from [Trigzy SSM Timers](https://www.curseforge.com/wow/addons/trigzy-ssm-timers) and [Blitz Toolkit](https://www.curseforge.com/wow/addons/blitz-toolkit). Center calls the central cart spawn. Deephaul Top and Bottom refer to the destination depots. For a one-press alternative during chat restrictions, create a personal WoW macro such as `/i Incoming at Lava cart!` and drag it to your action bar.

Capture bars start on observed assaults or claims. The wave timer uses the local spirit healer countdown. Temple shows active orb carriers.

### Win conditions

Enable **Settings → Battleground objectives → Win conditions**. This uses the previous Bases needed switch. Projected score and Tap deadline have separate controls. Test timers includes a simulated Gilneas scenario. The first score is your assigned team's. The forecast assumes current attacks succeed and everyone else holds. Same-tick finishes are too close to call.

On Gilneas and non-rotating Arathi Basin and Deepwind Gorge, the planner waits for two matching score changes. With every base held, the deadline is the estimated time to **finish tapping** an enemy base, including a one-second polling allowance. Allow extra time to travel and cast. Multiple taps must land together. The enemy stops scoring on those bases at the tap. Then hold is the estimated duration after capture if you tap now. Holding the split, uninterrupted, is essential. If the deadline is unavailable, Bases needed assumes an immediate split with every other base held by the opponent.

In rotating Blitz, After locks end estimates how many points you will still need once observed scoring windows close. Next cycle models all five bases locking together and shows how many your team would need to finish first within 22 full scoring ticks. It is a scenario, not a prediction of the next rotation. Missing locks, unreliable scores, special scoring modes and flag, cart or orb objectives can prevent tactical advice. Existing score and objective timers remain independent.

Blitz scoring references include [Gilneas](https://pvplens.com/guides/season-2-blitz-gilneas) and [Arathi Basin and Deepwind Gorge](https://pvplens.com/guides/season-2-blitz-arathi-deepwind). Announcement and damage tooltip parsing use English. Some localized objective names and timers come directly from map data.

**Settings → Battleground Enemies → Sort by role** places healers first, then tanks, then DPS and unknown roles. Disable it for alphabetical order. Carrier icons match the row height. Stack counts and extra damage taken appear when readable. **Follow the Flag → Carrier health** adds health to the distance display. **Settings → Performance dashboard** provides an on-demand snapshot without enabling profiling.

Follow the Flag shows carrier status beside the flag icons in Warsong Gulch and Twin Peaks. BGE shows player levels only below the level cap.

BGE includes independent controls for numeric target counts, combat indicators, levels, raid markers and cast bars. A gold bar along the bottom shows cast or channel progress. Click **Health text** to cycle current, percent and missing health. Live data depends on visible units and what WoW exposes.

Outside instances and combat, open Battleground Enemies settings and click **Test**. Close the addon and drag the sample team headers to position them. Click **Stop test** or right-click a header to hide the sample teams. Entering any instance ends the test.

Battleground Enemies uses the class icon until it can verify the enemy specialization. A visible spec label can be display-only. The addon also checks player-specific score data, opponent slots and available inspection results for a matching icon.

Use **+** and **−** to zoom and the arrows to browse matches. Click a point to open its scoreboard. Click the game count to restore all filtered games.

Open with **/bg** or **/alexstrazsas**. Use **/alexstrazsas settings** to search the eight built-in modules. If the current season cannot be read, choose **All time** or a specific saved season. Performance separates personal and arena team MMR averages and uses only known values from finished matches.

Diagnostics start disabled. Use **/bg debug limit 128** (16–256, default 48), then **/bg debug on**. The setting and recent entries survive normal UI reloads and clean exits. A crash can lose unsaved events. After reproducing a problem, allow 15 seconds for scoreboard retries and wait for combat to end. Run **/bg debug report** and press Ctrl+C to copy the selected text. If needed use Ctrl+A first. Esc closes the window. Paste the report in Codex with the map, mode, approximate time and what you expected and saw. Review it before sharing. Never send account files or credentials.

**/bg debug** prints recent entries. **/bg debug clear** empties the log without changing the switch. **/bg debug off** disables and clears it. Lowering the limit drops the oldest entries. Error and warning counts cover retained events only. Separate history checks cover all saved matches. Repeated events, missing data and timing corrections can be normal. No raw errors, character names or chat are logged.

Open Settings → Battleground Enemies → Show BGE in. Choose Blitz, Rated BGs (10v10), Normal BGs, Epic BGs and PvP Brawls independently. All start enabled. BGE stays off in arenas, including Solo Shuffle and skirmishes. Disabling a mode hides the built-in roster and restores Blizzard group frames for that mode. Changes during combat take effect after combat ends. Match recording and the MMR overlay are independent.

Drag either team header outside combat. Right-click a live header to lock or unlock both panels. Spec icons and labels refresh together from the scoreboard, your active spec or available friendly inspection data. A class icon is the fallback.

Target squares appear above battleground rows by default. Each square uses the class color of one player targeting that row, including you. Enemy targeting is shown on ally rows when available. These indicators reflect known targets, not damage or casts. Turn them off under Settings → Battleground Enemies → Target squares.

Dim rows can be out of range or show the last known reading in this instance. A dash means no usable reading. A percentage appears when only relative health is available. Direct readings take priority over indirect readings. An indirect zero from another player's target cannot mark someone dead.

Settings → Battleground Enemies includes these options.

- **Respawn estimates** uses your live spirit healer wave when available. Estimates use 16 seconds in rated Blitz except Deephaul Ravine, and 26 seconds in Deephaul and regular or rated BGs. Brawls and epic BGs skip these guesses. A faded ~100% means a predicted resurrection without a live reading. Real readings override estimates.
- **Range fading** uses visibility, checked ally range and available distance information. Unknown distance alone does not trigger the fade.
- **Heals and shields** shows incoming healing in green and shields as a textured blue extension of the health bar. A glow on the right marks absorption beyond maximum health when reported.
- **Carrier icons** marks flag, orb and crystal carriers using available objective unit slots and selected English battleground announcements. These require a recognizable player and supported map.

In Battleground Enemies settings, **Active crowd control** shows up to three icons beside each player. They match the class or spec icon size and count down independently when WoW supplies timing. Test mode loops sample stun and fear countdowns.

Open **Settings** and type a module or option in **Search settings** beside Modules. Try “BGE stun”, “cursor size” or “queue timer”. Click a result or press Enter for the first match. Escape clears the search.

Previewing the battleground roster leaves your live toggle unchanged. Missing scoreboard rows are retried automatically. Outside combat, a short grace period prevents flickering during temporary data gaps.

Open /bg settings and select the Battleground Enemies gear. Use Test outside instances, drag either heading, then right-click a heading to close. If BattlegroundEnemiesFixed is running, choose Use built-in frames on this character and type /reload to switch. You can reverse this in WoW's AddOns menu.

Allies appear on the left and battleground enemies on the right. Left-click a live row to target that player. The gold stripe marks your target. Enable enemy nameplates for better coverage. Narrow rows use smaller HP numbers. Combat locks the roster order and click bindings until combat ends. Player names, health and power depend on data available to WoW addons.

In battlegrounds, Allies replaces Blizzard group frames once the roster covers your group. Turn Allies off to restore the default frames. Protected changes wait for combat to end.

Open /bg settings and select the TopTarget gear. If standalone TopTarget is loaded, use the character-specific disable button and /reload. Enable enemy nameplates. Configure Target and Focus separately for arenas, battlegrounds and world PvP.

White means zero teammates, yellow means at least one, and red means the priority threshold was reached (default 2). Counts exclude you. E marks incomplete information. Combat % uses all teammates targeting that enemy as the denominator. Enable Show count or use Position counter, drag with the left button, then right-click to end the preview. Lock position makes counters click-through.

At level 90, hover a secondary stat on your character sheet for true rating, lost rating and progress through the current tier. Red means additional points are subject to diminishing returns. The overall loss percentage includes all tiers. Open the True Stat Values gear under Settings > Modules to check all seven ratings. Click Refresh after changing gear.

Open the Cursor Ring gear under Settings > Modules. The center dot and rim use your class color by default. Turn Class color off for the addon accent. Cast sweep draws a thinner clockwise arc inside the rim during casts and channels. Instant GCD includes the global cooldown triggered by instant abilities when Cast sweep is enabled.

Open Settings > Modules. Use each switch to turn a tool on or off and the adjacent gear to edit just that tool. You can configure disabled tools. Each built-in tool waits while its standalone counterpart is loaded. Disable the corresponding original in WoW's AddOns list and reload to switch.

In Follow the Flag settings, Class colors and Role icons independently control the carrier name and role badge. Both default to on. Unknown classes use white text and unknown roles have no badge. Clean layout hides both.

Stat tooltips estimate level 90 rating after diminishing returns. An unequipped item's value assumes an addition, without subtracting replaced gear. The cursor uses the addon accent or class color and shows progress when cast timing is readable.

In Warsong Gulch and Twin Peaks the default flag display shows short carrier names and yards on red or green status labels. ON CAP uses a five-yard estimate around the stand. Clean layout hides names and backgrounds, shows ON CAP within 10 m, FAR above 350 m and meters in between. Both layouts show FAR while awaiting pickup coordinates and DROPPED until pickup, return or reset. Flag state detection uses English battleground messages.

The compact chart starts with the most recently played character and spec in your selection. Click the name above the graph to cycle without filtering Recent Matches. Choose Expand to compare all selected series.

Open Blitz Overview with the minimap button or `/bg`. Keep the installation folder named `Alexstrazsas-Addon` so existing history, settings and companion data continue to load.

Type `/bg hud` to toggle the on-screen tracker. It starts off. Open `/bg settings` and click the gear beside **MMR overlay** to choose brackets, queue timers and styling. The gear on the tracker opens the same page. Highlighted brackets are enabled. All overlay rows hide automatically inside instances and return outside.

Drag the overlay by any rating or queue row. Hover over the text to reveal two icons above the top-right corner. The gear opens Settings and the padlock locks or unlocks the overlay. While locked, only the visible icons catch clicks. The position and lock state are saved across sessions.

Under **Overlay style**, each font name previews its typeface. Choose separate colors for text, gains and losses. The sample ratings preview updates even when the tracker is hidden. Turn on **Text only** for a transparent background with no edge line. Size, scale, row gap, backdrop opacity, edge line, outline and shadow are independent of the addon window.

The tracker shows the last recorded before and after values and signed change for this character this season. Shuffle and Blitz use the active specialization and can show personal MMR or rating. Team brackets show personal rating. A dash means no matching data. The overlay stays on real matches while you browse sample data.

Queue rows show elapsed time and WoW's estimated total wait for each active queue. These are not countdowns. Estimates can change or be unavailable. Hide all rating rows to show only queues.

With Alexstrazsas-Addon Helper running, right-click a player in Players or on the scoreboard and choose Open CheckPvP. Keep the upper left corner of the game visible for the brief profile code.

Left-click a player on a scoreboard or in Players to see saved matches across all brackets and seasons. Games against them appear first when available. Games together, Shuffle lobbies and unknown teams have separate lists. Win rate uses completed wins and losses only. Click a match for its scoreboard and Back to return. Full profile opens optional achievements and sync. Shift-click a player to copy the Check-PvP link with Ctrl+C.

Achievements come from your own account, a matching inspectable target or group member outside combat, or a Battle.net snapshot. For a snapshot, click Sync now with the updated Windows tray helper running. Enter your Battle.net developer client credentials in its setup window on first use. Right-click the shield for status. After a success message, type /reload and reopen the profile. Account-wide awards may appear. A saved rating alone never counts as an earned achievement.

Search matches saved player names. Season, last season, records and expansion badges reflect saved games only. Shuffle counts rounds. Shuffle and Blitz split by specialization. The Alts table is limited to your saved characters when viewing your own profile. Check-PvP selects a link for Ctrl+C. Optional sync uses the separate Battle.net companion. No network requests are made by the addon.

In rated 2v2 and 3v3, Team MMR is the matchmaking rating of your assigned side when personal MMR is unavailable. Open a scoreboard to compare both teams. Team readings never count as personal MMR changes.

Seasonal win counters use recorded achievement criteria. Old full counters remain hidden until WoW verifies them for that character. Lower counts, including zero, replace outdated values.

In **/bg settings**, click **Pick color** or the swatch to preview an accent in the WoW color picker. Cancel restores the previous shade. **Default** restores electric blue. Your choice is shared across characters.

Click the house beside the bracket selector to return to Overview. Home keeps your character selection and period, clears temporary filters and restores both rating lines. Drag the window from a blank part of the header. The accent bar shows progress from the current rank threshold to the next one. Elite shows a full bar. Open Players from the view menu for opponent history.

Focus one character and spec to see progress toward the next Midnight CR threshold and the latest game’s rating changes. Use Changes in the chart to plot each game's recorded CR and MMR changes around zero. Ratings restores the regular view. Click an end label to open that game's scoreboard.

In sample mode, exit the demo before managing real backups or deleting history. The addon continues recording real matches in the background. Grouped map views summarize results across brackets. Choose a single bracket to see its rating averages.

## Dragonqueen update

- The rank beside each character follows the latest CR in the selection. A matching tier from the final scoreboard takes priority. Otherwise the addon estimates the rank using Midnight thresholds. Old seasons and promotion or demotion grace periods can differ.
- Midnight seasons 1 and 2 use Blizzard achievement progress across all specs and filters for each character. Legend requires 100 Elite Shuffle round wins, Strategist requires 25 Elite Blitz wins and Gladiator requires 50 Elite 3v3 wins. Earned titles replace the displayed rank badge. Hover for the underlying rank. Log in on each character to refresh their saved progress. A dash means no confirmed count is available. GL2 exports include matches only.
- Maps offers the selected bracket, All Arenas (including skirmishes) and All Battlegrounds (Blitz and RBG). Click a map to see its matches. Switching groups clears the map, spec and team size filters. A Shuffle lobby counts once.
- Click Damage, Healing or another scoreboard heading for descending order. Click again to reverse. Click the direction button to return to the original order. Missing values stay last.
- Crossed swords represent assaults, shields represent defenses, flags represent captures and curved arrows represent returns. Hover for the exact stat and count. Click an icon to sort by that objective. Unknown objectives use a flag. The icon mapping uses English stat names.

A Retail World of Warcraft PvP journal for Midnight 12.1.7 (interface 120107). The local executable reported 12.1.7.71586. The addon uses Blizzard frames, Lua and original TGA artwork. No addon libraries or companion process are required.

## Install

When upgrading, exit WoW and back up your existing addon folder and account SavedVariables first. Keep your existing LocalArena.lua and Profiles.lua if you use local companion data. The ZIP contains empty versions of those files.

**Upgrading from the previous folder name** — Exit WoW first. Keep a backup of the previous addon folder and its SavedVariables files outside AddOns. For each account, copy the old SavedVariables file to `Alexstrazsas-Addon.lua` in the same SavedVariables directory. In the copy, change only the database name before the first equals sign to `AlexstrazsasAddonDB`. Never overwrite existing progress in a new file. Move the old addon folder outside AddOns so both copies cannot run. Retain your own Profiles.lua and LocalArena.lua if you use the optional helper.

1. Exit WoW and extract the release ZIP directly into `C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns`.
2. Verify the file path ends in **AddOns\Alexstrazsas-Addon\Alexstrazsas-Addon.toc** with only one Alexstrazsas-Addon folder. For a source checkout, copy the inner Alexstrazsas-Addon directory.
3. Enable Alexstrazsas-Addon at character selection and log in. Enter **/bg sample** to explore all six brackets. Use Exit sample data to return to your history. The sample set is generated in memory. Actual matches continue recording in either mode.

| Command | Action |
| --- | --- |
| /bg or /alexstrazsas | Toggle the window |
| /bg stats | Overview |
| /bg history | Match history |
| /bg players | Player directory |
| /bg comps or /bg maps | Composition or map statistics |
| /bg settings | Minimap, scale, backups and data controls |
| /bg sample | Toggle sample mode |

Use /alexstrazsas with the same arguments if another addon owns /bg. Drag the title bar or minimap badge to reposition them.

## Window size

Choose **Slim** or **Wide** under **/bg settings**. The blue handle midway down the right edge changes width. The handle at the bottom center changes height. The bottom-right grip changes both. Use the mouse wheel over the addon to reach stacked panels. The header stays in place. Window scale adjusts text and controls separately. Reset restores the original size and position. Saved dimensions use WoW UI units and are limited by the available screen space.

## Reading the addon

- Pick a name under **All characters** to see only that character’s stats. Choose **All characters** to clear the selection. Brackets are always independent. Week and Month cover rolling 7 and 30 day periods. Session begins when the addon loads. Dates are inclusive local YYYY-MM-DD. Press Enter to apply search and date fields.
- Each rating row shows CR and MMR for one character, separated by spec in Shuffle and Blitz. Click the row to isolate it. The results card summarizes wins, losses, draws and win rate for the entire selection. The lighter chart line shows MMR when both measures are enabled. Hover a legend entry for peak and net figures. Click it to isolate the character and spec. Click a plotted match for its scoreboard. The graph uses groups of six series and samples dense history to keep frame counts bounded. Use filters or history to reach omitted points.
- Stats opens averages, streaks and spec breakdowns. Win percentage is wins divided by all known results, including draws. Draws break both streaks. Totals and streaks follow chronological order across the current selection. Select one character or season for individual records. Rating changes are summed over known deltas only. Rating values reflect logged games and may lag the live ladder.
- Date filters apply to list pages and clear when returning to Overview. In Players, class and spec filters count only matching encounters. Profiles show all seasons for the selected characters and bracket.
- Click a recent match to open its scoreboard or choose Full history for the complete list. History and Maps have clickable sort headings. Hover scoreboard rows for exact values and objective details. Battlegrounds show the side assigned for each match. Arenas keep A and B. Click another player for their matches in this bracket across all seasons. The directory uses GUIDs when exposed and the reported name otherwise. Identical unqualified names may be ambiguous. A player with both anonymous and identified appearances can have separate entries.
- Solo Shuffle is counted by lobby. More than three wins in a confirmed six-round lobby counts as a win, three as a draw. The separate round rate uses known totals. Per-player and lineup records use confirmed rounds only. A lobby's rating change is never assigned to individual rounds. Compositions omit your own character. Use the minimum sample menu and sort by win percentage to compare frequent lineups. Long team lists are in row tooltips.
- Choose a bracket and a view from the two header dropdowns. CR and MMR start enabled. Turning off the last measure switches to the other.
- Choose 10, 30 or All to zoom the graph per series without changing totals. By game aligns each series at its latest match. By time preserves elapsed time. A single match shows Before and After when starting ratings are available.
- In a single series, red shows CR and your accent color shows MMR. Peak includes known pre-match and post-match ratings in the graph window. Net sums known changes. White centers mark plotted highs and the latest reading. Hover points for both ratings or click for the scoreboard.
- Maps use the game's own loading-screen artwork. The catalog covers the nine rated battlegrounds and arena venues across rotations. Unplayed maps show 0/0 and 0% and are excluded from rankings. Previously recorded maps outside the catalog are retained. Unknown artwork uses a flag.

## Data and recovery

The account-wide file is **_retail_\WTF\Account\<account>\SavedVariables\Alexstrazsas-Addon.lua**. WoW writes it on clean logout or UI reload. For a complete external backup, exit WoW and copy that file somewhere safe. To restore the entire database, exit WoW before replacing it.

Settings → Export creates a GL2 Base64/CBOR string containing history, including player names and GUIDs. Copy it with Ctrl+C and keep it private. Paste and choose Import to merge by match ID. Only import trusted exports. Text import is limited to 16 million characters and the client may impose smaller clipboard limits. Use the file method for large histories. Replacing an existing local backup requires confirmation. Restore merges it. Deleting history takes two clicks and preserves that snapshot. Exit sample mode to access these controls.

Schema 3 can recover a missing match list from legacy history. Startup validates known fields and refuses newer schema versions. When IDs collide it favors a result, completion and roster detail. It keeps the other raw record and malformed rows in the SavedVariables quarantine table. Settings shows its count. Only the full file backup includes quarantine. A pending record is retained on reload. A crash before WoW saves, a disconnect before match completion or leaving before the scoreboard becomes readable can cause partial or missing history.

## Capture limits and verification

The collector uses the [12.1.7 PvP API definitions](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua), [Blizzard result code](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_PVPMatch/PVPMatchResults.lua), [scoreboard utility](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_PVPMatch/PVPMatchUtil.lua) and [encoding definitions](https://github.com/Gethe/wow-ui-source/blob/12.1.7/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncodingUtilDocumentation.lua). These are mirrored patch sources. Every API and event has not been verified against a running 71586 client.

- During active PvP, scoreboard values may be secret. The addon ignores secret fields, defers final reads during combat and retries after completion for up to 15 seconds plus scoreboard and combat-end events. Unknown values use a dash. Skirmishes have no ratings. Personal MMR may be absent and team averages are never substituted. Ambiguous zero-only rating fields are treated as unknown.
- An unknown outcome appears as Incomplete and is excluded from win rates. An asterisk means the outcome was available without a roster. Partial rosters still count toward overall results when the outcome is known. The skirmish size breakdown and team composition statistics require balanced, complete rosters.
- A dash means the latest match lacks that rating. Missing personal ratings and season changes break trend lines. Lines between known arena team readings can span gaps without adding estimated points.
- Shuffle looks for the custom victory statistic. A complete lobby requires six players and 18 total player-round wins. Missing totals, draws within rounds or leavers can leave an incomplete lobby. Round teams can only be inferred from six readable, consecutive cumulative win counters with exactly three winners at a post-round boundary. Restricted or missed snapshots leave gaps. The final team column does not describe all six rounds.
- The offline suite exercises sample views, mock events, protected values, delayed scoring, reload recovery, duplicate suppression, storage validation and a 2,700-match aggregation. The mock codec checks merge behavior only. Preview.png is an offline rendering of a sample layout, with substitute fonts and without WoW class textures.

## In-game acceptance checks

Enable Lua errors with **/console scriptErrors 1**, then **/reload**. Try all commands and sample tabs. Check hover, click, scaling, minimap dragging, filters, scoreboards and import/export. Play each bracket and compare the recorded result, player rows, rating changes and duration against Blizzard's scoreboard. Stay through the final scoreboard update. Check a reload, an interrupted match, a character switch, restricted Shuffle data and an empty season. Verify persistence after logout. These checks require a logged-in player and remain outstanding.
