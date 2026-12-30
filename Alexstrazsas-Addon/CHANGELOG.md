# 1.0

- Added Character setups under Settings and /bg setup, with category selection and a backup for the last load.

- Renamed the addon to Alexstrazsas-Addon. Use /bg or /alexstrazsas. See the installation guide before upgrading from an older folder.

# 1.23.13-rc.12

- Preserved recorded Solo Shuffle rounds and backup eligibility if a final scoreboard loses a player identifier. Kept confirmed results and allowed later identity recovery.
- Fixed duplicate group frames after a layout change in battlegrounds and restored the latest frame parent on exit.
- Kept carrier tracking off after a match ends, including when the module is toggled.

# 1.23.13-rc.11

- Fixed timers staying hidden after disabling objectives at match end and re-enabling them in a new match on the same map.
- Preserved loot file locations and module names in bug reports. Errors in loot callbacks now reach the tracker, including failures that leave Blizzard's alert visible.

# 1.23.13-rc.10

- Added settings previews for cursor, flag carriers, stat penalties and target markers. Added confirmed resets for individual modules.
- Added update notes, clearer conflict messages, green enabled indicators and explanations for unavailable options.
- Reduced event work for disabled modules.

# 1.23.13-rc.9

- Updated labels, settings search terms and hover help across all eight modules. Clarified the effects of purchases, mail, backups and history actions.
- Added explanations for rating charts, player history, tracker indicators and estimated timers.

# 1.23.13-rc.8

- Queue loot during preview, pause expiry during placement, and preserve the fade of older alerts as new items arrive.
- Recheck hidden quest sections after world entry to catch late tracker setup.
- Reject invalid mail slots and vendor quantities. Skip duplicate confirmations for the same popup data.

# 1.23.13-rc.7

- Added separate opt-in vendor exchange and mail attachment confirmations under UI Tweaks. Hold Alt to review an individual prompt.

# 1.23.13-rc.6

- Renamed Loot alerts to UI Tweaks. Added an optional quest tracker filter and a separate switch for compact loot alerts.

# 1.23.13-rc.5

- Fixed the loot preview and money rewards when the legacy coin formatter is unavailable.

# 1.23.13-rc.4

- Added movable loot alerts with quality accents, duplicate totals, a preview and saved placement.

# 1.23.13-rc.3

- Keep the selected character or spec in view when expanding and paging the rating chart.
- Include draws in shared-game win rates and saved profile cards. Show unfinished matches as incomplete in full profiles.
- Keep valid nameplate CC and HP when a target reading is empty or invalid. Remove expired CC.
- Preserve native cast timers across delayed casts and UI changes. Guard unavailable instance information and invalid queue counts.
- Prefer completed records during duplicate recovery. Check clipboard exports against import requirements before offering them.

# 1.23.13-rc.2

- Forecast pending base captures on scoring ticks and reject malformed score widgets.
- BGE now handles missing group sizes, local respawn waves without a scoreboard GUID, invalid wave timers and range-only updates.
- Corrected duplicate identity matching, stale rating corrections and Shuffle ally tracking after missed rounds.
- Search history and players by formatted realm names. Identical repeated player rows now count as one shared game in the directory and profile.

# 1.23.13-rc.1

- Earned Strategist, Legend and Gladiator now use green, bronze-orange and purple crossed-swords crests in both overview layouts. Existing saved achievement icons no longer override the crest.
- Includes the settings, BGE, history and timer updates from beta.16. No SavedVariables migration is required from beta.16.

# 1.23.13-beta.16

- Open a module by clicking its name or description. Updated section headings and added accent markers for active tools.
- Added BGE row spacing and class color opacity controls independent of frame opacity. Existing layouts keep their defaults.
- Reduced work and memory use when opening Players. Team composition analysis still runs on Compositions.
- Corrected whole-second countdown rounding and repeated gate events. Ignore invalid gate and resurrection readings. Added checks for missing or unexpected roster and map data.

# 1.23.13-beta.15

- Kept Solo Shuffle round six and earlier ally assignments when the final scoreboard adds or hides a player ID. Partial updates can still supply personal CR.
- Recovered missing starting MMR and CR changes from compatible personal score data while preserving confirmed zero changes.
- Ignored invalid role, team MMR and tier metadata that could prevent a local backup.

# 1.23.13-beta.14

- Protected local backups against invalid records, duplicate IDs and gaps. Corrected recorder identification, team MMR recovery, Shuffle counters and repeated skirmish transfers.
- Kept valid diagnostics and recent bug reports when saved logs have gaps or are out of order.
- Fixed missing queue labels and grouped Raid Finder queues, tied rating sorts and unfinished scoreboard results.

# 1.23.13-beta.13

- Improved final scoreboard capture during fast exits, delayed rating updates, and missed completion events.
- Reconciled unique Solo Shuffle identities across round changes and corrected incomplete team history and conflicting opponent rows.
- Unified flag pickup, return, drop and capture handling across BGE, timers and the carrier display.

# 1.23.13-beta.12

- Hardened match imports, capture, player identity matching, and history filtering. Improved diagnostics and error reporting.
- Corrected objective tooltip parsing, orb pickup messages, overlay loading states, and TopTarget error handling.
- Updated settings search and navigation for timer, roster, performance, overlay, and account controls.

# 1.23.13-beta.11

- Keep flag and orb pickups through delayed carrier slot changes. Hide stale flag health and stacks while the slot still identifies the previous carrier.

# 1.23.13-beta.10

- Show counts on orb and flag debuff timer icons. Retry incomplete carrier data using indexed auras and matching player, target or focus units.

# 1.23.13-beta.9

- Show Assault stacks below flag distance and on BGE carrier icons. Ignore the flag pickup buff and check localized Assault debuffs and additional harmful aura slots.

# 1.23.13-beta.8

- Read an empty final scoreboard immediately when combat ends or scores arrive, before a quick exit can discard the result. Keep delayed retries for later updates.

# 1.23.13-beta.7

- Reconcile orb pickups, returns and reused carrier slots across BGE and timers.
- Refresh missing roles after specialization changes and react to late battleground map and instance data.

# 1.23.13-beta.6

- Preserve readable orb counts when an indexed aura has restricted stacks.
- Resolve missing roles before sorting, even with spec icons disabled.
- Recheck Blizzard carrier frame parenting when the scoreboard refreshes.

# 1.23.13-beta.5

- BGE uses readable specialization roles to sort healers, tanks and damage dealers. Secure rows wait for combat to end before moving.
- Retry orb stacks on matching units and use the client's display count when available.
- Hide Blizzard's carrier list while both replacement rosters and carrier icons are active on supported battlegrounds.
- Temple color buttons announce orb availability. Mid still calls incoming.

# 1.23.13-beta.4

- Added local error grouping, incident bookmarks, optional notes and a copyable bug report. Open Settings > Performance dashboard or use /bg bugs.

# 1.23.13-beta.3

- Check GL2 transfers before merging history, including legacy unknown winners.
- Keep queue and rating displays available when character data is incomplete.
- Separate arena trends by bracket and improve player lookup across realms.
- Reconcile partial scoreboards and objective updates after departures.
- Improve orb messages, carrier stack display and win projection resets.

# 1.23.13-beta.2

- Preserve opponent data and rating history through late updates, normalize realm aliases and ignore invalid score readings.
- Correct profile specialization, rating peaks, equal-time records, side attribution, roster validation and duplicate encounter counts.
- Validate imported ratings, player identities and Shuffle data. Preserve whole seconds on reload and guard diagnostic commands.

# 1.23.13-beta.1

- Opt-in diagnostics persist across normal reloads and exits. Configure 16–256 entries, copy a summary with separate error and warning counts, and flag timer inconsistencies. Match schema unchanged.

# 1.23.12 — Release candidate

- Added an optional copyable session report for match capture, missing data, duplicate IDs and handler errors. No database format changes.

# 1.23.11 — Match corrections and battleground reliability

- Remember assigned sides when late winner corrections outlive score data. Prefer confirmed personal teams, invalidate corrected duration summaries and reject impossible Shuffle increments.
- Forecast Eye of the Storm Blitz with four active bases and consistent score ticks.
- Keep faded BGE health labels in the selected format, including restricted percentage and missing health.
- Keep HUD positions on interrupted drags, show World PvP invitations and align equal-time ratings with history.
- Avoid repeated character normalization and release cached encounter lists during nested navigation.

# 1.23.10 — Reload and roster reliability

- Keep provisional winners eligible for correction across reloads. Preserve confirmed winners.
- Validate saved Solo Shuffle counters as whole rounds.
- Pause minimap dragging while its parent has no center.
- Skip unchanged public power bar writes while continuing to refresh restricted values and changed ranges.

# 1.23.9 — Match results and battleground display fixes

- Prefer confirmed match winners over provisional results, including when fewer players appear on a late scoreboard.
- Preserve last known health during unconfirmed zero readings and refresh restricted health bars when maximum HP changes.
- Keep ON CAP green alongside carrier health. Skip inaccessible roster, utility and queue data.
- Retire stale depot clocks after observed stops in Silvershard Mines and Deephaul Ravine. Hide projected control changes at or after the estimated arrival.

# 1.23.8 — Cart countdown corrections

- Account for direct takeovers, skipped neutral bands and reversed capture bars. Require consistent map snapshots before predicting a change. Discard inconsistent movement samples after a reversal.

# 1.23.7 — Cart control

- Added map ownership and a nearby capture meter for Silvershard Mines and Deephaul Ravine. Show the next estimated change separately from depot arrival.
- Added Deephaul route tracking and an animated cart example in Test timers.

# 1.23.6 — Silvershard Mines

- Rename Water to Mid on the INC button, in instance chat and on the cart timer.

# 1.23.5 — Incoming calls

- Use secure instance chat macro buttons for INC locations. Remove chat drafts and the addon cooldown. Drag the INC label or timer rows outside combat.

# 1.23.4 — Match recovery, timers and history performance

- Close pending matches on the inactive event, ignore late completions after teardown and retry missing duration. Skip scoreboards with duplicate GUIDs and retain opponent updates when the local row is hidden.
- Recover personal results through Blizzard's player lookup when the indexed scoreboard is unavailable and the returned GUID matches.
- Retry delayed Blitz lock widgets after ownership changes. Mark inferred reopening times with ~ and show Gilneas bases in the timer preview.
- Separate unplayed maps from 0% results. Keep the compact character switch while zoomed and fit long history cells and chart legends.
- Reuse filter choices across compatible views, calculate percentages once per group and skip inactive cursor and flag event subscriptions.
- Pause built-in BGE for either standalone roster addon. Correct singular team headings and show when Capping handles timers.
- SavedVariables schema stays at version 3.

# 1.23.3 — Battleground-only roster

- Remove the Arena allies mode. Old arena preferences no longer activate BGE or hide party frames in arenas.

# 1.23.2 — Close finishes and ownership changes

- Round steady base forecasts to whole scoring ticks so a simultaneous finish stays undecided while the planner warms up or is disabled.
- Discard timing samples when ownership and assaults conflict. Require two fresh matching score updates before showing another tap deadline.

# 1.23.1 — Win condition audit

- Withhold forecasts while assaults conflict with the ownership count. Suppress stale fallback advice when a previously confirmed scoring pattern stops.
- Count new base income starting on the first modeled tick after capture, consistent with the tap deadline calculation.

# 1.23.0 — Win conditions

- Predict the score from your team's perspective and show hold times or enemy tap deadlines on supported base maps.
- Model pending assaults, expiring Blitz locks and simultaneous finishes. Gate tactical estimates on matching score ticks and readable ownership.
- Add projected score and tap controls to Battleground objectives. Test timers includes a simulated Gilneas example.

# 1.22.6 — Silvershard countdown recovery

- Preserve observed cart starts when the gates open. Hide countdowns during unavailable vehicle reads and resume nearby carts if data returns within three seconds.

# 1.22.5 — Battleground labels

- Separate Deephaul Top and Bottom carts by destination. Distinguish Silvershard Center from Water. Call the bridge on Twin Peaks, name the orb on Temple and expand Eye tower names in chat.
- Recognize alternate base names and keep timer labels consistent with callouts.

# 1.22.4 — Silvershard cart timers

- Estimate arrival from observed starts and track durations. Show progress bars and adjust Top and Lava after a confirmed diversion. Suppress uncertain countdowns.

# 1.22.3 — Silvershard Mines

- Distinguish Top and Water instead of grouping both as West. Label the other destinations Lava and Shared depot. Use the cart name in INC messages.

# 1.22.2 — Incoming calls

- Prepare an instance chat draft when addon messaging is restricted or fails. Shift-click also prepares a draft. Show missing group and cooldown feedback.

# 1.22.1 — Timer movement

- Drag the INC strip even with no visible countdowns. Location buttons distinguish dragging from sending a call. Preview can reposition a locked HUD without unlocking it in matches.

# 1.22.0 — Objective HUD

- Replace unreliable Deephaul delivery projections with the actual lead and cart control. Estimate respawns only from corroborated state changes.
- Correct Gilneas and Eye of the Storm rates, distinguish Blitz scoring from reopening and include pending captures in projections.
- Add PvP start timers, flag clocks, readable carrier debuff expiration, estimated flag resets and epic point transitions.
- Add urgency sorting, icons, adjustable bars, alerts, independent character profiles, preview and automatic standalone Capping suppression.

# 1.21.4 — Battleground modes

- Share mode detection between BGE and the timer HUD. Handle regular, rated, Blitz, epic and brawl rules separately.
- Prefer live objective times, support longer announcements and show confirmed Blitz control locks in Arathi Basin and Deepwind Gorge.
- Skip fixed capture estimates in regular Eye of the Storm and avoid ordinary respawn assumptions for epic BGs and brawls.

# 1.21.3 — Timer reliability

- Estimate the finish from observed score changes when base counts are unavailable. Hide the base recommendation until ownership is readable.

- Keep active capture bars when Blitz is detected late. Keep score deadlines through temporary outages and suppress predictions when a scoring team's data goes stale.
- Discard stale cart movement after long pauses, skip expired CC slots and keep other queue timers updating when one slot fails.

# 1.21.2 — Objective timers

- Drag the timer rows to move the HUD. Lock or reset its saved position in Battleground objectives.
- Clear stopped cart estimates and expired CC icons. Use the spirit healer countdown on your own BGE row when available.
- Show the group average for Group Finder queues and ignore delayed updates from earlier casts.

- Anchor projections to each team's score changes. Ignore repeat capture notices, honor announced durations and hide stalled estimates.
- Use larger right-aligned times, slim remaining-time bars and a final five-second warning.

# 1.21.1 — Objective fixes

- Keep player names separate from base and orb announcements. Clear stale cart and orb data and stop incoming calls at match completion.
- Isolate damage-taken percentages from unrelated healing and damage modifiers. Suppress empty base projections and discard outdated score samples.

# 1.21.0 — Battleground objectives

- Add individual capture progress bars, score projections, base targets, spirit healer waves, Temple carriers, minecart estimates and click-only incoming calls.
- Add flag carrier health and enlarge BGE carrier markers with stack and damage information. Group healers, tanks and damage dealers in that order.
- Add a performance dashboard for addon memory, available CPU metrics, FPS and latency.

# 1.20.6 — Rating trend

- Show the latest and peak values together on the small chart. Reduce grid and marker clutter while keeping match tooltips and clicks.

# 1.20.5 — BGE crowd control

- Filter repeated CC entries before filling the three icon slots. Keep distinct timers and known separate casters visible.

# 1.20.4 — BGE icons

- CC icons match the player icon size. Removed effect names and kept numeric timers.

# 1.20.3 — Crowd control countdowns

- BGE shows remaining seconds on each timed CC icon and sample countdowns in Test mode.

# 1.20.2 — Flag display and roster levels

- Restored the flag labels beside the scoreboard icons and removed the separate HUD, ETA and arrows.
- Hid max-level numbers on both BGE teams.

# 1.20.1 — Active crowd control

- Replaced BGE trinket and diminishing-return tracking with active CC icons, optional names and available effect timers.

# 1.20.0 — Battleground frames and flag navigation

- Added full-height shield fills, overflow glow and 40% taller target markers.
- Added target counts, cast bars, raid marks, levels, combat indicators and health text choices.
- Recheck CC break cooldowns for unchanged unit tokens. Restricted or unavailable DR and cooldown data can still leave badges blank.
- Added a draggable flag carrier HUD, estimated arrival times and two north-up arrows for flag carriers.

# 1.19.6 — Persistent BGE test

- Sample teams stay visible when closing settings or the main window. Entering any instance ends the test.

# 1.19.5 — BGE test button

- Added Test and Stop test at the top of Battleground Enemies mode settings. Search for Test BGE to find the control.

# 1.19.4 — Enemy specialization icons

- Added alternate player-specific lookups for display-only spec labels and retained verified icons during the match.

# 1.19.3 — Chart controls

- Removed wheel zoom and drag-to-pan. The mouse wheel scrolls the page again.

# 1.19.2 — Mouse controls

- Scroll over the graph to zoom without Ctrl. Left-drag the plot to browse games while zoomed in.

# 1.19.1 — Rating chart zoom

- Zoom and browse match history in both chart sizes using buttons or Ctrl + scroll.
- Improved contrast, reduced overlapping markers and spaced grid lines to fit the plot.

# 1.19.0 — Match recovery and large histories

- Reconcile departing scoreboards by unique GUID and retain cumulative totals, valid durations and assigned roles. Separate new waiting rooms and season transitions.
- Recover legacy lists and prioritize more complete duplicate records. Keep displaced originals in quarantine. Confirm local backup replacement separately from deletion.
- Skip redundant chronological sorts and calculate averages after aggregation. Order equal ratings newest first and missing ratings last. Bound chart point allocation while preserving local highs and lows.
- Distinguish Shuffle lobby results from rounds and separate averages for personal and team MMR. Show unavailable seasons and unplayed rates clearly.
- Refresh window scale on display changes. Add optional session diagnostics with /alexstrazsas debug on.

# 1.18.2 — Settings search

- Search from the main Settings page to jump to a sub-addon, window option or account history.
- Removed the search boxes, highlighting and filtering logic from both battleground rosters.

# 1.18.1 — Enemy health before targeting

- BGE reads health as nameplates appear, teammates change targets or you mouse over a unit. It also checks existing plates on entry and looks up missing units by GUID when available.
- Last known health survives temporary scoreboard ID gaps and clears on conflicting player identity.

# 1.18.0 — Battleground modes and roster performance

- Choose Blitz, rated, normal, epic, brawl and arena ally visibility independently. Keep Blizzard group frames when the built-in roster is off.
- Recheck the mode as match metadata arrives and defer protected frame changes until combat ends.

- Batch scoreboard and nameplate bursts while keeping direct health events and target switches responsive.
- Reuse unit names, skip redundant party scans in raids and avoid repeated writes to unchanged empty health bars.
- Refresh combat search highlights only when a searchable field changes.

# 1.17.1 — Battleground tracking fixes

- Return to a recovered direct health reading even when a teammate's target triggers the update.
- Clear stale drop markers when an objective slot becomes available again.
- Suppress predicted full health while a confirmed death still has a death flag and no readable HP.
- Reset old estimates and carrier data when their settings are disabled.

# 1.17.0 — Battleground tracking

- Prioritize live direct health over conflicting indirect readings and switch sources when the preferred reading disappears.
- Add optional estimated respawn countdowns, range fading, incoming healing and shield strips, and objective carrier icons.
- Read available friendly specialization information alongside the scoreboard.
- Update targeting squares on individual unit changes. Reconcile the roster every 0.3 seconds in combat and every 0.6 seconds outside combat.

# 1.16.8 — Battleground targeting and health

- Show one class-colored square per visible attacker targeting a player, including your own target. Toggle Target squares in Battleground Enemies settings.
- Retain the last known HP number and bar at reduced opacity until a new reading arrives. Clear stale readings on confirmed zero or zone change.
- Keep HP visible on narrow rows and preserve the correct player's reading when the roster reorders.

# 1.16.7 — Battleground roster fixes

- Check other matching units before accepting a zero health event from the current target.
- Refresh late class, role, spec and color information in combat while keeping click targets fixed.
- Keep health and targeting updates active while dragging. Reserve space for Search in narrow headers.

# 1.16.6 — Battleground roster

- Refresh spec icons, labels and search matches during combat without changing secure click targets.
- Separate names, specialization and health text. Fit longer labels and add contrast.
- Allow dragging either live header outside combat. Right-click a live header to lock both panels or unlock them.

# 1.16.5 — Live roster health

- Require confirmed zero HP and a death flag for Dead. Prefer a positive reading over a conflicting zero from a different unit.
- Check additional units including pet targets and nameplate targets. Ignore indirect zero readings.
- Fade the previous bar for up to five seconds when health goes missing, then show a muted class tint. A dash marks unavailable data throughout.
- Update health directly on damage, healing and maximum health changes. Refresh the range when a unit or its maximum changes.
- Try all matching sources, including visible nameplates without a readable GUID. Reject conflicting IDs and recheck recycled unit tokens.
- Display percentage-only readings when absolute health is unavailable.

# 1.16.4 — Battleground roster

- Search allies and enemies independently by name, realm, class, spec or role. Matches update as you type without rearranging targeting buttons.
- Soften health bars and keep specialization labels visible on compact rows. Remember confirmed specs for the current battleground.
- Add separate diminishing returns and trinket indicators for available cooldowns.
- Match visible enemies by available player identity and retry health through another unit when needed. Clear unavailable readings.
- Replace default group frames while the Allies roster covers your group in battlegrounds or arenas.

# 1.16.3 — Match completion

- Retry missing specialization data and keep delayed scoreboard updates running after temporary read errors.
- Reconcile late personal battleground rows without overwriting earlier player totals or merging conflicting IDs.
- Stop roster polling on world entry while secure frames wait for combat to end.

# 1.16.2 — Partial scoreboards and settings

- Show available players during partial loads, retry missing scores and clear stale roster entries after sustained data loss outside combat.
- Keep preview separate from the live toggle and retain positions across settings reloads.
- Use the normalized home realm when WoW returns an empty realm for the rating overlay or roster.

# 1.16.1 — Roster and targeting fixes

- Respect player IDs when names collide and prefer direct units for health. TopTarget now prefers the current party or raid slot when target references disagree.
- Handle missing scores and power readings, duplicate entries, faction changes and delayed zone transitions.
- Clear unused targeting bindings, dismiss previews when leaving settings and skip group scans when both bars are off.

# 1.16.0 — Battleground Enemies

- Added mirrored battleground teams with faction counts, role and spec icons, health and power bars, and left-click targeting.
- Added movable previews, sizing, opacity and a per-character switch from BattlegroundEnemiesFixed.

# 1.15.2 — Shared targets

- Prefer the instance group when available. Check both character and group-slot target references, counting each teammate only once for each enemy.

# 1.15.1 — Targeting reliability

- Detach markers from hidden nameplates, resume tracking on revives and restore the normal counter layer after preview.
- Skip unnecessary combat checks, font changes and repeated event registrations.

# 1.15.0 — TopTarget

- Added built-in target and focus nameplate markers, group counts, combat filtering, configurable priority colors by threshold, and movable counters. The module pauses if standalone TopTarget is running.

# 1.14.11 — Arena and carrier fixes

- Use active arena team size even when the party has shrunk.
- Keep same-name players on different realms separate when assigning carrier roles and colors. Avoid treating a carrier name as a flag event.

# 1.14.10 — Flag carrier roles

- Show class-colored carrier names with tank, healer or damage icons. Follow the Flag settings now include independent switches for both.

# 1.14.9 — Dropped flags

- Show DROPPED immediately for each grounded flag. Show FAR while waiting for a carrier position after pickup.
- Default to short names and yards with red and green status backgrounds. Enable Clean layout for the transparent distance-only display.

# 1.14.8 — Flag ranges

- Move distance labels down beside the carried flags. Show ON CAP at 10 m or closer, FAR beyond 350 m, and meters in between.

# 1.14.7 — Flag distances

- Show only estimated yards beside the Alliance and Horde score icons. Remove the carrier strip, background, arrows and associated settings.

# 1.14.6 — Performance

- Reuse fonts on redraw, skip unchanged overlay sizing and cache the latest CR and MMR separately across settings changes.
- Share player coordinates between flag arrows, reuse scoring stand coordinates and update carrier labels only when they change.
- Reuse player history when returning from a full profile. Rebuild groups when the underlying player data changes and read live match results for side totals.

# 1.14.5 — Mastery and refreshed stat tooltips

- Recognize Mastery by its character-sheet handler even when the tooltip shows only a spell name. Refresh rating bars when WoW rebuilds a visible tooltip and prioritize the hovered stat over stale titles.

# 1.14.4 — Stat thresholds

- Show a blue tier progress bar in character stat tooltips. Red highlights diminished returns, with separate percentages for additional rating and total rating lost.

# 1.14.3 — True Stat Values

- Recognize character sheet labels with color codes, percentages and specialization-specific Mastery titles.
- Show true and lost rating. Fall back to readable item stat lines when gear data is missing.
- Add a rating breakdown and availability messages to the True Stat Values settings.

# 1.14.2 — Inner cast sweep

- Move the thinner progress arc inside the cursor ring and keep the outer rim at full brightness.

# 1.14.1 — Cursor sweep and timing fixes

- Center a small class-colored dot on the pointer and trace cast progress clockwise along the rim.
- Ignore late stop events from older casts when the cast identifiers are available.
- Retry the MMR overlay after zoning if the season, character or specialization is still loading.

# 1.14.0 — Class-colored cursor

- Give the MMR overlay, Cursor Ring, True Stat Values and Follow the Flag separate switches and settings pages.
- Replace the segmented ring with a smooth outline and translucent bottom-up cast fill.
- Use the class color by default, including on the first upgrade. Later color choices are saved.
- Show the active global cooldown for instant abilities with a separate Instant GCD toggle.
- Reuse the same cursor anchor and let WoW animate supported cast timers.

# 1.13.1 — Match history and PvP tool fixes

- Correct head-to-head win percentages and preserve nested Back navigation through a full profile.
- Stop flag tracking at match end and recover from stale return and drop notifications.
- Skip redundant cursor movement and cast ring updates. Suppress built-in tracking when a standalone addon loads later.
- Recognize additional item stat keys and label the final rating cap.

# 1.13.0 — PvP tools

- Add independent level 90 stat and gear tooltips, a configurable cursor and cast ring, and flag tracking in Warsong Gulch and Twin Peaks.
- Defer to the corresponding standalone addon while it is loaded. Open Settings > PvP tools to configure BG's versions.

# 1.12.0 — Head-to-head history

- Left-click a player to see saved games against them, newest first. Games on the same team and shared Shuffle lobbies are separate.
- Select any match to reopen the scoreboard. Full profile keeps the optional achievement tools available.

# 1.11.1 — Clearer rating trends

- Give the compact chart more height, a darker background, thicker lines and brighter axis labels.
- Show one character and spec at a time in the compact chart. Cycle with the name button or expand for comparisons.

# 1.11.0 — Overview layout

- Recent Matches fills the left column. Hover a row for its specialization and click to open the scoreboard.
- The rating line chart sits below the map list. Expand it for the full legend, time range and rating changes. Narrow windows stack the chart beneath the lists.

# 1.10.5 — Overlay alignment and instance exits

- Align the hover controls above the rating text even when a queue is wider.
- Recheck instance status after loading and restore the enabled tracker and active queue timers outside instances.

# 1.10.4 — Alexstrazsas-Addon

- Renamed the addon in WoW. Opening from the minimap or /bg now starts on Blitz Overview. Existing saved data and companion paths are unchanged.

# 1.10.3 — Compact scores

- Use single spaces between overlay ratings and their change. Unchanged ratings show +0.

# 1.10.2 — Overlay settings shortcut

- Hover over the tracker to reveal a settings gear beside the padlock. Both controls work while locked.

# 1.10.1 — Overlay text and padlock

- Size rating and queue columns to the displayed text. Fit the sample ratings to the available preview area.
- Reveal the padlock above the top-right corner while hovering over the tracker or the lock itself.
- Refresh queues after dragging and keep the tracker within the screen at large font sizes.

# 1.10.0 — Settings and overlay typography

- Grouped overlay controls, style previews, window controls and account history in responsive panels.
- Added a font dropdown with typeface previews and individual color controls for text, gains and losses. Rating spacing follows the visible bracket labels.
- Removed comparison mode from the character selector.

# 1.9.3 — Overlay padlock

- Smaller, antialiased padlock icons with the same click area.

# 1.9.2 — Drag and lock

- Drag the tracker directly and click its padlock to lock or unlock it. The tracker starts unlocked and remembers your choice.

# 1.9.1 — Overlay customization

- Added bracket toggles directly to Settings and a /bg move shortcut for positioning.
- Hide the tracker and queue timers in instances. Restore the saved layout when you leave.
- Added font selection, font size, spacing, opacity, edge line, outline and shadow controls. Text only hides the entire backdrop while moving or locked.

# 1.9.0 — On-screen ratings and queue timers

- Toggle the independent overlay with /bg hud. Customize the brackets, metrics, size, position and background under Settings → MMR overlay.
- Show time waited alongside WoW's average wait. Timers stop when the last queue ends.

# 1.8.1 — Tray sync

- Sync now sends one character directly to the Windows tray helper. Follow the setup prompt and wait for the success notification before using /reload.

# 1.8.0 — Player profiles

- Left-click opens PvP achievements and all shared matches. Shift-click selects the link for copying. Right-click still opens the Check-PvP menu.
- Follow any shared match to its scoreboard and return to the same page.
- Read WoW comparison data from matching inspectable players and support Battle.net achievements for unrated profiles.

# 1.7.6 — Filter bar

- Removed the filter Reset button and widened the remaining controls. The window reset in Settings is unchanged.

# 1.7.5 — Player identity and battleground scores

- Keep players with the same name on different realms separate when a player ID is missing.
- Restore apostrophes and hyphens for known US and EU Check-PvP realms. Keep the latest known name when a later scoreboard hides it.
- Preserve battleground objective counts during late scoreboard resets and distinguish named objectives with a zero stat ID.

# 1.7.4 — Check-PvP realm names

- Restore spaces in known realm names for both copied links and right-click browser launches. Saved character names and sync keys remain unchanged.

# 1.7.3 — Reliability fixes

- Refresh ratings when the final arena scoreboard hides your row. Preserve the last confirmed roster and distinguish mixed and team MMR in graph summaries.
- Keep Blitz specialization records consistent with player totals, retain known player names, and match same-realm searches.
- Harden imported team fields, profile syncing and right-click menu reuse.
- The companion supports mixed monitor scaling and reports browser launch status in its tray menu.

# 1.7.2 — Open CheckPvP

- Right-click a player on a scoreboard or the Players page to send a profile code to the updated Windows tray helper. Left-click and Shift-click still work.

# 1.7.1 — Check-PvP shortcut

- Click a player on the scoreboard or Players page for their selected profile URL. Shift-click for the saved profile.

# 1.7.0 — Player profiles

- Connect known team MMR points in the same arena season across missing readings. No extra rating or delta is generated.

- Open a player from the directory or scoreboard, compare five brackets, browse recorded season peaks and reopen recent encounters.
- Added a selectable Check-PvP URL and optional Battle.net profile cache.

# 1.6.13 — Arena team MMR

- Capture both team ratings in 2v2 and 3v3, including delayed scoreboard updates. Show team MMR when personal MMR is unavailable and keep personal changes separate.

# 1.6.12 — Match recovery, validation and performance

- Recover late personal ratings when the final roster shrinks and keep previously recorded damage and healing when a later read resets totals to zero.
- Preserve multiline objective labels. Reject malformed imports before inserting any matches and retain malformed saved records in quarantine.
- Refresh expired rolling filters and season changes on redraw. Reuse chart points, tooltips and sorted lists until the relevant data or display options change.
- Clear stale callbacks from pooled controls after navigation.

# 1.6.11 — Late scoreboard and achievement updates

- Keep the recorded personal side when later scoreboards hide faction data.
- Refresh delayed seasonal progress after combat and while the window is closed. Check pending changes on logout when possible.

# 1.6.10 — Correct seasonal wins

- Read Gladiator, Legend and Strategist wins directly from the seasonal achievement criterion. Accept downward corrections and zero.
- Ignore unverified full counts from older versions. Require the character's own completion and full criterion before replacing the rank badge.

# 1.6.9 — Seasonal title progress

- Widen character ratings and slim down the win-rate card.
- Show per-character Elite wins toward Legend, Strategist and Gladiator with earned achievement icons.

# 1.6.8 — Accent color

- Pick an account-wide accent in Settings with live preview, cancel and an electric blue default.

# 1.6.7 — Translucent overview

- Use electric blue accents, translucent navy panels and lighter borders throughout the window.
- Replace the overview detail preview with a wider Recent Matches list. Click any row to open the scoreboard directly.

# 1.6.6 — Scoreboard columns

- Align combat stats and named objectives with sortable headings. Show starting MMR, post-match CR and rating change at the right edge of rated scoreboards.
- Use two lines per player in compact windows and page extra objective columns.

# 1.6.5 — Battleground scoreboard

- Tint assigned Horde rows red and Alliance rows blue in Blitz and RBG. A gold marker identifies your row.

# 1.6.4 — Home, dragging and performance

- Give Home a permanent click target. Clear temporary filters and scroll position while keeping the bracket, characters and period.
- Move with the cursor at the current UI scale. Defer redraws until release and skip unchanged resize events.
- Reuse filter choices during redraws, skip unused roster analysis and avoid reprocessing identical final scoreboards.
- Keep duplicate stored matches in quarantine, reject duplicate IDs within an import and cancel pending deletion on close or import.

# 1.6.3 — Alliance shield and battleground scoreboards

- Show assigned Horde and Alliance sides in Blitz and RBG scoreboards.
- Smooth rating lines, add a gilded rank progress bar and remove the win-rate trophy.
- Use the Alliance lion shield in the header, minimap and AddOns list.

# 1.6.2 — Rating and match recording fixes

- Fixed early 100% progress, retained rank labels and missing opening ratings in chart peaks.
- Home opens the match's bracket from grouped scoreboards. Corrected results clear stale selections.
- Recovered late map and season details, including pending matches resumed after reload.
- Prioritized exact realm names, preserved late personal totals after departures and retained stats when player IDs become available.

# 1.6.1 — Simplified overview

- Added a shield and crossed swords, a Home button and segmented rating progress bars.
- Removed the window title and opponent panel. Expanded Recent Matches and Match Details.

# 1.6.0 — Rating progress and match changes

- Added progress to the next rating tier, latest changes, and active win or loss streaks.
- Switch a single series between rating history and per-game gains and losses.
- Added clickable end labels, a guide for selected matches and better contrast for your scoreboard row.

# 1.5.2 — PvP badges and graph visibility

- Replaced the wreath with each character's in-game tier badge and separated the CR and MMR values.
- Enlarged graph markers and layered them above the lines.
- Updated the character portrait in the header, minimap and AddOns list.

# 1.5.1 — Match recording and history fixes

- Hid real account data controls in sample mode and rejected malformed nested backup arrays before import.
- Restored the default composition minimum on Reset and cleared incompatible filters when leaving grouped maps.
- Removed mixed-bracket rating averages and unrelated Shuffle round summaries from grouped map views.
- Preserved known CR changes and objective totals across partial scoreboard updates.
- Kept confirmed Shuffle results when counters disappear, accepted late ratings, and retried delayed rounds after combat.
- Continued tracking rounds when names acquire GUIDs and separated overlapping one-game comparison markers.

# 1.5.0 — Dragonqueen theme and scoreboard

- Added crimson panels, gold accents, a winged ruby trophy and matching rating colors.
- Added PvP tiers and confirmed bracket titles to character ratings.
- Added separate arena and battleground map summaries with grouped match history.
- Added sortable scoreboards and clickable objective icons with full hover details.

# 1.4.1 — Alexstrazsas-Addon

- Updated the header, minimap button and AddOns list with the Dragonqueen portrait.

# 1.4.0 — Interactive rating graph

- Added 10-game, 30-game and full graph ranges with elapsed-time or game spacing.
- Added a single-match comparison, peak markers, current values and richer point tooltips.
- Preserved highs and lows in dense histories and stabilized match order for tied timestamps.
- Kept the original scoreboard when late personal ratings arrive after players leave.
- Pinned your character in Match Details and removed empty rows on the last ratings page.

# 1.3.2 — Match accuracy and navigation

- Flag incomplete rosters and exclude them from the skirmish size breakdown and composition records.
- Resolve Shuffle teammates when player IDs arrive late.
- Combine rating updates from multiple scoreboard events, including zero CR changes.
- Show missing ratings explicitly and break trend lines at gaps and season changes.
- Open Stats at the top and restore the previous page and scroll position on Back.

# 1.3.1 — New logo

- Updated the header, minimap and addon list to the white-haired demon hunter with blue eye flames and a black velvet choker.

# 1.3.0 — Character summaries

- Paired CR and MMR in individual character rows. Grouped win rate, wins, losses and draws in one results card.
- Selecting a name now switches to that character. Multi-select remains available under Compare characters.
- Added an original demon hunter portrait for the window, addon list and minimap.

# 1.2.0 — Independent window resizing

- Added right, bottom and corner resizing, saved width and height, and Slim and Wide presets.
- Narrow layouts wrap filters and statistics, stack panels and use two lines for table rows. The header remains visible while scrolling.
- Kept UI zoom separate from dragging the window edges.

# 1.1.0 — Dashboard and map catalog

- Replaced the two rows of tabs with bracket and view dropdowns.
- Centered and labeled single-match ratings. Enabled CR and MMR by default and prevented switching both off.
- Added client artwork, unplayed map records, and a nine-row overview with paging for larger pools.
- Expanded the scoreboard to 16 players per page. Existing saved data requires no conversion.

# 1.0.1 — Code audit fixes

- Fixed player profile identity and stale history, encounter filtering, chart legend isolation, date validation and hidden Overview filters.
- Required six distinct valid Shuffle scores before accepting lobby totals. Excluded intermediate round counters from the final scoreboard merge.
- Reconciled delayed rating and winner updates, prioritized GUIDs over ambiguous short names, and separated abandoned and same-second matches.
- Rejected malformed backup lists and preserved the last snapshot when encoding fails or exceeds the restore limit.
- Retained the existing database format. Previously recorded results are unchanged.

# 1.0.0 — Initial in-game test build

- Added account-wide recording for Solo Shuffle, rated 2v2 and 3v3, rated battlegrounds, Blitz and skirmishes.
- Added match history, scoreboards, CR/MMR graphs, map results, player profiles, composition comparisons and streaks.
- Added a draggable minimap button, proportional resizing, saved preferences, export, merge, backups and a separate sample mode.
- Added delayed result handling, protected-value checks, pending match recovery, versioned storage and offline tests.

Live PvP validation is pending. See README.md for data limits and acceptance checks.
