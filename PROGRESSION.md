# Clockhaven progression review

The opening through Meridian targets roughly fifteen minutes of active play. Northreach continues the same era. The comparisons below use the cost curves, generator efficiency and prestige concepts in Anthony Pecorella’s [The Math of Idle Games, Part I](https://blog.kongregate.com/the-math-of-idle-games-part-i/) and [Part III](https://blog.kongregate.com/the-math-of-idle-games-part-iii/).

## Long-term progression targets

These are cumulative first-play targets. A player can reach every location in one era. Rewind offers different ways to play the next era.

| Time from first wind | Milestone | What the player learns |
| --- | --- | --- |
| 0–15 min | Awaken the central city through the Eternal Sun | Wind, fit gears, assist lifts, read torque and share the drive. |
| 15–45 min | Restore the industrial kingdom | Connect Northreach, commission workshops, exchange tooling and deliver freight. |
| 45–90 min | Automate production | Coordinate several workshops and decide where to use limited capacity. |
| 1½–3 hours | Specialize the machinery | Make meaningful tradeoffs between mechanical systems and production paths. |
| 3–8 hours | Restore distinct regions | Adapt to regional machinery and environmental constraints. |
| 8–20 hours | Connect the entire kingdom | Integrate the regional drives so the original city becomes part of a much larger mechanism. |
| 20+ hours | Pursue optional challenges | Optimize routes, try alternate specializations and complete collections. |

## Player experience review · 0.13.554

The best reason to keep going is to make a machine do something you used to do by hand. A satisfying stage lets you learn a gesture, see its effect on the machine, then decide how to use that skill on the next job. A chapter can pass every clock target while failing that test. The campaign replays know every solution and shortcut. They measure timing and mechanics. Human enjoyment and unaided discovery need a player test.

| Phase | What gives the player agency | Where the loop loses clarity | Change in this build |
| --- | --- | --- | --- |
| First wind through the Eternal Sun | Wind, move the loose gear and help a lift. Choose more torque or more income. | A map prompt competed with the first gesture. The destination list did not explain the goal. | Name the Gearmill payout, switch the goal from winding to fitting once funded and preview the next action on hover. |
| Northreach and the Crown | Put workshops on a shared shaft. Balance simultaneous loads. | Knowing the name of a workshop does not tell a returning player where to make the next assignment. | Goals follows blanks, automatic cams and freight relays. Enter returns to the map for assignments. |
| Automation through the Delta | Guide silk, share weight between ships and reroute air and water. | Useful assists are easy to miss. The exploratory replay had a 145.5 second pointer gap in the fleet. | Goals checks the current machine for threading, springs, towing, the harness, air supply and diversion opportunities. |
| Regional industry | Choose which freight and compound pairs to commission together. | The newest workshop can be blocked. Crossdrive needs towers still being built in Highlift. | At 30 deliveries show Crossdrive. When pairs outpace the towers, send the player back to Highlift. Keep both destinations accessible. |
| Upper city and the connected kingdom | Convert water into music, choose the pace, route power to roofs. | Trade is abstract and 112 separate arrangements repeat the same work. A changeover could briefly show a Dawn Gate goal. | Quote brass per shaft turn. Earn automatic arrangements. Keep the live controls visible as the camera follows a new cylinder. |
| Mastery and completion | Return for duet medals, optimize freight, time simultaneous arrivals and pursue gold. | The map previously implied Duets were the next required chapter. | Mark Duets optional, point to Skywire and keep trial resumption separate. Every location remains reachable in one era. |

### Finding the first two fittings

The starter labels reposition as the camera moves. If the active part or its destination moves out of reach, Overview and **R** restore the working view. No reset occurs during a drag. The first-minute replay checks 192 camera positions at each fitting and tests both ways of returning from a pan. At the first socket 132 of 156 clear paths have a text label. At the roof 82 of 103 clear paths do. Other clear views retain a direction arrow.

At Gearmill 2, hover over the central gear to compare two routes. The timing summary uses the current gear and the faster ordering for each destination. Fitting both sites usually reaches Sunwheel sooner. Investing twice at Brassworks can recover that time by Skyport. Each estimate includes funding and construction without further hand winding. The Windmill lift column measures only the final lift. The Skyport column includes the intervening steps using Reduction on the new branch.

### Rain Choir comparison

Run the same chapter save with four seconds per scripted decision. Use `godot --headless --script tests/focused_route.gd -- score --explore --fieldwork` for one turn per score, `--explore` for every harmony and `--explore --quartets` for the trained route. The trained replay chooses four opening harmonies so the remaining 108 scores fit into 27 sets. Players can train after three. The chapter replay uses a fixed set of pumps. A full campaign can arrive with different pump ratios.

| Strategy | Arranged by hand | Decision delays | Elapsed | Longest pointer gap | Trade |
| --- | ---: | ---: | ---: | ---: | ---: |
| Single turns | 112 | 396 | 30m 08s | 16s | 1,008 |
| Harmony on every score | 112 | 508 | 58m 51s | 28s | 3,136 |
| Quartet prototype at standard gearing | 31 | 109 | 30m 48s | 68s | 1,084 |
| Trained quartets at double gearing | 31 | 109 | 19m 34s | 44s | 1,084 |

The prototype saved gestures and increased waiting. The trained ratio reduces the water required per cylinder revolution to 5.25 measures and doubles the cylinder load reflected to the pump. Actual rpm depends on the drive. The four scores still cost 3.5 billion brass. Only completed cylinders pay. Cancelling returns the cost of unstarted cylinders. The 44 second gap is a real tradeoff for someone who prefers continuous input. The player can still place harmony pins during automatic play.

The contact test measures the pin tips on all 28 finished cylinders and the fixed readers. Add `--reader` to the exploratory route and set `NORTH_SHOTS` to inspect a drive disconnect, restart and return beat at 30 updates per second. That inspection inserts a deliberate pause and should be excluded from timing comparisons.

### Blind playtest

1. Start a fresh save with no guide. Before fitting the copper gear, describe what the Gearmill will do. Record any point where the next action is unclear for ten seconds.
2. Open an unfamiliar chapter and use Goals. Predict what completing a task will change and try to reach it with Enter. Note any mismatch between the suggestion and the machine.
3. In Rain Choir, earn the quartet, start one and interrupt it. Check what was refunded. Decide whether you want to keep conducting, work elsewhere or watch. Report the first point at which watching feels like waiting.

## Reading the campaign timing report

The `campaign-pacing` artifact compares four simulated routes through Daybreak. Active and Hands-on use one-second decisions. Both earn a pattern card on tapestry twelve. Active uses brocade and automatic matches from bay three. Hands-on chooses light trim and manual contrasts. The comparison table separates gestures, time and net brass earned during each section. Earlier upgrades affect income throughout the run. Hands-on combines temporary pump settings, fast hoists, brass recovery, earlier polishing passes, steam recovery, grafts across walkways, Rainworks crossflow, Highlift water planning, shaft reservations and wide winding drums in one run. Assisted and exploratory both use four seconds, with optional hands-on interventions enabled on the assisted route. All four play Duets. The report separates the time spent there from the remaining sections. Skipping Duets could also change subsequent resources.

The first 16:09 in all four full campaigns comes from one fixed script. Use the opening tables to evaluate the fifteen-minute target. The first table varies six routes, seven assistance policies, three placement delays and three gearing policies. The second compares 72 pairs of runs through Tideforge and Cloudspire. These carry their own balance and shaft state through all ten beacons. After Exchange each run tries both holding the current drum ratio and enabling automatic shifts. These trials stop at Crown. Their times cannot simply replace the opening in a full campaign because later play depends on resources and upgrades.

Pointer traces start after the Crown beacon. A drag counts as one gesture. The held-time column measures simulated seconds while the pointer is down, so a drag performed within a single simulation step can register zero seconds. For a gap between release and the next press, `beyond_15s` counts only the portion after 15 seconds. This highlights repeated stretches without input even when no individual gap exceeds a minute. Keyboard actions, travel and thinking can all occur during those stretches.

## What the current checks measure

The central city, Northreach, the Crown mill, the first automatic production queue, four cable relays, the musical clock, the glassworks, the East silk mill, the Silk fleet, twelve Skyway spans, six rose lathe dials, the Conservatory, the Apiary, the Lantern Arcade, the Star Atlas, Frostmere, the North Locks, Gale Reach, Windglass Hall, Saltglass Delta, Prism Fjord, the Heliograph, Rimeworks, Emberfall, Opal Orchard, Starloom, the Astrolabes, Rainworks, Highlift, Crossdrive, the Luminarium, Confluence, the Belfry, the celestial engraver, the North Causeway, the Crown Weir, the Kingdom Clocks, the Grand Chime, the Sunline, Sunburst, Eastworks, Twinfalls, the Hanging Gardens, the Rain Choir, optional Duets, Skywire, Night Post, Sky Bells, Crown Line, Skybridges, Lantern Freight, Banner Looms, Songlines, Procession and Firewatch are playable. The Atlas begins mechanical specialization. The remaining specializations and regional progression are still design goals. The Crown beacon marks the start of industrial commissioning. The active route now finishes cutting the four cam plates at 41:43 and installs the last automatic cam at 45:38.

- `tests/pacing.gd` records 432 approaches to the Eternal Sun. Compare the direct route with and without hand assistance and the longest gaps within projects.
- `tests/north.gd` measures ten beacons from a fresh northern drive. The baseline routes skip the optional workshop work. Their starting brass and ratios are independent of the first chapter.
- `tests/tooling.gd` starts with prepared workshops and checks eight tooling directions. Turning time can overlap construction, so adding all eight durations to a campaign would overstate its length.
- `tests/crown_route.gd` starts with the Crown lit, four unbooked cables and 200,000 brass. It measures shipping, charts and returns. Deliveries made earlier shorten this phase.
- `tests/industrial_route.gd` carries one save's worth of state from zero through all four Crown quadrants, 24 cam blanks, four automatic cams, twelve cable upgrades, eight musical movements, four stained-glass windows, twelve silk patterns, three airships, twelve Skyway spans, twenty-four engravings, eighteen mechanical flowers, eighteen pollen routes, twelve lanterns, twenty-four star charts, thirty Frostmere works, eighteen lock lifts, eighteen wind towers, eighteen chords across 42 organ pipes, thirty-six delta stations, twelve fjord beacons, twenty-four heliograph plates, sixty crane lifts, sixty Emberfall furnaces, seventy-two orchard trees, thirty-six tapestries, seventy-two astrolabe stars, 180 flower beds, 180 Highlift deliveries, 90 Crossdrive gear pairs, 60 lenses, 25 Confluence links, 55 Belfry voices, 15 engraved curves, 60 causeway arches, 32 floodgates, 36 clock signals, 24 Grand Chime scores, 96 Sunline deliveries, 48 Sunburst rays, 40 Eastworks streets, 140 Twinfalls basins, 112 Hanging Gardens, 112 Rain Choir scores, every connected duet, 26 Skywire cables, 78 postal deliveries, 78 Sky Bells, 126 Crown Line pairs, 66 Skybridge hauls, 99 Lantern Freight deliveries, 132 woven bands, 99 Songlines voices, 33 Procession crossings and 33 Firewatch beacons. Opening and lifts use simulation commands. Freight, charts, workshop fitting and the Crown use pointer input. Both runs start with the same direct campaign and finish the eight workshops after freight. The faster route winds during lifts and enables the governor when available.

These splits are a historical baseline through Firewatch. For the current routes through Dawn Carillon, use the campaign timelines from CI. They include the optional Rainworks returns and Highlift reservations on the active route.

| Cumulative milestone | 1 s decisions | 4 s decisions |
| --- | ---: | ---: |
| Eternal Sun | 16:09 | 16:09 |
| Crown beacon | 26:03 | 30:05 |
| Four charts and four returns | 27:18 | 32:41 |
| Four quadrants with the last six leaves fitted by hand | 30:39 | 39:08 |
| Four cam plates | 41:43 | 58:07 |
| Four production cams | 45:38 | 62:21 |
| Four relay bearings | 46:34 | 63:42 |
| Four cages | 48:01 | 65:39 |
| Four relay beacons | 50:07 | 68:40 |
| Eight musical movements | 53:00 | 74:06 |
| Four glassworks windows | 56:32 | 78:47 |
| Twelve silks | 61:57 | 93:51 |
| Three fully rigged airships | 64:03 | 99:49 |
| Twelve Skyway spans | 68:39 | 113:44 |
| Six dials | 74:15 | 124:52 |
| Three flowering beds | 78:24 | 130:15 |
| Eighteen honeycomb cells | 83:56 | 145:57 |
| Twelve lanterns | 89:25 | 158:43 |
| Twenty-four star charts | 106:44 | 186:40 |
| Frostmere’s thirty works | 118:19 | 207:08 |
| All three North Locks | 128:25 | 235:04 |
| Eighteen Gale Reach towers | 136:13 | 252:47 |
| Windglass Hall | 149:08 | 274:38 |
| Saltglass Delta | 175:06 | 311:59 |
| Prism Fjord | 199:58 | 353:26 |
| Heliograph | 208:59 | 365:18 |
| Rimeworks | 220:36 | 385:40 |
| Emberfall | 248:26 | 422:55 |
| Opal Orchard | 286:26 | 475:49 |
| Starloom | 348:17 | 552:40 |
| Astrolabes | 370:14 | 581:51 |
| Rainworks | 414:16 | 653:54 |
| Highlift | 476:45 | 722:50 |
| Crossdrive | 492:26 | 722:50 |
| Luminarium | 514:18 | 747:27 |
| Confluence | 521:32 | 760:43 |
| Belfry | 539:24 | 797:30 |
| Celestial engraver | 545:01 | 806:00 |
| North Causeway | 581:22 | 852:05 |
| Crown Weir | 603:33 | 878:20 |
| Kingdom Clocks | 625:28 | 901:37 |
| Grand Chime | 637:33 | 919:47 |
| Sunline | 649:52 | 933:20 |
| Sunburst | 670:16 | 952:50 |
| Eastworks | 717:33 | 1004:34 |
| Twinfalls | 768:08 | 1060:01 |
| Hanging Gardens | 799:34 | 1118:50 |
| Rain Choir | 828:59 | 1206:56 |
| Duets (optional) | 847:31 | 1283:22 |
| Skywire (after Duets) | 855:49 | 1292:31 |
| Night Post (after Duets) | 869:14 | 1315:29 |
| Sky Bells | ~877:26 | 1345:36 |
| Crown Line | 925:21 | 1398:26 |
| Skybridges | 946:46 | 1430:01 |
| Lantern Freight | 978:46 | 1460:55 |
| Banner Looms | 1019:02 | 1501:09 |
| Songlines | 1048:49 | 1529:46 |
| Procession | 1049:15 | 1533:05 |
| Firewatch | 1064:47 | 1547:42 |

The faster route balances each valve at the press. The four-second route returns pressure on the map. Both deliberately stall for six seconds to test recovery. The tested order is Forge → Exchange, Foundry → Mint, Quarry → Vault and Kiln → Harbor. Queueing and refund checks use the same funds as the game.

Treat these as repeatable simulation measurements. Compare with fresh playtest splits before drawing conclusions about how long it takes someone to learn each mechanic.

## Crown Line after Sky Bells

A train of 34-tooth wheels carries power from the last Eastworks street to six branches. Each of the 42 stations has three pairs. Each pair costs 65 million brass and adds 22 trade on completion. A 28-tooth driver turning a 40-tooth wheel multiplies speed by 0.7. Reversing the pair cancels that reduction. Torque changes inversely for an ideal mesh. The load at the hive includes the upstream Rimeworks ratio. A narrow drum takes four to seven revolutions of its output shaft per lift. A queued pair engages at the exact travel limit of the previous lift.

Pull a shaft ring left for Reduction, down for Direct or right for Overdrive. Only legal choices appear while dragging. If only one pair fits, tap the ring. The picker estimates settled output RPM and normal drum time from the turns required at the destination. Selecting a pair shows total demand and capacity at the North shaft in N·m after fitting. Plinth cards name the gallery pair that reaches the seal ratio from that output. A gallery outside one gear step requires a later refit. Beacon cards include the seal bonus in the payout. For a queued pair it subtracts the lifting pair’s load, then forecasts the next stage with the current governor settings. Changing the drive before handoff can change the result.

The five distinct combinations of gallery and beacon targets appear in the first five stations. A seal makes that train reusable when both targets recur. Station 6 can copy station 3, including a seal earned by refitting. A full seal route can replace 111 individual pair placements with 37 plan placements. The plan uses the latest matching station, so fitting a faster sealed plinth teaches the line that train. Each copy reserves all three pairs at 65M each and costs the same as manual assembly. Travel, reflected load, sleeve availability and payout follow the normal per-lift rules. The plan preview estimates each lift at settled speed and compares sleeve savings at 25% pickup. Cancelling refunds all unengaged pairs, even across street boundaries or after a reload.

Once the current station’s remaining gears are queued, the player can work on one following station while the plinth or gallery rises. The workbench previews a matching completed station in 3D. Trading one six-tooth step between the plinth and gallery preserves the gallery speed, beacon speed and seal. Only the plinth time changes. Forecasts use the destination turns, reflected load and governor settings. An uncommitted draft survives handoffs while the bench stays open. Reservations survive a reload and obey the same shaft travel limits offline. At most five pairs can wait behind an active plinth. The right card refunds just the three future pairs until the current beacon engages, when those three become the entire queue.

A matching sealed train unlocks a bell order before the new plinth engages. A high-speed gallery needs a smaller bell (2.1 N·m, 48 trade). The remaining galleries take a large bell (4 N·m, 80 trade). The hoist clutch accepts up to 6 N·m of input torque. Multiply the combined plinth and bell torque by the driver-to-driven tooth ratio to check it. The station input load then reflects back to the hive through the existing transmission. The second cable occupies the wide groove during that lift. The bell rises with plinth travel, turns with the first driven wheel and pays once on seating. Refunding waiting pairs drops the corresponding unstarted order. The current plinth keeps its own bell. A completed station retains its bell through seal refits.

Completed sealed stations 6–42 accept a separate maintenance lift if the original build skipped the bell. This also applies to saves created before bell orders. A maintenance lift takes the same turns and torque as a combined plinth and bell lift. The current train may exchange steps between its plinth and gallery while preserving the beacon ratio and output phase. The installed platform already covers the brass cost. The order uses the shared shaft exclusively, advances offline and pays only its bell bonus. The full set is worth 2,576 additional trade.

The six streets have 36 adjoining pairs of stations. Each street has a fixed 34-tooth gear train. Gallery travel swings the next deck up around a hinge below the rail. The next takeoff has the same speed and phase as the current input. During beacon assembly the player can reserve the adjoining plinth. Its gears and load engage at the beacon’s travel limit. Cancelling the reservation returns the full 65 million brass. At each of the five street boundaries, the last gallery raises the next street’s first platform. Six 34-tooth wheels carry the drive between streets. Tap the gold input ring during the beacon lift to stage a pair at the new takeoff. This brings the total to 41 possible reservations between stations.

The last beacon enables a preview of the first Skybridge. Both spindles belong to completed stations. The first pair of drum sizes survives a save, including a partial fit. Drawing the belt cannot spend brass or engage a haul until all 42 beacons have seated.

The gallery target is optional and awards 60 trade when its beacon lights. The final output must match the beacon. The picker rules out ratios outside the operating range and combinations that cannot finish. It marks paths that lose a seal. A player can skip both Duets and Encore.

After a beacon lights, press **V** to revisit an unsealed gallery. One transfer moves two drivers in opposite directions by one size each. Each step multiplies one ratio by 10/7 while multiplying the other by 7/10. This preserves the final output. No station can grant its seal twice. Recovery is optional. During a lift, **Refit** opens the most recent missed seal. The active station and its reserved pair keep their shaft travel and load. The camera stays on the draft when the next pair engages. Fit the seal to return to the lift, or press **V** to abandon the draft. Skybridge hauls still lock the gears.

Three replays from the same Crown Line chapter save used one-second decisions and staged all 41 adjoining plinths. The active campaign uses the third approach. The exploratory route earns all 42 seals during assembly.

| When to recover the previous seal | Chapter time | Seals | Pointer actions | Time beyond 15 s between actions |
| --- | ---: | ---: | ---: | ---: |
| Skip recovery | 47m 04.5s | 14 | 139 | 15m 41.5s |
| During the gallery lift | 46m 57.5s | 41 | 225 | 13m 39s |
| During the plinth lift | 47m 02.5s | 41 | 225 | 10m 43.5s |

The optional ring replay uses the same one-second decision policy, with all 84 gallery and beacon pairs queued during the preceding lifts. It reserves at 80% of plinth and gallery travel and 50% of beacon travel. The gold ring is a reminder. Earlier reservations are valid. Run `godot --headless --script tests/line_replay.gd` for the active baseline and append `-- --early` to use the ring reminders. The Active campaign uses the baseline.

On the same chapter save, following the reminders took 45m 21s against 47m 02.5s for the baseline. Both routes earned 41 seals. The longest pointer gap fell from 31s to 28.5s, and total time beyond 15s per gap fell from 10m 43.5s to 9m 52s.

Starting at station four, pull outward from a turning hub at or after 25% travel. Release beyond the gold ring to engage a wider drum for the rest of the lift. Each station has one sleeve. The wider groove takes up 1.5 times as much cable per turn and reflects 1.5 times the torque. The gear teeth and beacon ratio stay the same. The preview compares steady shaft speed, load and remaining time. The lift keeps the travel already wound when the governor shifts. The sleeve clears at the next station.

The single-drum route (`tests/line_replay.gd -- --early --drum`) tries each drum position in order, then saves the sleeve for each beacon. It spends one second on each pull. The queue reminder moves to 68% on widened beacon lifts. At the final station the route chooses Direct, Reduction and Direct to earn the last seal during construction. Reminders come at 68% and 54% on that station’s direct plinth and slow gallery. The same chapter save reached all 42 seals in 42m19.4s. The longest gap was 27.5s and the sum of time beyond 15s per gap fell to 5m02.5s. Set `LINE_GAPS=1` to log each long interval with shaft progress and queue state.

The Hands-on replay adds `--borrow`. Five seals allow the previous station to lend its sleeve to the gallery if it holds a seal. A refit before pickup restores the loan. Refitting after a local sleeve is already turning does not free it. A borrowed sleeve has the same travel, torque and stall checks as a local one. The player can release over the beacon ring to reserve the only legal pair for 65M. If the combined action lacks torque or brass, neither part commits. A refund affects only the queue.

With a loan available the lift bar marks 62% plinth travel and 45% gallery travel. The last station keeps its existing marks. The standard ring reminders remain in place for independent reservations. The chapter replay used 37 loans, still earned all 42 seals and took 40m58.6s. The longest gap fell from 27.5s to 26s and cumulative time beyond 15s per gap fell from 302.5s to 190s. These are simulated decisions with a one-second pull.

The plinth lift follows the reservation made during the previous beacon. Refitting here breaks up a longer interval between gestures. The 27 recovered seals add 1,620 trade. The last station has no following plinth, so its missing seal is available through the overview. The small differences in chapter time reflect when the replay samples completion.

On the chapter save, sampling every half second without decision time, the fast route takes 45m 49.5s and earns 14 seals. A route matching all 42 galleries takes 54m 59s. Both peak at 42s per lift. Run `tests/line_model.gd` for these checks and `tests/line_input.gd` for rendered shaft, phase and input checks.

## Skybridges

Every pair of adjacent Crown Line streets has five to eight rows with aligned beacons. A span starts at the output spindle of one station and ends 20.4 metres away on the next street. There are 33 crossings. None require gallery seals. Each outbound haul assembles the deck, and each return haul roofs it and starts a permanent lantern service.

Drum radii of 49, 70 and 100 centimetres compensate for the three Crown Line output ratios. The drive accepts only matching tangential speeds. Drum height alternates by street so independent belts can share a spindle. Travel is measured on the external tangent between pulleys. The lantern follows straight runs and circular wraps at the same rim speed. The drive reflects cable tension through the drum radius and the upstream gearing. A stalled shaft stops a haul, including during offline progress.

Each crossing has ten hinged bays. On the outbound pass the travelling head feeds the two leaves of a bay, which swing up around the central girder. On the return pass it raises each rigid canopy on telescoping posts. The five roof profiles follow the streets from the Glasshouse to the Winter garden. The mechanism measures the lantern’s position along the bridge, including the offset from the tangent of each drum. The latch sound and counter advance when a pair of leaves or posts seats. These operations share the original haul time.

After completing the first bridge, pull the right drum to the left during a deck haul to reserve the canopy for another 160 million brass. Tap the right drum before arrival to refund it. With a reservation, the same lantern travels around the far pulley before lifting the roof. The time spent on the arc depends on the drum radius, tangent angle and drive motion. The canopy earns 12 extra trade for uninterrupted service. Stopping to refit a wider pair can still earn more.

The first continuous return unlocks **Auto loop**. Turn it on to reserve both hauls on future launches with the widest matching drums and at least 320 million brass. With less brass, only the deck launches. Switching Auto off leaves the current reservation intact. The drive stops after each completed bridge until the next span is rigged.

Each haul costs 160 million brass. A smaller matched pair earns more trade per freight run, while a larger one earns more for express service. Every span keeps its first drum pair ready for the return. One completed haul teaches all matching pairs for that shaft ratio in either orientation, including hauls on older saves. Time estimates account for the load on the governor once the belt engages. The active campaign uses the largest compatible drums both ways. The exploratory campaign prioritizes freight, then refits for speed where possible. At the Skybridges checkpoint the two routes took about 19 and 23 minutes of simulated hauling respectively, with the extra four minutes earning 1,008 more trade.

## Crown ring

After lighting the Crown, finish a press and its matching table. Drag between the pair's map gears to cut tools. Drag the double-ringed gear to the Crown. Each pair funds one quadrant, in any order. Commissioning commits the pair until rewind and lets both machines keep their tooling once all six leaves seat. The press adds 2 N·m at the motor and the table adds 50% of base blank value.

Each leaf takes one pass of the fitted machine's stations. The first half machines the part. The second feeds it automatically. In the Crown view, drag a ready gold pin to the reader to skip the remaining feed. Active star charts take priority. The machine continues feeding while the player works elsewhere. A stopped shaft cannot cut another leaf. Rewinding clears the ring.

## Crown mill

Six 32-tooth gears connect the Crown orrery to the central carrier. Each material and plate has a fixed travel at fine feed. The 20-, 32- and 44-tooth heads draw 1.60, 1.00 and 0.73 times the tool torque at the line. A larger head can finish sooner if a small head would stall. The forecast includes governor shifts and any oil that will carry over from the current job.

Each plate takes two brass, two bronze and two steel blanks, with two slots per cutter. Buying the entire set consumes 9.6 million brass. One job can wait in the feed until the third plate adds a second waiting slot. Undo last refunds the newest waiting blank. A running cut is committed. Pausing the drive stops both the cut and all three oil pumps. A cup fills in three idle turns and reduces cutting torque by 45%. The first plate adds oil return for consecutive cuts on the same head. The second adds oil return between heads working the same material.

The third and fourth plates allow a coarser feed once an oiled pilot groove reaches 25% depth. Tapping the hub trades 50% more cutting torque for 50% more travel per turn. The estimate uses loaded line speed for both settings. Switching feed preserves the cut depth and the next blank’s travel. Both waiting blanks move with the new stop and retain their full travel. Oil can run through all three cuts when each consecutive pair shares a cutter or an alloy.

An oiled steel blank sheds shavings at 50% depth. Drag its hub to the faster idle spindle to clear the tool and reduce the remaining load by 35%, or to the slower one to press the shavings for 50k brass. Either choice leaves the shaft travel, feed pitch and queued cut unchanged. Returning a drag to the original hub cancels it. A tap still shifts the feed.

The active route queues work, oils cuts, groups alloys on the last two plates and shifts when the estimate improves. It clears the tool when that saves at least three seconds and sells the shavings otherwise. This took 10m47s, including four sales for 200k brass. The longest gap between gestures fell from 37 to 31 seconds. The scripted exploratory route fills each head in sequence without a queue or manual oil. The governor oiled 18 blanks and selected coarse feed 11 times. This reduced the time from 18m59s to 16m14s and the longest interval from 73 to 56 seconds including decision time. The assisted route oils earlier and takes 15m25s.

With the governor on, plates two through four check the oil supply at half stroke. If both idle pumps are still filling, the trip waits for three revolutions of the faster one. From plate three the governor also compares both feed times at this stop. An explicit feed choice prevents a later override, even when the player switches back to fine. The simulation splits at the same shaft angle during offline play.

Run `INDEX_FILM=/tmp/mill godot --audio-driver Dummy -s tests/industrial_route.gd` with an isolated save directory to record 375 frames at 30 fps. The replay checks nine gear contacts and all three cutter velocities on every frame, including engagement and oiling. The main route resumes from the pre-replay simulation state.

## Automatic cams

The first automation choice is how to match four presses to four tables. Each order makes the smallest batch of at least 24 pieces that uses whole revolutions of both machines. A larger batch costs more brass and raises the table premium further. One cam can run and one can wait. The queue, bypass valves and tool assignments persist across sessions and clear on rewind.

The motor integrator splits exactly when an order hands off and when it finishes. The governor compares loaded output at each boundary. Each batch costs 24,000 brass per piece. Each piece contributes one percentage point of the receiving table's base value per blank once the cam seats. The Crown spindle carries a stack of cams in production order. The table's station count determines the number of lobes.

The press charges one return stroke per half revolution. A full stroke stays available until spent or the press hands off to its table. Drag the numbered teal table to its gold press to open up to two bypass valves. Hand balancing and map returns share one set of valves. A stopped shaft cannot charge another stroke. The map markers follow the press angle.

Once the valves balance, each quarter of press travel exposes a new seat for a single insert. The first opens at 25% and the last closes at handoff. Each roller multiplies the current press load by 0.85. Each refined profile adds three percentage points to the finished table bonus until rewind. Both choices leave the required shaft travel unchanged.

The active campaign spends every insert on table value. The longest gap between gestures fell from 53 to 29 seconds, with the last cam still fitted at 45:38. In a prepared Crown replay, fitting a roller first and then refining profiles reduced the active route’s longest cam gesture gap from 53 to 28 seconds and the four orders from 231 to 219 seconds. On the four-second route the map gestures brought cam production from 455 to 254 seconds and the longest gap between gestures from 238 to 34 seconds. This comparison changes player actions. To measure the same queue left alone, run the industrial route with `--explore --unattended-cams` after Godot’s `--` separator.

## Cable works

After all four cams are fitted, each returned freight cable can carry production batches. Each terminal needs a bearing, cage and beacon. Each upgrade uses a different table from the previous tier. A table produces one batch per revolution. Each batch contains as many pieces as there are stations. The next cart picks it up and the tier advances only when the cart reaches the far pulley. Every completed tier reduces the northern line's original bearing drag by three percentage points.

| Tier | Pieces needed | Brass | Line load per terminal |
| --- | ---: | ---: | ---: |
| Bearing | 64 | 240,000 | 3.50 N·m |
| Cage | 112 | 450,000 | 4.25 N·m |
| Beacon | 168 | 750,000 | 5.00 N·m |

The governor compares the combined load at each transition. Ballast reduces an individual line's load by 60% when its returning cart arrives. A reservation commits brass immediately and takes over when both the destination and the requested cam are free. Neither a gear shift nor a counterweight arrival changes the shaft angle at which that happens.

The first, third and fifth of the six sections in each tier expose a pawl socket on the turning terminal. After sending ballast, drag a pawl from the drive end to that socket. It catches as it passes the pointer. Release to seat it or move away to cancel. Each pawl cuts another 20% of the tier’s unassisted torque requirement before the ballast multiplier. With three pawls and returned ballast the terminal draws 16% of its original load. The cam fits any remaining pawls at the end of the run. Fitting parts changes shaft speed without changing cart spacing, departure angles or reservations.

Both simulations rotate table assignments between tiers. The active route sends ballast to every terminal, fits 34 pawls and uses the direct jump between ready terminals. The exploratory route assists only the Mint and Harbor tables and fits 16 pawls. The longest gaps between pointer gestures were 27 and 39 seconds. Append `--skip-pawls` to replay the earlier strategies, which return ballast on every line or none respectively. Both routes also exercise four concurrent reservations and their offline handoffs on a simulation copy.

## Musical clock

The four relay beacons open a shared eight-beat score. Each terminal has a different rhythm. Choose where each rhythm starts so exactly one pin sounds on each beat. The first movement has three voices in place. Later movements leave all four open. Teal sockets mark rotations that leave at least one solution for the remaining voices.

Playback starts at the next downbeat and adds 6 N·m to the line. The hands follow the return pulleys for three to six turns per movement. Shifting changes the tempo. A stopped shaft holds the score in place. Each first performance adds five percentage points of the base northern trade income, up to 40% for the era. The spire replays saved arrangements without awarding the bonus again.

The continuous test checks hand position at all 288 strikes and covers invalid placements, stalls, saves, offline progress and replay. Set `CLOCK_RECORD` to an absolute WAV path and run the industrial route with `--max-fps 60` before `-s` to capture Night watch from the master bus.

## Glassworks

Each of the eight saved arrangements becomes a strip of coloured glass. A terminal fires four different strips, each costing 200,000 brass times its ring number. Drag a strip to the starting position on the window. At most two colours may line up with the previous ring. Each match adds 2 N·m to the ring's base load of 2.5, 3, 3.5 or 4 N·m. The first pane unlocks a counterweight that cuts that ring's load by 55% when dragged across the dial.

Each terminal can fire one ring and hold one more in reserve. Queued work takes over automatically. The two inner rings fire a pane every 1⅛ turns and the outer two every 2⅛ turns after alignment. A new pane seats as the hand reaches its socket. All four terminals share one drive with the musical clock. Each completed ring adds four percentage points to the base northern trade bonus for the era.

During panes one through six of the two outer rings, players can send the weight to a heat recovery damper beside its original socket. This reduces the load by 25%. The pane already firing seats on its original crossing. Later panes seat every 1⅛ turns. Moving the queued ring forward by the same whole turns preserves its orientation.

The two forecasts compare the time to finish all assigned work. They assume current motor settings, no additional inputs and steady speed between ring completions. Each time a ring finishes the forecast removes its load, engages any queued ring and accounts for the governor. The test compares both estimates against offline motor travel within two seconds.

The active route adjusts weights between orders. The exploratory route waits until all four patterns per window are assigned. The active route recovers heat wherever possible across the four windows. The exploratory route uses the shorter displayed estimate and chooses balance on a tie. Run with `--explore --unattended-glass` after Godot’s `--` separator to measure the same patterns with no weight adjustments. Both routes check saved colours against the socket order, exercise invalid drops and compare six hundred seconds offline with half-second simulation steps. The clearance check clips neighbouring mesh faces to the height of the glass, including samples of the moving zodiac pinions.

## East silk mill

Run `godot --headless --script tests/glass_capture.gd` from the Glassworks chapter save to measure both workshops together. Add `-- --single-ring --no-prep` to use individual queue forecasts and postpone fitting. Each flag works independently. The active replay fits three gear pairs at 112 panes, checks torque and brass, tries the clutch early and tests the exact last shaft crossing. Set `NORTH_SAVE_TEST=1` with an isolated data directory for a save and reload during fitting.

The mill takes colour as the four glassworks windows fill. Assigning the last score opens the trays for free fitting. The input shaft turns while the bobbins wait for the clutch. Once all 128 panes are in place, three pairs of interchangeable gears connect Harbor to the bobbins. Each pair has 48 teeth in total so all three ratios fit the same journal spacing. A 16-tooth pinion driving 32 teeth halves speed. Reverse the pair to double it. The 24-tooth pair preserves speed. Each pair reverses direction.

A silk specifies the proportions of turns on the three bobbins. Double, Half, Equal produces 2 ∶ 1 ∶ 1. Equal, Half, Equal produces the same fabric with half the load but needs twice as many turns of the Harbor shaft. The faster option depends on how much torque remains at that load. A pattern costs 250,000 brass plus 50,000 per earlier silk. The mill can run one pattern and reserve another. A completed silk shaves another 1.5 percentage points off the original northern bearing drag.

The faster test compares times with threading, reserves the next order while the last one runs, traces all twelve threads and balances the last six silks. The other route chooses the lowest load and finishes each silk before setting up the next, without threading. They spend 5:04 and 15:04 respectively in the mill. Both tests check gear centres, phase, signed bobbin travel, clearance at the Harbor connection, save recovery, offline progress and rewind.

After one silk, fitting the first pair unlocks a pattern card. Trace the numbered shafts in order and release on 3. The first gear fixes the speed scale. The other two pairs follow the relative feed ratios. An incomplete trace or overspeed leaves the gears untouched. Separately, after one wrap on the fastest reel, trace the three reel centres and release on 3 to ease that job’s load by 60%. The preview shows the change in shaft torque. Each guide feeds its own reel from the incoming side. Releasing away removes the preview without changing tension.

After six silks, the weight becomes available halfway through a threaded pattern. It halves the tension on one reel until the next handoff. The reduction in input torque is half the threaded tension multiplied by that reel’s speed ratio. Crown braid at Half saves 1.6 N·m on its centre reel and 0.8 N·m on either outside reel. The active replay’s longest interval between gestures fell from 47.4 to 27.6 seconds with the updated forecasts and weights.

The following industrial replay options each include the preceding choices. Run one at a time alongside `--explore`. These are simulated times from entry to exit with four-second decisions.

| Added choice | Flag | Mill time | Longest input gap |
| --- | --- | ---: | ---: |
| Lowest load, single orders | Default | 15:04 | 99.7 s |
| Compare steady speeds | `--silk-gears` | 13:49 | 94.9 s |
| Queue after the first silk | `--silk-queue` | 10:56 | 155.5 s |
| Thread the reels | `--silk-thread` | 7:03 | 42.2 s |
| Trace pattern cards | `--silk-cards` | 6:35 | 44.0 s |

A separate replay follows the mint underline in the Threaded column, fits every pair by hand, runs single orders and takes four seconds to react to each threading prompt. It finishes in 9:00 with a longest input gap of 39.6 seconds. Run `godot --headless --script tests/focused_route.gd -- silk --explore --silk-guide` to check that route. The table assumes a full new order and threading at the first opportunity. The live prompt uses the remaining shaft angle at steady speed, so it reflects the cost of delaying the gesture and excludes the next order.

The clutch can also carry thread through shaft 1 to all three reels. Release on reel 3 to commit a prepared order. Each order stores the Harbor angle for the first full turn of its fastest reel, measured from its own start. The motor stops integration at that angle, applies the threading relief once and lets the governor re-evaluate the transmission. An idle shaft cannot trigger it. Saving during a queued order preserves the angle.

Use `--explore --silk-draw` to repeat the single-order, lowest-load comparison with this gesture. It takes 11:15 with a longest gap of 87.7 seconds. Adding `--silk-guide` follows the suggested starting pair and takes 8:27 with a longest gap of 47.3 seconds. Adding `--silk-queue` overlaps setup and weaving, taking 5:53 with 65.9 seconds between the final commitment and completion. Add `--silk-weight` to follow the keeper prompts with a four-second reaction time. All six weights seat, the longest interval falls to 40.6 seconds and the twelve silks take 5:41.

The long gap with queueing alone spans both final orders. Threading gives the player a reason to return to each live set of reels. Card tracing saves setup time without changing shaft travel, brass, or torque.

To record a 24 fps inspection of the seventh silk, use the six-silk checkpoint left by the industrial test. Use a separate save directory for testing.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
NORTH_SAVE_TEST=1 godot --headless -s tests/industrial_route.gd
SILK_FILM="$XDG_DATA_HOME/film" godot --audio-driver Dummy -s tests/silk_film.gd
ffmpeg -framerate 24 -i "$XDG_DATA_HOME/film/%04d.jpg" -c:v libx264 -crf 17 -pix_fmt yuv420p silk.mp4
```

## Silk fleet

After twelve silk patterns, Harbor drives three docks on one planetary carrier. A 24-tooth sun drives three 18-tooth planets against a fixed 60-tooth ring for 2/7 input speed. Locking the sun and driving the ring instead gives 5/7. The ring reflects 2.5 times as much load back to the input. Auto becomes available after three completed parts and chooses by predicted platform rpm.

| Part | Brass | Carrier turns | Gross load | Direct | Tied |
| --- | ---: | ---: | ---: | ---: | ---: |
| Gondola | 350,000 | 2 | 9 N·m | 9 N·m | 2.7 N·m |
| Rigging | 550,000 | 3 | 16 N·m | 16 N·m | 4.8 N·m |
| Envelope | 800,000 | 4 | 23 N·m | 11.5 N·m | 6.9 N·m |
| Beacon | 1,100,000 | 5 | 30 N·m | 12 N·m | 9 N·m |

Each ship earns its own assistance in both manual and Auto. The rigging counterweight descends in proportion to envelope travel. It offsets half the load. The filled balloon supports 60% of the beacon load. A tied spring brings total support to 70% of gross load. The turn requirements stay fixed. The replay checks the counterweight against its guide and captures the lift at 30%, 60% and 95% with `--inspect-weight` and `NORTH_SHOTS`.

Each completed part contributes 0.8 N·m at the motor for Lift or 12% of base northern trade for Trade. The latest silk choice applies to every part on that ship. Completed ships can switch for free until rewind.

A successful spring tie trains that dock for the rest of the run. Switching to Auto attaches springs to trained docks at their current extension and rigs later lifts at departure. Returning to manual leaves the current stays in place. Training uses the last stage tied at each dock, including in older saves.

One successful spring tie now unlocks Auto immediately. Without training, landing three parts still opens Auto. The clutch stays in the player's hands. Switching to Auto selects the faster usable gear and only rigs docks whose crews have learned. In the four-second `fleet --explore --first-tie --check-arrivals` replay the first gondola was still moving when the player engaged Auto. The fleet took 147.95 seconds versus 149.95 seconds for the same row grips with Auto engaged after three parts. Both had a longest gap of 37.4 seconds.

In focused replays with four-second decisions, two Trade ships and one Lift ship, both players engaged Auto after three parts. The player who never tied a spring took 209.9 seconds with a longest pause of 52.2 seconds, down from 347.5 and 144.6 before passive support. Teaching all three docks on the gondolas took 142.35 seconds including the gestures, with a longest pause of 37.4 seconds. Compare `--explore --fleet-auto` and `--explore --fleet-crew` in the fleet replay. The one-second route with two Lift ships teaches the crew after fitting the gondolas and takes 107.3 seconds including the Skyway trials.

Pulling a ship inward to its numbered pin trains one crew. Pulling through to the center trains all loose crews with the same spring physics. In the four-second decision simulation, `fleet --explore --fleet-hub --fleet-queue --check-arrivals` trained on the gondolas and prepaid later lifts in 130.02 seconds total. The longest input gap was 25.60 seconds. In `fleet --explore --fleet-rescue --check-arrivals`, the player skipped training until the beacons. The pull cut their remaining lift from 31.4 to 23.7 seconds, finishing in 202.22 seconds overall. The earlier envelope lift had a 42.4 second gap. These replays measure consequences once the player knows the gesture. Discovery needs a human playtest.

The stationary grips also work together. Pull left to the dock number, then sweep through other numbered rows. Gold rows preview one combined tie. Release outside the targets to cancel. If any selected part lands first, the whole pull expires. The forecast uses all selected springs and includes any automatic change of gear.

In the four-second decision replay with two Trade ships and one Lift ship, the player lets all three gondolas land without springs and engages Auto. Compare `--explore --fleet-auto` with `--explore --fleet-sweep --check-arrivals`. A single sweep during rigging cut the remaining time for the last rig from 38.2 to 11.9 seconds. Auto then tied every envelope and beacon. Fleet time fell from 209.9 to 151.95 seconds including the gesture. The longest pointer gap fell from 52.2 to 37.4 seconds.

Route silk from a spool through the numbered dock or its row and release on the highlighted planet pin to attach the spring before the governor shifts. Release on the dock for the ordinary lift. The bottom bar compares both loads and estimates when that part would land with each choice. An incorrect pin or a drop in empty space cancels the order. The spring moves with the carrier and the envelope fills by volume.

The `--explore --fleet-grips` replay fits a gondola directly, then pulls the stationary Tie grip across that row after a four-second decision. It repeats this for all three docks and engages Auto. The fleet takes 149.95 seconds with a longest pause of 37.4 seconds. Tapping the grip, releasing short or on a different row, and releasing after a new part starts all leave the line untouched. The moving pin, continuous route and row grip use the same spring calculation.

The optional `--explore --fleet-thread` route uses the same silk roles and sun gearing as the ordinary exploratory route. It adds 0.75 seconds to each drag and skips the deliberate seven-second stall, since three tied beacons can turn on the ring. The fleet took 2:54 and the longest gap between gestures fell from 145.5 to 43.7 seconds. The ordinary exploratory replay deliberately stalls for seven seconds and takes 357.3 seconds.

In Auto, dragging silk to a moving dock reserves one part. A loose spring seats at the current extension and trains that crew immediately. Undo refunds the queued part and leaves the spring in place. A stale or unaffordable order does neither. The preview separates the earlier landing from the finish time of the new order.

The `fleet --explore --fleet-book --check-arrivals` replay lets six parts land without spring assistance. It orders three beacons during the envelope lifts, tries two Skyway wheels and plans a tow. Fleet time was 177.9 seconds with four-second decisions. The longest gap was 47.6 seconds during rigging. From the start of the envelope lifts onward it was 24.6 seconds.

Payment reserves the silk and its spring. The role changes and the load transfers at the current part’s exact stop. The arrival preview follows up to six stops across the three docks. During a four-second decision replay, `fleet --explore --fleet-crew --fleet-queue --check-arrivals` prepaid three parts, tested two Skyway wheels and planned a tow in 130.35 seconds. Waiting for all three beacons to reach 35% before the trial left a 41.4-second gap. The first queued beacon opened the trial earlier and reduced that gap to 25.6 seconds. The longest gap without trying wheels was 56.8 seconds. The replay checks refunds, an expired drag, delayed role changes, simultaneous landings and stalled and offline saves.

Set `FLEET_FRAMES` to an output directory for a rendered run of `tests/industrial_route.gd` to capture a six-second close-up at 24 fps. The inspection follows one planet, attaches the springs after 15 frames and records shaft angle, carrier angle, lift fraction and spring length in `motion.csv`. It runs on a copy of the campaign state.

You can tie multiple springs in one drag. Connect a teal pin to its numbered ship or row, then keep holding and catch the next pin. Releasing on the last matching target engages all the springs together. A wrong drop or a part finishing while you drag cancels the whole gesture. Each row shows the part’s load at the carrier. The footer shows how tying the selected springs changes the last arrival and the steady carrier speed.

Estimates assume no further input. A background task simulates the drive up to each landing, including automatic shifts when the load drops. The HUD requests a fresh estimate every quarter second and discards previews for other gestures. Run `godot --headless --script tests/focused_route.gd -- fleet --explore --check-arrivals` to compare predictions against 100 ms simulation steps. Omit `--explore` for the Auto route.

The fleet replay also compares copies of the same three-beacon lift after stall recovery. At quarter-second resolution, the exploratory lift took 56.75 seconds without springs and 44.25 with all three tied. This comparison excludes time spent dragging.

## Skyway

With all three roles assigned, the first beacon that starts from the queue drives the inlet assembly. Without a queued beacon, the slowest beacon drives it. The support rises over the first 15% of travel, then each 32-tooth wheel takes another 10%. At 35% the player can mesh a trial wheel. Its speed follows the actual shaft while the hoist remains disengaged. The wheel and launch plan survive saving and offline progress. Pulling the fleet grip while beacons rise plans a tow. Fitting the wheel face instead resets the choice to solo. After all three beacons land, tap the seated hub to pay for the previewed lift. Dragging the mounted wheel’s fleet grip after landing also pays and launches all three ships. A drag begun during the trial stays free even if the last beacon finishes before release.

With four-second decisions, compare `fleet --explore --fleet-sweep` with the same run plus `--trial-tow`. Testing the large solo wheel and small fleet wheel as soon as the trial opens reduces the longest gap between actions from 37.4 to 25.6 seconds. Both complete the fleet in 151.95 seconds. A separate copy finishes the beacons offline, tests an underfunded tap and verifies that a paid tow preserves wheel phase.

Use `--no-trial` in the fleet replay to compare the direct purchase route. From the same Silk fleet save, testing 48 then 16 teeth reduced the longest gap between inputs from 39 to 26.8 seconds. Both runs took 126.1 seconds through the fleet.

The twelve spans are the first specialization challenge. A chosen gear remains part of the bridge. It sets both hoist speed and span length. The output gear seats only when the player connects it after the lift. Each 32-tooth output restores the original shaft speed and direction.

| Hoist | Span length | Speed and reflected load |
| --- | ---: | ---: |
| 16 teeth | 4.8 | Twice the input |
| 32 teeth | 6.4 | Same as input |
| 48 teeth | 8.0 | Two thirds of input |

Each span carries one, two or three shops in order of wheel size. Seating a market output costs 120,000 brass per shop, lights the windows and adds 0.01 per shop to the northern trade multiplier inside the trade formula. This scales with the trade factor and current gearing. The card quotes the marginal brass per main shaft turn. A free output restores the same speed. Before the terminus, each closed bay lends a counterweight that removes 20% of the next lift’s original load. A wide span can support 60%. The engine applies ship and harness factors to what remains. After the lift, the weights stay at the bottom of their guides. Opening shops later preserves the original rig. Lifts already in progress on older saves keep their original load. Completed bridges, including older saves, can open all remaining shops at the terminus for the same unit price. A trial or a raised pier alone earns nothing.

Each Trade ship cuts wheel prices by 20% of list price. Each towing Lift ship removes 30% of the remaining load, compared with 12% for a towing Trade ship. Linking three ships removes another 58% of the remaining load. Players can refit ships for free even during a stall.

The faster route starts with one Lift and two Trade ships, then changes one Trade ship to Lift after six spans. It compares hoist rpm with all three towing, sends the ships one at a time and joins their lines when possible. The four-second route tries each wheel in turn, then uses large wheels and only tows when needed to start the lift. Both routes measure the time to afford each wheel. A choice that minimizes lifting time can still lose time waiting for brass.

### Comparing airship roles

After the third span, hold a ship over the bridge to preview a change between Lift and Trade. Release on the ship to keep it or away to cancel. Each fully built Lift ship supplies 3.2 N·m of motor stall torque. Trade ships increase income as well as lowering wheel prices. Roles persist beyond the bridge. Once Crown reaches the top, players can refit the ships again before connecting the output. The Silk fleet screen remains available.

The fleet grip includes time to earn the purchase price and time to raise the span. The forecast runs on a copy with current roles, income, acceleration, governor, ballast and harness. It assumes an immediate fleet launch when affordable and no additional winding, refits or manual linking. Solo estimates show lifting time only.

Run `godot --headless --script tests/focused_route.gd -- skyway --check-harness --bridge-refit` to compare all three wheels with two fleet setups on nine spans. The replay uses a separate copy with 800,146 brass to reproduce the campaign shortage. It checks purchase and landing times, cancellations, save recovery and restoration of the original balance.

### Skyway harness and lift inspection

After a solo launch, each available ship has a numbered tow ring. Draw through one or more rings in either direction and release at the moving pier. All selected lines take the load at the same shaft angle. A full formation uses the harness if learned. An untrained fleet can link the beacons once it arrives. An incomplete or cancelled drag costs nothing, and the upper stop rejects late drops.

The four-second `skyway --explore --check-harness` replay uses the first three wheel sizes in sequence and continues on 48 teeth. Its solo route calls for help only on stalls. With `--tow-rings` the player calls all three ships after each solo launch and teaches the harness in flight. This includes the benefit of towing and training together.

| Route | Twelve spans | Longest pointer gap |
| --- | ---: | ---: |
| Market after Landing, tow on stall | 13:50 | 114.95 s |
| Counterweights, tow on stall (`--free-output`) | 7:31 | 46.20 s |
| Market after Landing, gather the fleet in flight | 6:26 | 29.65 s |

These are scripted decision gaps. Seven exceeded a minute on the first route and none did on the other two. The counterweight replay opens all 33 shops together at the end. It samples pulley phase, strand endpoints and the falling weight against actual screw travel. Set `NORTH_SHOTS` to an output directory in a graphical run to capture the sixth hoist at 10%, 50% and 90% of its stroke.

Each wheel has a solo launch and a fleet grip. Tow 3 calls the ships with separate lines. Training all three spring crews at Silk fleet or completing one linked span upgrades this grip to Linked until rewind. The grip forecasts the current formation at the current drive ratio. A lift with three untrained ships leaves them at the upper stop until the output wheel seats. Linking there teaches the next launch without cutting any turns from the completed lift.

Completing a span with three linked ships also teaches the original bearing-to-hook gesture until rewind. On subsequent spans, drag a gear through its bearing to the outer Tow marker to start with the fleet. Only the gear costs brass. The estimate uses current ship roles and governor settings. It divides required turns by the steady hoist speed, so acceleration and the time spent fitting ships by hand can change the actual time.

While towing, drag from either outer ship through the centre to the other end. The first tie is visible after crossing the centre. The second appears at the last beacon. Both remain previews until release on that ship. Releasing elsewhere removes both ties without changing the load. The live hoist speed follows the shaft through acceleration and gear changes. Time estimates use the remaining turns at steady speed.

Run `godot --headless --script tests/focused_route.gd -- skyway --check-harness` to build the fleet and check all twelve spans. The replay checks both drag directions, cancellation, attachment positions and the 58% load reduction. It projects three wheel sizes at every bearing, checking the fleet at both ends of the lift against the HUD and the largest drum silhouette. It samples screw rotation over 1/120 second and compares it to the mean of the live speed readings at either end of that step.

The lead screw turns with the chosen wheel for the specified number of revolutions. Its pitch is four world units divided by the number of turns. The carriage rises by one pitch per revolution. At the upper stop a clutch separates the screw from the wheel so the next axle can run without driving the carriage farther.

For four-second decisions use `--explore --fleet-thread` with `tests/industrial_route.gd`. Add `--sky-harness --wide-spans` to keep the same gear choices while linking the fleet on span three and recalling it thereafter. Remove `--wide-spans` to compare the fastest linked gear at each subsequent bearing. The harness gesture takes an additional 0.75 seconds in the replay.

| Four-second replay | Skyway duration | Longest pointer gap |
| --- | ---: | ---: |
| Ordinary lifts | 13:55 | 114.95 s |
| Linked fleet, same gears | 6:16 | 31.20 s |
| Linked fleet, fastest forecast | 5:02 | 27.95 s |

The following timings predate the counterweight option. The focused replay measures the twelve spans alone with four-second decisions. All rows use `godot --headless --script tests/focused_route.gd -- skyway --explore --check-harness` plus the listed options. The first two use the same gear sequence and fleet training. The last two select the quickest fleet forecast at each bearing.

| Options | Skyway duration | Longest pointer gap |
| --- | ---: | ---: |
| `--fleet-thread` | 13:55 | 114.95 s |
| `--fleet-thread --sky-dispatch --wide-spans` | 5:50 | 31.20 s |
| `--sky-dispatch --sky-dock` (learn after landing) | 4:27 | 22.20 s |
| `--fleet-crew --sky-dispatch` (trained at the docks) | 4:22 | 22.20 s |

The trial at the first bearing remains free when a beacon finishes during a drag. Once the beacons seat, only the mounted trial wheel has an active fleet grip. Switching wheels still costs nothing.

Set `SKYWAY_FRAMES` to an empty output directory during a rendered campaign check to record the first lift at 24 fps. The inspection uses a copy of the campaign state. Its `motion.csv` records shaft, drum and screw angles in radians and the carriage height relative to the upper stop. Recording continues for one second after arrival to check clutch disengagement.

## Rose lathe

The last Skyway wheel drives a carriage around a fixed 48-tooth sun. Four rolling wheels offer distinct combinations of petals and orbits. If the rolling wheel has T teeth, the pen turns 1 + 48/T times per carrier revolution. The trace closes after T/gcd(48,T) carrier turns. The pin can sit at 32%, 55% or 78% of the pitch radius.

| Teeth | Petals | Orbits |
| ---: | ---: | ---: |
| 18 | 8 | 3 |
| 20 | 12 | 5 |
| 28 | 12 | 7 |
| 30 | 8 | 5 |

Four cuts make one dial. Each Power dial adds 2 N·m to the motor. Each Bearings dial removes 8% of the northern line’s pre-dial drag. The first four Bearings dials also oil one more cut at the beginning of each new plate. Manual or automatic oiling reduces the current cutting load by 54%. Reassigning dials changes motor and drag immediately. Oil already applied stays on the current cut.

The fast route oils by hand and assigns the first two dials to Bearings. The slower route starts with Power and leaves oiling to later Bearings dials. The routes also differ in fleet allocation, governor use and time between decisions. The measured difference includes all those effects.

## Conservatory

Three pumps share the Skyway drive. Their crankpins are spaced 120 degrees apart. Each double-acting cylinder delivers one unit of water per full turn. The simulation measures both strokes using the slider position. Closing a valve halfway through a stroke leaves the delivered volume in its original bed. The torque calculation uses the average load over a turn. When a flower opens, the drive recalculates the load at that shaft angle, including during offline play.

Each pump uses two lathe dials. A Power dial still contributes 2 N·m at the motor. Fitting Bearings on the first dial continues to the next flower automatically. Fitting Bearings on the second reduces that pump’s load by 25%. The lathe benefits also remain in effect. A gold Auto dial identifies a pump feeding its last bud. Reclaim the three dials individually for up to 6 N·m. The final Iris cylinder now needs 6 N·m before venting or Eco, down from 8. The water volume and stroke limits are unchanged.

A valve can vent at 25% full, reducing the flower’s back pressure by 54%. Each flower returns 45% of its water in a cup. Drag a cup to see the room in each other bed. Dropping it directly fills one bud and spills the excess. The Split target sends excess to the third bed, up to that bud’s capacity. One cup can open two flowers. A flower cannot refill its own bed.

After three flowers open, the teal latch offers extra cylinders for a vented bed at least half full when the projected gain in total flow exceeds 5%. The calculation considers both clutches under automatic control. Hold to preview flow and drive torque. Release to engage. If another flower opens before release the pump checks the new load and cancels an obsolete offer. A gold latch returns the pump to its original setting. Blooming or rerouting also restores the original setting. Picking a cylinder count in the side panel makes that count permanent.

Once fifteen flowers are open, a teal arrow suggests moving an idle pump from a finished bed to another line. The bed must still need at least five units and the extra pump must raise combined flow by more than 5% after accounting for the load on the shared shaft. Drag an idle pump over a working bed to compare flow and torque before release. If only one bed remains and a cup would spill more than a quarter of its water, the game suggests keeping it for the next bud when the pumps can finish the current one.

Run `godot --headless --script tests/industrial_route.gd -- --hands-on --pattern-card --hoists --plan-streets --link --borrow --comb --guide --trade-garden` to carry the two Crown refits through the lathe and Garden. This route switches back to Lift before leaving the bridge. Sharing pumps and keeping one cup brought the Garden from 266.17 to 236.17 simulated seconds. The longest gap between gestures was 27.5 seconds. For visual inspection, use a rendered session with `NORTH_SHOTS` set to a directory and `NORTH_ONLY=spare0,keep,tandem1,tandem2,garden` to limit saved screenshots.

Run `godot --headless --script tests/focused_route.gd -- garden` for the original route that uses fixed-gear hints for the final three buds. Append `--latch` for temporary settings. Both start from the Atlas chapter with the Atlas, Apiary and Conservatory removed and the six dials reset to their positions on leaving the lathe. This isolates watering decisions from earlier campaign choices. The baseline took 230.67 seconds with a maximum gap of 29.5 seconds between gestures. The second route used ten temporary settings and took 228.67 seconds with a 25.5 second maximum gap. Both made seventeen transfers. The full campaign keeps the original strategy for comparison.

The active simulation changes cylinder counts, vents 18 flowers and splits eight of its 17 cups. The exploratory simulation leaves the pumps at one cylinder, vents 17 flowers and splits six of its 16 cups. Both use Auto and Eco. Append `--unattended-garden` for the earlier automatic route that leaves all three pumps running without further intervention. An unattended interval can cover several visible flower openings.

## Apiary

The Conservatory’s last wheel drives a clutch. Each of eighteen routes visits distinct flowers in any order and ends at the dock. One carriage revolution covers five world units. Each landing, including the return, costs another 0.21 revolutions. The gold budget rounds the shortest round trip up to the next half turn. Each gold cell reduces the load of every subsequent flight by 1.2 percentage points until rewind. All cells can be completed without gold.

The unloaded bee starts at 3.2 N·m. Each successive request adds 0.42 N·m and each flower visited adds 1.8 N·m until the bee returns. The three pairs multiply both output speed and load reflected to the input by 0.6, 1 or 5/3. The governor controls the upstream shaft. Players select the flight pair themselves and can preplan one more flight.

The fast route traces shortest paths, allowing 0.35 seconds per stop in addition to decision time. It queues work and shifts toward the highest predicted speed. The slower route selects flowers individually in bed order, sends one flight at a time and shifts down on a stall. Timing ends at the last return and excludes optional retries. The checks compare all three visible gear pairs with shaft motion, disconnect the drive, reload a queued flight and compare offline travel with quarter-second steps.

## Lantern Arcade

The bee can replay the saved routes once all eighteen cells are filled. Each lamp calls for a mix of three flowers. The first recipe takes one cell. The next four take two distinct cells each. The last seven take three each. The same cell can be used again in a later recipe. Different combinations visit different numbers of stops per flight, so the route length and peak load depend on both the original recordings and the combination chosen here.

Each finished lantern provides one assignment. Auto shift chooses the fastest predicted flight ratio at landings. Reserving a lamp for the queue adds one full recipe of storage, up to three. Unassigned lamps reduce carriage load by four percentage points apiece. Reclaiming a slot requires it to be empty. Dragging the charged lamp to the growing one reduces that flight’s remaining load by 32%. These effects multiply the Apiary efficiency bonus.

The board highlights only cells that occur in a complete recipe with the current selection. A lit lamp remembers its cells. Dragging its violet ring to a matching cell reserves that flight’s 32% assist at dispatch, including after a save. One flight per recipe can carry this link. It uses the same load reduction as a manual assist and cannot stack with it. The original Apiary recordings are unchanged.

Both baseline simulations use the same cell combinations and turn on automatic shifting after the first lamp. The fast route keeps one queue slot and assists 29 flights. The exploratory route sends one recipe at a time without assists. The timing difference includes their original Apiary paths, gear settings and decision times. Tests verify all 18 gear contacts, the glass seating at both ends of its stroke, save continuity, a stopped shaft, offline operation and rewind.

Run `godot --headless --script tests/focused_route.gd -- arcade --explore` to replay the Apiary and the 12:46 baseline. Append `--lamp-relay` to prioritize a reusable route, then minimize total recorded turns among those combinations. With one queue slot, eight reserved flights and 17 manual assists, the same four-second decision budget gives 8:38 in the Arcade. The longest gap between gestures drops from 73 to 32.5 seconds. This measures the combined strategy. The choice of cells also changes travel distance and load.

## Star Atlas

The Arcade’s rear row drives three idlers and a 12-tooth pinion. Its 48-tooth output carries three pinions on one shaft. The driven wheels rotate freely under clutch sleeves. Only engaged arms advance. The sky plate records each alignment with a constellation and a light on the rim.

| Moon | Pair | Input turns per orbit | Load reflected to the clutch |
| --- | --- | ---: | ---: |
| Ember | 24 → 36 | 6 | 5.67 N·m |
| Tide | 20 → 40 | 8 | 7.75 N·m |
| Iris | 12 → 48 | 16 | 8.25 N·m |

Add 1.5 N·m of shared drag to the engaged loads. Each spare key takes 22 percentage points off that total. The Apiary clutch then trades speed for torque. An assigned key releases one arm precisely at its target. The alternative is a manual catch in the last 1.35 input turns before crossing a target. The drive recalculates the load and automatic gearing at the actual disengagement angle. A stroke ends early if its last arm releases.

In a direct orbit pull, the lead moon can travel 1, 2, 4 or 8 turns up to its target. Selected shorter arms limit the available stops until a brake or a timed join can protect them. After chart five an unbraked arm needing fewer turns waits to engage. For example, a two-turn moon joins a four-turn pull after two turns. A fitted brake instead carries the arm for the first two turns. An unselected arm can still join mid-stroke. The sun control allows overshoot and manual catches.

After eight completed charts the sun can hold one more stroke. Only moving arms with more turns left than the drive has remaining can continue. At the handoff the clutch recalculates load, brake stops and late joins. A pull can replace the plan and tapping the sun clears it. Neither operation spends turns or changes the current stopping angle. The plan survives a save and expires with the chart.

The preview recalculates the gear ratio and reflected load at each scheduled engagement and brake. It displays the smallest torque margin as a required/available pair. Estimated time assumes steady speed between changes and no further intervention.

Run `godot --headless --script tests/focused_route.gd -- atlas` with the following options. Times include navigating from the chapter fixture. The direct route allows another 0.6 seconds for each drag.

| Strategy | Options | Decision | Strokes | Turns | Time |
| --- | --- | --- | ---: | ---: | ---: |
| Single moon, spare keys | `--explore` | 4 s | 122 | 368 | 27:58 |
| Direct pulls, 36 scheduled joins | `--explore --orbit` | 4 s | 55 | 213 | 17:27 |
| Direct pulls, 28 strokes queued | `--explore --atlas-carry` | 4 s | 55 | 213 | 15:03 |
| Sun, brakes, 31 mid-stroke joins and five catches | Default | 1 s | 55 | 213 | 14:09 |

The queue replay begins planning halfway through a stroke at the earliest, with four seconds between decisions and 0.6 seconds per drag. Its 95th percentile gap between gestures is 22.7 seconds, down from 30.2 for the direct route. The longest remaining gap is 35.7 seconds during chart eight, before the queue unlocks.

These focused runs use the same starting equipment. The cumulative campaign table above records historical playthroughs.

## Frostmere

Chart 24 opens six terraces of frozen machinery driven from the Atlas. The first restored mill keeps the transmission running between routes. Each restored work adds 0.16 N·m of steady demand and increases northern trade income with shaft speed. A disconnected drive stops the train.

Choose how to use three Atlas keys between routes. Each link adds one site to a route. Each insulation key cuts 14 percentage points from the required turns. Each spare cuts 18 percentage points from heating torque. Sites later in a route need 9 percentage points fewer turns per preceding site.

- Kilns reduce heating turns by 3.6 percentage points each.
- Mills reduce heating torque by 3.2 percentage points each.
- Split the seam from 18% to just under 92% thawed. This preserves progress, cuts heating torque by 36% and removes 28% of the remaining turns plus 2.5 percentage points per restored Baths.

Every restored site bordering unheated ice can also feed an adjacent route, including a queued one. The supplier does not consume a route slot. This is an extra multiplicative benefit on top of the valley upgrades. Kilns multiply input turns by 0.86 and mills multiply heating load by 0.82. Baths split each seam automatically at 50% progress for the first Baths, then 3.5 percentage points earlier per additional Baths down to a 20% floor. The split happens at the corresponding shaft angle, including offline. A manual split supersedes it.

While tracing, the preview includes new kilns, mills and baths from preceding stops and from any route already heating. Peak heating load is the maximum demand of the heater before the clutch ratio. The live clutch reading also includes the running works and gearing. The preview assumes no intervention, so a manual split can save extra turns.

Run `godot --headless --script tests/focused_route.gd -- frostmere --explore --heat` to follow the Atlas handoff, use the default keys, and test six kiln routes, four mill routes, five Baths routes and the initial unassisted route. Six routes enter the queue. Nine seams open automatically, 21 by hand. This takes 12:29 with four-second decisions. The replay compares each turn and load preview with a simulation and checks the disconnected drive, handoff, automatic splits, cancellation and offline progress.

A timed bath split opens one steam outlet until the current site thaws. Choose an adjacent frozen work, including a later stop or queued site, to reduce its required turns by a quarter. The heat stays with the bearing. Cancelling the queue leaves it in place. The visual thaw advances over one input turn or the remaining travel of the current site, whichever is shorter. The recipient's rotor stays still until its own thaw finishes. A manual split trades that opportunity for an earlier reduction in load.

Append `--steam-recovery` to the heat replay to use six outlets on the same 16 routes. With four-second decisions and 0.4 seconds per transfer, the replay takes 11:52. Its longest gap between gestures is 25.25 seconds, down from 58. Add `--heat-log` to record site, source, seam state, queue and the time of the last input at each change.

Use `--steam-valve` in place of `--steam-recovery` to switch on Auto steam after the first transfer. Five manual and two automatic transfers bring this route to 11:45. The longest gap between gestures grows to 46.75 seconds, so automation is opt-in. Both replays compare the displayed turns saved against simulated shaft travel with and without preheating.

The faster simulation starts with three-site routes, queues a second route, trades one link for insulation after nine sites and splits every seam. It completes 15 routes in 11:35. The exploratory simulation keeps two keys spare and runs 30 single sites without splitting in 20:19. These are scripted times. Human playtime remains unmeasured.

## North Locks

Six lifts at each of three gates reuse the thawed valley as a routing puzzle. Choose a gate, then trace through its numbered stations in order. Each lift limits the route to 7–13 sites. A bounded search filters out moves that would strand a route. One other gate can be queued. It draws power only when it starts.

Each West lift trims five percentage points from lift torque. Each Crown lift trims 4.5 percentage points from required turns. Each East lift adds 0.25 to the northern trade multiplier alongside the other workshop bonuses. Each mill on the chosen route reduces lift torque by 6.5 percentage points. Each extra site costs one base turn.

A valve accepts a tap between 16% and 92% of its segment. Opening it trims four percentage points from the lift load and saves 78% of the remaining turns divided by the number of segments left, including the current one. The valve remembers its timing on every later route in the era. At the lift stop, the water seats the other outlets for future visits. This happens before a queued lift starts and gives no retroactive relief or pressure. Automatic opening at 20% of the segment is a shaft event. Speed changes, offline catch-up and queue transitions use the same event.

The active simulation alternates Crown, West and East, queues lifts and teaches 26 valves in 8:51 with 35 pressure assists. The exploratory simulation finishes East first, then Crown and West, and taps out each route without early valve assistance in 17:30. These policies vary several choices together. The times measure the combined effects.

**Show pipe** compares completions of the current draft. The first minimizes unassisted pump turns including automatic valve openings. Starting torque breaks ties. A queued preview includes the preceding gate reward and newly seated outlets. Only a continuous drag from Go along the displayed route sets the cam during construction. Releasing early keeps a partial pipe. The travelling cam still opens each new valve at its shaft position.

The focused `locks --explore --lock-plans` replay taps along suggested pipes and finishes in 17:25. The `--lock-thread` variant traces them in one stroke and uses 37 pressure boosts. It finishes in 14:29 with a longest pause of 35 seconds. Each replay checks 58 route forecasts against simulated valve trips, including queued lifts. These are scripted times with no extra reading time for comparing alternatives.

Drag the reusable cam from the pipe inlet to the next untrained valve to set it before the pulse arrives. It triggers at the same 20% shaft position as a trained valve. A drop during the manual timing window opens the valve directly. Recall an armed cam by tapping it. Setting or recalling it early consumes no turns. A brass collar stays on each trained spindle.

Use the Raising bar to return to a moving lift without losing a partial route. Resume brings back the pipe and its next hint. The draft lasts until you clear it, start a different route or leave the session. The cam preview compares pump turns left with and without the selected route. Both include all trained valves, including any beyond the end of a partial sweep. The preview assumes no intervening input. If the pulse overtakes a drag, the expired sites fall off the front of the route. No valve behind the pulse earns training.

Run `godot --headless --script tests/focused_route.gd -- locks --explore --lock-cams` for the East-first route with early cam placement and pressure assistance. The replay checks the next socket every second and spends 0.55 seconds on each cam drag. It trained 26 valves and used 33 charges in 14:51. The longest input gap was 34 seconds. It also compares each preview with the actual change in the shaft stop on a simulation copy. Omit `--lock-cams` for unattended lifts.

Use `--explore --lock-chain` to repeat the East-first route with 0.32 seconds per ring. Trace the untrained valves in order, then release to set the travelling cam. A completed chain frees the pressure gear once both neighbouring handles are clear. The cam still waits for each shaft event, including when the game is closed. Recalling it cancels only future stops. The display totals the turns actually saved by opened valves, excluding pressure boosts.

The linked route trained the same 26 valves in ten drags and spent 39 charges, eight while the cam was travelling. It took 14:26 with a longest pause of 34 seconds. Seating outlets on completion cut the unattended replay from 27:56 to 17:30. Pauses above one minute fell from 14 to three, and the maximum fell from 138 to 86 seconds. Single drops and linked routes both cap the longest measured pause at 34 seconds. The main benefit of linking is fewer trips to the inlet.

Run the same route with `--explore --lock-hold` to leave every charge unused or `--explore --lock-guide` to choose the shorter forecast. The estimate follows the motor until the current gate rises, including scheduled cam trips and automatic shifts. The replay checks each forecast by advancing a separate copy to 0.01 seconds before and after the predicted finish. It also tests a queued second lift and a disconnected clutch.

| Linked route | Lift series | Longest input gap |
| --- | ---: | ---: |
| Hold all charges | 15:52 | 67 s |
| Alternate Load and Turns | 14:26 | 34 s |
| Choose the shorter time | 14:20 | 34 s |

The guide chose Load 23 times and Turns 16 times. Most of the benefit comes from using pressure at all. The replay compares unrounded estimates. The game leaves both handles equally marked when the displayed times tie.

### Priming another gate

After two lifts, a charge can go to a different unfinished gate. Its next start consumes the reserve and multiplies that lift’s pump demand by 0.75, including subsequent valve relief. No shaft angle or current load changes during the transfer. Starting an intervening gate leaves the reserve untouched.

Compare `--explore --lock-rotate` and `--explore --lock-prime`. Both rotate East, West, Crown six times, link 26 valves in eight sweeps and alternate Load and Turns by charge number. The second route sends a late charge to the next gate when fewer than three more valves can open. The first run spent 41 charges in 13:26. The second spent 42, including 15 transfers, in 12:19. The longest input gap was 17 seconds on both routes.

## Gale Reach

The central lock drives a common shaft through twenty spur meshes. Each of eighteen towers takes one to three interchangeable gear pairs. The gears in each pair have 72 teeth between them, keeping their centers 3.6 units apart. Shafts on neighboring towers use staggered heights for clearance.

The ratio of a pair is driver teeth divided by driven teeth. Each mesh reverses rotation. Multiply the ratios to obtain rotor speed relative to the input. Multiply rotor torque by the ratios downstream of an intermediate shaft to predict its load. Moving a reduction toward the rotor can protect that shaft without changing the overall speed.

A tap on a fitted pair exchanges the driver and driven gears. A drag between two numbered slots exchanges their positions. Holding a number previews a flip and leaving its tap radius cancels that preview. **Suggest a move** searches from the installed draft. For equal numbers of edits it prefers swaps and flips over replacements. The winch replay checks all 1,758 drafts across 18 towers, verifying that each sequence reaches a valid train and no legal edit can shorten that sequence by more than one step.

Each lift needs five to nine rotor turns. A queued tower starts from rest at the previous lift’s final drive angle. The player may trim the sail after 10% deployment to reduce the rotor load by 65%. Trimming preserves angular progress. A finished train adds a steady 0.11 N·m of rotor demand reflected through its ratio, with an equivalent bonus to the northern trade multiplier.

The active simulation chooses the fastest valid ratio, queues two lifts and trims all 18 sails in 7:48. The exploratory run chooses the lowest ratios, waits for each lift and leaves the wind unused, taking 17:43. The solver verifies at least one solution for each tower. Neither strategy establishes the fastest possible completion time.

After trimming a sail, the player can shift at 45% deployment. The outer drum winds twice the cable per revolution and doubles the trimmed lift load to 70% of the original. Shaft ratings still cover this load. The governor can change gearing under the new load. The comparison above the active tower predicts remaining time at each settled speed and shows the proposed drive load and capacity. Pull up for the outer drum and down to return. The original rotor angle is saved independently from the remaining lift travel. Every new tower starts on the inner drum.

Run `godot --headless --script tests/focused_route.gd -- gale` for the standard route. Append `--hoist` to shift whenever the predicted lift rate improves. Both runs start from a temporary copy of the Delta chapter with Windglass Hall, Gale Reach and the Delta removed. The standard route took 467.68 seconds with a 38.48 second maximum input gap. Shifting on all eighteen lifts took 409.12 seconds and reduced the longest gap to 18.48 seconds. The full campaign retains the standard route for comparison. CI also tests all six manual drive combinations at each shift, including coasting to rest, restarting and resuming saved travel.

The gold grip above the gear tray controls the active lift while the player works on the next train. Drag toward the teal mark to trim, then up to shift when the estimate favors the outer drum. The dim arrow allows a manual override. Run `godot --headless --script tests/focused_route.gd -- gale --explore --winch` to compare the same low ratios and sequential lifts with both assists. The replay trims all eighteen sails and shifts all eighteen hoists in 11:36, with a longest pointer gap of 22.4 seconds.

Run the same replay with `--rig` in place of `--winch` to set the first seven sails with a 0.45 second pull immediately after starting each lift. The replay still allows four seconds to choose each gear and each launch. Wind takes the load at 10% of travel. From tower seven the fitted cam checks the outer drum at 45%. Dragging the last eleven rotors sets their sails while submitting the trains. The simulation splits the drive at both angles, including when a save resumes offline.

The sequential prototype with early rigging and the cam took 11:27. Overlapping gear fitting with the previous lift brought that to 8:16. The longest gap between gestures was 54.08 seconds while the final queue ran. When all remaining sails are prepared, the camera follows those lifts into the Windglass Hall handoff. Tapping a rotor keeps manual trimming available.

Run `--explore --pipes` on the same Gale Reach fixture to prepare the first two Windglass stops. Six seconds into each of the last two lifts, the replay rigs Bass from tower 13 (2.00 air per turn, 5.60 N·m) and Reed from tower 16 (1.40 air per turn, 4.76 N·m). The longest pointer gap drops from 54.08 to 32 seconds. Both routes take about 8:16 to raise the ridge. The first pump takes 4.5 turns after the last lift and the second takes about 7.86 turns after the first. The replay checks the active and queued pipes, individual pump loads, single-stop and two-stop offline completion, save restoration, disconnection, replacement and cancellation.

To inspect the completed gears at 30 fps, run `GALE_FILM=/tmp/gale godot --audio-driver Dummy -s tests/industrial_route.gd` in a test profile. The last eight seconds produce 240 JPEGs while the test checks gear contacts, shaft velocities and rotor travel every frame.

## Windglass Hall

After Gale Reach, press **U** to route the eighteen towers into an organ. The first three chords teach one rank at a time. Six pairs teach balancing, then nine triads use the entire instrument. Each finished chord adds 0.12 to the northern trade bonus term. All eighteen keys remain playable when the last pipe rises.

- Each tower pumps one unit of air per rotor revolution. The installed ratio scales both flow and reflected load. Bass, Reed and Flute draw 2.8, 3.4 and 4.1 N·m at the rotor. Air delivery stops at zero shaft speed. Releasing a stop preserves delivered air.
- Once a pipe has half its air, tap the gold wheel to hear the note and tune that rank. It draws 18% less torque for the rest of this chord, including pumps you reroute to it later. The air requirement and pump displacement stay the same. Tuning is optional.
- Each rank closes independently when full. Up to three pumps that supplied the most air must rest for the next chord. Prepare unused pumps for that chord in advance. They take no torque until the handoff, which also works offline.
- Start with two stops and gain a third after the first three chords. Earn a pin every three chords through chord fifteen. When all stops are released, drag gold pins between Relief, Stops and Returns. Fit up to three extra stops or three automatic returns per chord. Each return redirects one freed pump to an unfinished rank. A preview leaves the drive unchanged. Moving a pin cannot remove capacity reserved for the next chord. Every spare pin reduces pump load by 11 percentage points.
- The active simulation queues eight handoffs, alternates automatic returns and extra stops, and tunes all 42 pipes. It makes 64 manual assignments plus 24 automatic returns in 12m55s. The longest gap between gestures fell from 73.4s to 32.4s. The exploratory route leaves pins spare, uses one stop per rank and makes 42 assignments in 21m51s. The routes also differ in installed tower ratios and decision time.

### From the ridge to the first pin

The `gale --explore --pipes` replay continues past the Hall entrance with Bass running and Reed queued. It drags a free stop onto Next Flute while Reed plays and tunes each of the three pipes. On this route the first pin and third stop unlock 69.75 seconds after entering the Hall. Moving the new pin from Relief to Returns lets one pump fill Bass and then Reed on chord four. The replay verifies that handoff offline and also tests the alternative of preparing two stops during Flute.

### Playing a pin

In the same replay, Bass leads chord four in 28.15 s with Relief (two pumps, 9.22 N·m), 25.22 s with Stops (four, 19.04 N·m) or 37.27 s with Returns (one, 5.60 N·m). Giving Reed the fastest tower instead takes 33.36 s with Relief. These forecasts assume no further intervention. The replay checks all six combinations against 0.1 s simulation steps, including which towers rest next.

Run `godot --headless --script tests/focused_route.gd -- organ --explore --arrange` to rotate among fitted pins after the first three manual connections. With tuning and cranks this took 831.72 simulated seconds for all 18 chords, including nine automatic returns. The longest interval between inputs was 29 s. The suggested individual stops route is still faster for players who enjoy hand wiring.

### Earned keyboard

Each completed chord unlocks its numbered key in the side view (**V**). Each key plays all of its original notes. When a rank is receiving air, a matching note from the same rank tunes it for 18% less pumping torque. On chord 16, for example, key 12 plays D3, D4 and B4, matching all three ranks. A match on two or three ranks together opens the same halfway valve action as a sweep across the pipe mouths. Seating a valve raises the total reduction on its rank to 30%. Neither action changes the air delivered, the next shaft stop or a queued assignment.

Run `godot --headless --script tests/focused_route.gd -- organ --explore --organ-stops --organ-keys` to follow stop suggestions, try earned keys, seat the available valves and tune remaining ranks by hand. Four-second decisions gave 21 matching key presses, two three-rank matches, 14 valve seats and 42 tuned pipes in 12:13. The longest gap was 26 seconds. This is an assisted route. The single-stop baseline still measures unattended pumping.

The audio job adds `--record-keys` and plays the 18 keys 24 frames apart at 30 fps. `python3 tools/check_pipes.py PATH_WITHOUT_EXTENSION --keyboard` checks the 32-bit stereo movie mix against a separate 42-note score. The recording is in the audio inspection artifact as `windglass-keyboard.wav`.

### Playing the pipes

Each rank has 14 pipes. Their speaking lengths run from the lip to the open top and halve with every octave. Both the pipe model and the sample player use the same semitone offsets above or below A3 (220 Hz). In the overhead view, tap or sweep over any completed pipes to hear them. The keys play full chords once the organ is complete.

While a rank is filling, tap a finished pipe of the same rank and pitch to tune it before halfway. Gold mouths mark eligible pipes. Match tuning uses the same 18% relief as the gold wheel. The two cannot stack. Releasing elsewhere or sliding through several notes only plays the notes. The pressure change preserves shaft position, air and the next valve stop.

Run `godot --headless --script tests/focused_route.gd -- organ --echo-pipes` to build the preceding towers, match early notes, and test all 42 pipe mouths. The replay leaves the slowest rank of each triad for the halfway wheel. Add `--match-all` to use every early opportunity. In the one-second replay, matching every available note took 12m22s with a longest gap of 60s. The mixed approach took 12m34s with a 39s gap. The ordinary wheel route remains available. CI records individual taps 21 frames apart at 30 fps and measures the dominant pitch of each sustained tone with `tools/check_pipes.py`.

### Paired bellows

Each transfer gear drives two opposed chambers through a pin and sliding yoke. Drag the left crank to a working Bass or Reed wheel, or the right crank to Reed or Flute. Both pairs can supply Reed at once. Tap a crank to release it. A valve closes when the last tower leaves its rank or a new chord starts.

A half turn discharges half a unit of air. The simulation uses the change in crank displacement for partial turns and solves for the angle at which the first rank will fill. Mid-stroke transfers preserve the air already delivered. Torque is averaged over each revolution. Each connected pair adds the load of one unit-rate tower on its rank, including any relief from pins and tuning. The preview compares time to finish the slowest working rank before and after the proposed gear and load changes. It uses average delivery at steady speed. Actual times change as valves close or the player tunes a pipe. Once every unfinished rank has a stop or a forecast confirms automatic completion, a teal arrow suggests a free crank only if it saves over three seconds with at least five seconds of work remaining.

For a four-second decision replay pass `--explore --bellows` to `tests/industrial_route.gd`. The replay compares projected time for the slowest rank, allows one connection per crank per chord and spends 0.45 seconds on each drag. Add `--voice-bellows` to tune each pipe as well. Timings from the same saved entrance to the hall were as follows.

| Four-second decisions | Hall duration | Longest pointer gap |
| --- | ---: | ---: |
| One tower per rank | 21:51 | 112.4 s |
| With bellows | 15:06 | 74 s |
| With bellows and tuning | 14:31 | 35 s |
| Following crank suggestions and tuning | 14:29 | 26.4 s |
| Following stop and crank suggestions and tuning | 12:35 | 22.4 s |
| One stop per chord, returns and tuning | 20:41 | 47 s |
| One stop per chord, returns, tuning and optional cranks | 16:17 | 23 s |

Use `--organ-returns` with `--explore` on the focused organ route to assign one tower per chord. The first two pins go to Returns and the rest stay in Relief. Add `--no-cranks` to skip the 40 crank gestures. Both routes use 18 assignments, 24 automatic handoffs and 42 tuning taps. A forecast runs the drive on a copy through the next chord boundary before marking any missing rank **Auto return**. If the pumps would stop short, the guide still asks for another stop. Crank times apply only to the currently working ranks.

Run `godot --headless --script tests/focused_route.gd -- organ --explore --organ-guide` to replay the crank-only suggestions with tuning. Use `--organ-stops` in place of `--organ-guide` for the fastest row. At each missing rank this replay compares every available stop on a separate simulation copy. It checks the steady estimate before valve changes. Hold a stop over a wheel to get the detailed forecast with valve changes.

On the crank-only route, the player takes the first available stop for each rank, follows 25 crank suggestions and tunes all 42 wheels at halfway. The test checks that Goals agrees with the suggested drag and that moving a crank preserves delivered air.

Set `BELLOWS_FRAMES` to an empty directory during a rendered campaign check to capture six seconds at 24 fps. The inspection runs on a copy and writes `motion.csv` with shaft, transfer gear and crank angles in radians, yoke displacement and additional air delivered.

To capture the keyboard through Godot’s mixer, run `ORGAN_WAV=/tmp/hall.wav godot --audio-driver Dummy -s tests/industrial_route.gd` in a test profile. Run `python3 tools/check_organ.py /tmp/hall.wav` to check duration, signal and peak level.

## Saltglass Delta

After Windglass Hall, follow **Saltglass Delta** from the keyboard or the workbench, or press **D** to follow the organ shaft into the delta. Each of the 36 stations needs a connection to a neighbour. You can plan ahead from a queued site. Only the first unfinished station draws power. Refund the last waiting station for its full brass cost.

- Salt flats, reeds and basalt reefs demand 7, 14 and 22 N·m locally. A pair of gears on one shaft changes speed by 7/9, 1 or 9/7. Each station inherits its parent’s speed. The cumulative ratio must stay at one of those three values relative to the inlet. Pump load reflected to the inlet scales with this ratio. Each finished bearing adds 0.04 N·m times the ratio.
- At 15% completion, divert water through up to two live neighbours. Each removes 23 percentage points of pumping load. At 55%, drag from the pump back to one connected neighbour to open its outlet. Gravity drainage removes another 17 percentage points of load without changing the required revolutions. The pipe and gate stay on the landscape as a record of the diversion. Its marker moves only while that shaft pumps. The pump, crossing and reclaimed terraces advance with output turns and stop when the drive stalls. The job panel estimates time at steady shaft speeds for each remaining part of the stroke. It includes scheduled inlet and drain changes and a return to one pump for a reserved collection. It excludes future player input and unreserved brass collections.
- Each three stations of one type train a crew. Sluice crews reduce pumping load by 11 percentage points each. Foundry crews shorten future cuts by 10 percentage points each. Windmill crews add one waiting slot each to the initial one. Each guild can use three crews. Stations 9, 18 and 27 each unlock one simultaneous loan. You must keep enough crews to cover existing bookings.
- The active route matches ratios to terrain where possible, lends crews, queues branches, diverts water 56 times and opens 36 drains. The exploratory route fits equal gears and runs one job at a time. Both carry brass forward from the campaign.
- With the outlet open and twin pumps engaged, a screen catches brass cuttings. It needs 15 percentage points of uninterrupted twin flow and at least 75% total progress. Returning the gold hub to the outlet pays one fifth of the station cost immediately and locks in single displacement until the job ends. The normal bypass transition preserves reclaimed area and shaft phase. Switching to one pump before collecting resets the screen.
- The first diversion fits a double-acting auxiliary pump to the intermediate shaft. A Scotch yoke converts rotation to piston travel. The crank radius scales with the upper gear’s tooth count so each station revolution moves the same extra volume at all three ratios. Closing the bypass doubles displacement and pumping torque. The motor can slow down or stall. Switching modes preserves shaft angles and reclaimed area.
- Compare the East-first exploratory route with `--explore --delta-divert` and `--explore --delta-pumps` on `tests/industrial_route.gd`. Both variants use equal gears, the same station order, one active station, 56 diversions and 36 drains. Diversions and drains took 28m46s. Trying the auxiliary pump at each station took 24m12s, including 0.75 seconds per drag. The longest gap between inputs was 27.22 seconds with both pumps. The unassisted route remains the baseline.
- Set `DELTA_FILM` to an empty output directory during a rendered run of `tests/industrial_route.gd` for 240 frames at 30 fps with two drive shifts. The test checks tooth phase and angular travel as the view pulls back.

### Choosing a route

Tap a guild to favour it while planning, or tap it again to return to balanced suggestions. The arrow connects an existing or queued shaft to an affordable neighbour. Its highlighted pair respects the inherited shaft speed. The guide counts queued projects and borrowed crews. It favours finishing a crew in a less staffed guild, with a preference for lower prices and sites with two available inlets. Other legal choices remain playable.

For the first three stations, the guide offers a return pipe as soon as a pump starts. Pull the working hub back to its parent to set both openings. The dry pipe and closed blade appear immediately. The inlet carries water at 15% and the blade slides open at 55%. An existing diversion can be used as the return path before 55%. The two stops are local to that station and survive a save or a change to the network gate setting. A player using both pumps can reserve the screen along this pipe before its drain opens.

Before the third recovery, drag from the working hub to the open outlet while its ring fills to reserve the refund. Repeat to cancel. The ring still needs 15 percentage points of twin flow and at least 75% overall progress. Switching to bypass clears the reservation. If the screen crew will collect automatically, the casting hint estimates the time left at current load.

A staffed guild also takes over gear fitting. Drag its card to a reachable site to use the planner’s compatible parent, which favours equal gears. The preview uses the same single-pump estimate as manual fitting. Completion, loans and refunds update the available sites. The new `--explore --guilds` Delta replay follows the same 36-station order as `--delta-route`. Nine hand-fitted pairs train the three guilds. Crews fit the other 27. This took 20m23s with 12 casts and 19 diversions. Most of the planning time overlaps pumping, so this removes 27 inputs while saving only 16.5 seconds on the clock.

Run `godot --headless --script tests/focused_route.gd -- delta --explore --delta-route` to follow both the shaft and gear suggestions. This replay allows four seconds for each connection and another four for the gear selection. It restores 36 stations in 20m40s, trains three crews per guild and casts twelve sets of parts. The longest gap is 34.5 seconds. The separate `--delta-guide` replay keeps the fixed station order and equal gears for comparison and finishes in 21m43s. Both replays complete every suggested cast. If the crew collects before the drag ends, the suggested slot accepts the exact refund until the active station finishes. Cancelling the queued job clears that offer. Spending the refund leaves the bypass in place.

### Automatic gates

Finishing three drained stations unlocks **Auto gate**. A cam trips at 15% of station travel to open the first channel along the incoming shaft. At 55% it opens the gravity drain along that channel. Arming the gate mid-stroke catches up immediately and respects the first inlet the player already chose. Disarming it leaves existing channels open. The second inlet, pump speed and collection policy remain separate choices.

Run `godot --headless --script tests/focused_route.gd -- delta --explore` with the options below to use equal gears and four-second planning decisions. These replays start from the shipped Delta save. The last route combines both unlocks after three manual drains and brass recoveries. It opens 33 inlets and 33 drains automatically, leaving 23 manual diversions. The screen crew collects 24 times.

| Additional option | Time | Longest input gap |
| --- | ---: | ---: |
| None | 37m 40s | 99.58s |
| `--delta-pipes` | 31m 19s | 75.44s |
| `--delta-divert` | 29m 06s | 34.44s |
| `--delta-pumps` | 25m 53s | 48.44s |
| `--delta-gates` | 25m 10s | 53.44s |
| `--delta-gates --delta-queue` | 22m 50s | 40.14s |
| `--delta-gates --delta-cast` | 21m 02s | 36.44s |

With a queued station and plain Skyway outputs, the crew stops after 28 automatic recoveries. The last five stations have funding to keep both pumps engaged. With casting, the crew makes 22 recoveries and pours ten moulds.

### Saltglass chapter comparison

Run `godot --headless --script tests/focused_route.gd -- delta` with the flags below. All four replays start with the shipped Delta chapter save, choose the same station order and make 56 diversions. The complete campaign reaches the Delta with a different brass balance, so the timing checks use separate baselines.

| Additional flag | Route | Time | Longest input gap |
| --- | --- | ---: | ---: |
| None | Single displacement | 26m 46s | 46.44s |
| `--delta-pumps` | Keep twin pumps | 24m 31s | 51.44s |
| `--recover` | Collect at all 36 outlets | 22m 28s | 22.22s |
| `--crew` | Collect three times, then enable the crew | 22m 18s | 25.44s |

On the chapter pump routes, press the shaft marker to compare the estimated finish time and drive torque. Release on it to shift or slide off to cancel. The first station also exercises the original drag and the close-up valve. The full campaign keeps using the drag. The drain prompt shows the potential brass recovery before the player opens the gate. Collecting still requires uninterrupted twin flow and a full screen.

Twin pumps speed up individual jobs enough to exhaust the starting brass. Recovery trades some of that speed for funding the next branch. CI checks each payment, the remaining lift travel, an invalid outlet, repeated collection, save continuity and a maximum gap under 25 seconds on the recovery route.

The optional crew unlocks after three completed recoveries. At the exact shaft angle where the screen fills, compare the current brass balance against all unpaid sites. The queue has already been paid for. The decision includes brass minted up to that angle, even in a long offline update. The replay collects 28 times automatically and keeps both pumps on for the final five stations. A disengaged clutch or an open bypass prevents collection. CI compares saved and continuous play and checks that the player can cancel automation without changing the queue.

## Prism Fjord

After restoring the delta, follow the northern shafts with **L**. Three polishing beds cut 57 facets for twelve beacon lenses. The first lens takes a single piece of amber. The next two introduce the other colours and parallel cutting. Later lenses often call for multiple pieces of one colour.

- A 32-tooth driver turns a 48-tooth polishing bed. Each inherits its delta outlet’s speed, then runs at two thirds of that speed. The corresponding load reflects back through both ratios. The three beds share torque. A faster outlet can pull enough torque to slow all three.
- Matching colours minimize turns. A different bed needs 55% more turns but can start immediately when the matching one is busy. Blanks cost 3–8 million brass each. Lifting or transferring preserves the fraction polished and the payment. The time estimate assumes the current RPM holds.
- Tap a working bed to route coolant and reduce its polishing load by 47%. The other beds lose that benefit. Each bed gets a second slot after three lights and a third after eight. Waiting work starts when the previous piece clears, including offline.
- Every second beacon up to ten grants a pin. Each removes 9 percentage points of turns or 11 percentage points of load. Up to three pins can serve each purpose. Transfer them mid-cut without changing the fraction already polished. Each beacon adds 0.55 to the northern trade bonus term.
- Once a piece reaches 20%, drag a lit beacon to it. A matching colour removes 62% of the remaining turns. A different colour reduces the facet’s polishing load by 70%. Each beacon can fire once per lens. The guide prioritizes a matching pulse that saves the most remaining bed turns. When no match is ready, it suggests the largest inlet torque saving after any coolant transfer. Each facet accepts one pulse and retains it when lifted.
- At 45% polish, trace a third of a turn on the bed rim to set the final pressure. A clockwise sweep against the bed cuts 38% of the remaining turns at 22% higher facet load. A counterclockwise sweep with the bed reduces facet load by 38%. Each facet accepts one pass. Hold the white dot to compare both finishes using the current drivetrain, including governor shifts. Each card shows the estimated time and the torque needed and available. The actual time changes when a bed empties or starts cutting.
- The active simulation queues matching pieces, redirects coolant 38 times, fires 51 pulses and makes 25 finishing passes in 25m40s. The slower simulation uses one bed at a time and makes 57 deep cuts without coolant or beacon pulses in 41m28s. Across deposits, coolant changes, pin assignments, pulses, finishing passes and lens completions, the longest simulated gaps are 28.25 and 29.50 seconds respectively.
- Append `--skip-finishing` to either industrial route to compare the same strategies without hand finishing. The active route takes 25m58s with a longest gap of 59 seconds. The slower route takes 48m49s with 17 gaps above one minute. Both inherit their delta shafts and brass from the same campaign.
- Set `PRISM_FILM` to an empty output directory in a rendered active run of `tests/industrial_route.gd` for a six-second camera pass. Each frame checks the sixteen gear contacts and bed rotation across two drive shifts. The campaign also checks stationary geometry against the moving rims, unpaid orders, transfers, disconnected shafts, saved work and offline handoffs.

### Linking beacons to beds

At six lit beacons, drag a light to a bed name. Each bed holds one link. The beacon fires on that bed’s first untreated facet at 20% polish. An already polished fraction above the threshold triggers it immediately on placement. The link persists across lenses, and moving or disconnecting it preserves both the current treatment and the beacon’s spent state. The shared shaft simulation splits at the threshold before calculating new torque, speed, turns and automatic cooling. Offline progress and the comparison forecasts follow the same split.

Run `godot --headless --script tests/focused_route.gd -- prism --route --auto-cool --links` to pair each bed with its own colour. Omit `--links` for the hand-aimed comparison. The linked replay took 24m48s, fired 17 automatic and 34 manual pulses and made 27 finishing passes. The manual replay took 24m43s with 51 aimed pulses and 17 passes. Both had a longest pointer gap of 28.25 s. The colour of the glass decides the effect. A different colour on the powered bed can make a same-bed link ease load instead of saving turns.

## Heliograph

Press **H** after the twelfth beacon. The beam enters from the left. Drag the gold lamp’s light from mirror to mirror through one to three stars and into the teal receiver on the right. Each step offers only physically reachable reflections. A mirror used twice must keep its orientation. Backtrack to revise a choice or release away from the receiver to cancel. You can also tap individual mirrors. Each printed plate adds 0.26 to the trade multiplier inside the Northreach production formula. The hint finds a mirror along the current path that brings the nearest solution one turn closer.

- Release at the eye to save the mirror layout, or keep dragging to copper or foil for a single-stroke feed. The preview compares both batches before release. Missing the drop or failing to pay leaves the draft untouched. A double ring on a failed stroke marks the last fork with a reachable solution. Returning there removes just the failed branch. A loop that ends on its own fork unwinds automatically.
- Drag the receiver to a plate to start printing. Copper costs no brass and needs 26 N·m at the press. Foil costs 4M brass and needs 45 N·m but uses 45% fewer turns. The initial copper plate needs 1.35 turns. This increases by 0.16 every eight plates.
- The 48-tooth Iris bed drives the 112-tooth press wheel through four idlers. Speed drops to 3/7 of bed speed and reverses direction. The load reflects through the same ratio. The next exposure can be set up while printing. One plate can wait in the feed. A queued plate draws torque only when it engages.
- Each of the 24 completed plates lights a fin and adds 0.26 to the trade bonus term. The last plate retracts the mirror sockets and raises the sun dial. Its face shares the press wheel’s rotation.
- After the last path is assigned, the remaining prints accept focused heat from 40% travel onward. Each plate takes one beam from a lit fin to a receiver on the fixed rim. Heat cuts local torque from 45 to 27 N·m for foil or from 26 to 15.6 N·m for copper. The required turns stay fixed. Auto can select a faster ratio. The panel shows actual press rpm, the load reflected through the current gearing, and total drive demand against capacity.
- The active route uses 18 foil sheets and focuses both beams in 8m56s. Pass `--skip-focus` after Godot’s `--` separator to leave the last two prints unattended for a total of 9m02s. The exploratory route uses hints and copper throughout and takes 11m52s. Each makes 96 mirror turns. These times assume the solution is known or a hint is followed. They exclude human puzzle-solving time.
- The campaign independently checks ray directions and success conditions for all 13,660 mirror layouts. Set `HELIO_FILM` to an empty directory during the rendered active campaign to capture 240 frames of the last print at 3× speed and 30 fps.

From the same Orchard checkpoint with the press reset, 96 individual turns took 9:00 and 24 drawn paths took 9:01 in the scripted replay. The press runs during alignment. With reservations, manual heat and automatic preheating after twelve prints, drawing took 7:18 with the same 18 foil purchases. The longest gap between actions fell from 29.65 to 20.70 seconds. These are simulated timings using known solutions. Reproduce the heated run with `godot --headless --script tests/focused_route.gd -- heliograph --press --draw --reserve --practice`.

The eighth lamp can route spare heat once per reserved print after the eighth plate. After twelve prints a reservation still in place at handoff sends unused heat to the next sheet. This also works offline. A manual choice takes priority. **Now** saves 45% of the turns still to go. **Next** saves 20% of the following sheet’s full turns. Only the sheets already on the press qualify. Cancelling and replacing a reservation preserves the work and cannot grant another choice. A finishing pass changes the remaining work while keeping the current progress fraction, drive angle and gear ratios continuous.

Append `--split` to the heated replay to choose the greater turn saving after one second. It chose Now 11 times and Next 3 times, finishing in 6:53. The 95th percentile gap between inputs fell from 20.2 to 13.2 seconds. The longest remaining gap was 20.2 seconds during the final two prints. Add `--consider` for four seconds to decide. The current sheet has less work left by then, so the replay chose Next 10 times and finished in 7:02. Both runs used 18 foil sheets.

### Recovering from wrong turns

Append `--carry` to the heated replay with `--split --consider` to keep dragging past the eye to a plate. The replay takes 36 wrong turns, including one ten-reflection detour. It budgets four seconds for recovery plus 0.25 seconds per incorrect reflection and substitutes a 25-second pause over a crossing. The press advances during these delays. Two sheets finished during the recovery pauses. The route finished in 7:56, compared with 8:10 for the same inputs before automatic preheating. These simulated times use a reference solution for the correct branches and exclude time spent studying the puzzle.

## Rimeworks

During the final exposure the Heliograph extends the bed toward the Rimeworks. The bearings rise in sequence and the five 32-tooth gears seat at full pitch diameter. Each joint takes its phase from its predecessor, starting with the 112-tooth press wheel. Stopping the shaft holds both the deployment and the gear train. Once all the posts have risen, the renderer combines the bed and five posts into one mesh. The planetary clutch remains open until the final plate finishes.

Press **N** after printing all 24 plates. The final shaft carries a 24-tooth sun. Three 18-tooth planets mesh with a 60-tooth internal ring. Press **V** for a closer view.

- Lock the ring to turn the carrier at 2/7 of sun speed, or lock the carrier to reverse the ring at 2/5 of sun speed. Each mode reflects the load back through its own ratio. The winch uses output travel before and after the sweep. Only the middle stroke turns the boom.
- Build from either side of the inlet. A new foundation extends from a neighbour. Upper floors need a neighbour as high as the current floor. A queued lift can supply this support. The lower of the neighbouring towers determines wind exposure. Distance from the mast increases the torque needed.
- Tap an unnumbered pier or tap a numbered pier twice to target a lantern. The planner checks both approaches to the tower and both supporting neighbours. It favours fewer new lifts, then lower brass cost. It counts booked lifts and recomputes after a refund. The plan is a temporary guide and never buys a lift.
- Lighting two lanterns unlocks the reverse gesture. Drag an unfinished pier to a handle to book the next steps toward its lantern, up to the slots open at pickup. The teal handle keeps the ring locked for lower reflected crane torque. Gold chooses the fewest sun turns for each lift, which can take longer if the extra load forces a downshift. The preview simulates both choices through the existing queue, including automatic braces, and reports peak drive demand for the new lifts alongside available torque at that instant. Releasing away from the handles cancels the order. Waiting lifts can still be refunded individually.
- Before the first lantern, the mast light can warm braced roofs and lanterns from 40% travel. Finished lanterns reach two sites either way until the full ridge is booked, when they reach every site. Heat removes 40% of the remaining load after bracing. Three manual warmups before the last booking train the crew. Once a lantern is lit, Auto brace also applies available heat at 12% travel. Both changes preserve shaft angle.
- Each lift costs 1.2M to 3M brass and adds 0.12 to the trade bonus term on landing. The last waiting lift can be refunded. Drag a neighbouring tower onto the destination after 12% travel or immediately if stalled. Bracing reduces the crane’s torque requirement by 32%.
- Every sixth landing through lift 54 earns a pin. Each upgrade adds a waiting slot, cuts crane torque by 11% or cuts winch travel by 11%. The moving hook keeps its rigging. New and transferred pins apply to all waiting and future lifts. Drag a pin between cards to compare the current queue’s finish time and peak drive load for waiting lifts. Removing a queue pin requires a free slot. Three pins per branch. The initial queue fits one active lift and one waiting lift.
- The active simulation compares estimated times within each floor, uses the carrier output 17 times and ring output 43 times, and braces 59 lifts in 11m37s. The exploratory simulation builds in pier order, one lift at a time with the ring locked, in 20m22s. Both carry their brass and gearing forward from the Heliograph.
- The campaign checks gear contacts and phase, pier and cargo clearances, refunds, disconnected drives, save recovery and offline completion. Set `RIME_FILM` to an empty directory during the rendered active campaign to record 240 frames at 3× speed for 30 fps playback.

With `--auto-brace --lanterns --stage --dispatch`, the replay waits for two free slots when possible after lift 16. It books 44 lifts in 27 drags, checks 54 forecasts against actual completion, and reaches the final landing in 10:57. With the same early Emberfall fitting and single lifts it takes 10:46. The longest gap between inputs grows from 22 to 35 seconds. Booking in groups saves gestures. The fastest route still depends on the torque available and the player's choice of gears.

From the Orchard checkpoint with the ridge reset, run `godot --headless --script tests/focused_route.gd -- rime --auto-brace --lanterns`. The scripted pier 9 route took 10:51 through the final landing. Starting at pier 10 and going the other way with `--east` took 11:08. Both used three manual warmups and 51 automatic ones. The floor-by-floor route without `--lanterns` took 11:22. It had a shorter longest pause at 14 seconds, compared with 29 seconds while the last automated lifts landed on the pier 9 route. These runs use a one-second decision allowance.

## Emberfall

Add `--delivery` to the grouped Rimeworks replay above to choose the largest inlet saving on each delivery. The longest pause from the first gear swap through the last landing drops from 35.25 to 18 seconds. The longest gap across Rimeworks is then 26.30 seconds at lift 29. With the same gear order and no further input, the remaining crane work plus the first five casts take 143.98 seconds after heating three moulds and 160.68 seconds without heat.

Add `--refit` alongside `--delivery` to transfer a Load pin to Winch at 18 and 27 landings and return one at 31. The replay checks all nine forecasts against queue completion and reverses each transfer twelve times to detect drift. It lands the last lift in 10:51 with a 22.30-second maximum gap. These timings use scripted choices. The forecast only covers the current queue, and a heavier load can erase the saving on later jobs.

Once all 60 lifts are booked, follow the link in Rimeworks or press **E**. A shaft under the ridge carries the sun gear’s rotation to twelve streets of five machines. Each street receives one each of 20 → 40, 24 → 36, 30 → 30, 36 → 24 and 40 → 20. Their five ratios multiply to one and the five meshes reverse direction.

- Fit from left to right. The hammer accepts 0.5–1× inlet speed, the mill ⅔–1.5×, the bellows 1–2× and the kiln 0.5–2×. The first street accepts 48 orders. Street nine accepts eight. Teal pairs leave at least one complete route.
- Gear cards forecast required and available torque with the best gearing before quenching. Speeding up a load increases its demand at the input. Progress follows the turns of the actual output shaft. Drag the crank to the furnace at 30% travel or on a stall to cut the remaining torque requirement by 38%.
- Lifts 57, 58 and 59 bring one lantern charge each. Finish fitting the first five pairs with the early rack to use the heat. Drag the lantern onto a waiting mould to cut its casting turns by 18%. The preview converts the saving to inlet turns using the actual gear ratios. Unused heat stays available for waiting moulds on the first street. A swap leaves heat in the mould. Refunding the heated pair vents that heat. The active die cannot change its target mid-stroke.
- Fit a pair before the last crane lift lands to prepare all five sockets on street one. The wheels mesh with the Rimeworks sun immediately. The crane retains its load and shaft target until the final landing, then the first die engages. Cancelling a crane booking pauses fitting until it is rebooked. Paid pairs remain refundable. Finish estimates include outstanding lifts.
- On a fully fitted street, drag one waiting pair onto another. Every affected machine must stay within its speed limits. The swap costs no brass. The comparison sums the inlet turns for the waiting machines and reports their maximum torque demand at the street inlet, including stored steam and excluding future quenches. The running die stays locked.
- Each pair costs 1.5M brass. Refund the last waiting pair to change the plan. The standard two slots include the active pair. Completions 10, 25 and 40 each unlock another slot. Each finished furnace adds 0.22 to the trade bonus term.
- Fitted pairs and rams follow their upstream shaft immediately, even before the die takes load. Only the current furnace rises. Refunding the last waiting pair removes its gear train and vents its stored steam.
- From the second street, a quenched furnace can send steam once it reaches 60% travel. Return the steam to the same crank for 42% less remaining load or store it on a waiting crank for 22% less load over its full casting. Both reductions multiply the quench factor. An accumulator takes only one charge. The forecast assumes best steady gearing and a quench at 30% for waiting machines. A stalled machine can quench immediately.
- The Hands-on replay takes the largest estimated saving for each pulse. Across 60 machines, three direct and 32 stored pulses took 23m 52s with a longest gap of 26s. Adding `--direct` to the Hands-on replay returned all 55 pulses to the current crank in 23m 58s with a longest gap of 22s. Both use the same gear order. These are scripted comparisons.
- The active route minimizes estimated time per street before cooling, fills the queue and quenches every furnace in 25m55s. The exploratory route uses the first viable order, fits one at a time and skips cooling in 37m15s. The longest pointer gaps were 34s and 46.5s respectively.
- Five manual steam transfers unlock heat capture and optional Auto steam. When Auto quench is on, Auto steam picks the crank with the highest estimated time saving at 60% travel. Dragging Steam after quenching can reserve a different crank. An adjacent mould fitted before exhaust needs 18% fewer turns unless already warm. Refunding it loses that heat.
- The focused `ember --steam --valve` replay fills slots immediately and routes 55 pulses by hand in 21m53s. Add `--auto-steam` to route 50 automatically and fit one pair ahead after testing the first override. This run captured heat 29 times in 19m33s with a maximum input gap of 44.5s. The difference includes queue strategy. A player who fills all five slots with automation on can leave the street running for about two minutes.
- Append `--stage` to the pier 9 lantern replay to fit the first street before the crane finishes. The longest input gap in that replay fell from 29.3 to 21.25 seconds. The check compares 2,170 candidate swaps across all twelve street layouts, verifies the shaft handoff, and checks refunds and offline completion. The opening example trades 21.06 inlet turns at a peak of 19 N·m for 15.21 turns at 28.5 N·m. The higher load can force a lower gear.
- The campaign compares the choices at every viable prefix against all 120 permutations per street. It checks tooth contact, angle and shaft continuity, crankpin motion, refunds, save recovery, stalls and offline completion. Set `EMBER_FILM` to an empty directory during the rendered active campaign to capture 240 frames for real-time playback at 30 fps.

## Opal Orchard

Press **O** after all twelve Emberfall streets are running. Each street’s last axle carries a 32-tooth gear into a curved planting bed. The six trees mesh in order. Waiting saplings turn at one fifth of their full height. Only the growing tree loads the shaft. Cherry turns at 4/3 of inlet speed, citron at 1× and fir at 4/5. Every mesh reverses direction. Wheel sizes set the spacing and the planting order changes the curve.

- Plant two of each tree per row. Cherry costs 3M brass, citron 4M and fir 5M. Refund the last waiting tree to change the plan. Every mature tree adds 0.30 to the trade bonus term.
- Cinder, rain and frost demand different torques. Matching cherry to cinder, citron to rain or fir to frost saves 21% of the required turns. A faster gear increases the load reflected to the drive.
- Once a tree reaches 30% growth or stalls, drag a mature tree onto it. The first sapling in each new row accepts pollen from the row below. The next five take pollen from their own row. The donor cuts remaining torque by 43% if it matches the climate and 25% otherwise. Changing the donor replaces the effect. The catalogue keeps every cross, including discoveries from grafting between mature trees. Start with two slots including the live tree. Discoveries 3, 6 and 9 each add one slot. Completing all nine also lets you graft from 10% growth.
- A crown opal ripens at 60% growth, starting with the first tree. Move it to one queued tree. The graft donor determines its colour, falling back to the tree itself. A match to the recipient’s climate cuts its load by 40%, otherwise 20%. This multiplies with any later graft reduction. Refunding the recipient restores the donor’s jewel. Only a still-growing donor can send it again.
- From row three, a mature tree with an empty ring in the same row can take the opal instead. The receiver’s climate determines the same 20% or 40% reduction, applied to the current load until the growing tree finishes. The ring stays occupied. A second opal cannot reuse it.
- Adding `--return-opals` to the `--walkway` replay keeps all 52 forward deliveries, offers both directions 33 times and sends 17 spare opals back. The hands-on route takes 31m49s. The 95th percentile gap falls from 23s to 17s. The longest pause is 18.05s in the first row and 22s across the orchard.
- The active simulation matches every climate, fills the queue, grafts 60 growing trees and transfers 52 opals in 33m33s. With `--walkway`, grafting the first tree in each subsequent row brings the total to 71 grafts in 32m05s from the same save. Starting from the chapter save, the exploratory route plants one tree at a time in a fixed cycle and skips grafts and opals in 58m01s. Longest gaps between gestures are 28s and 75.5s.
- Completing the catalogue also lets a mature donor pollinate every ungrafted tree through a chosen queued gear. The growing tree must be ready to graft. Queued grafts apply from the start of growth. They survive a save and are refunded with their tree. The player can replace a single graft during growth to change the load and the next opal colour.
- From the orchard chapter save, `godot --headless --script tests/focused_route.gd -- orchard --explore` takes 58m01s with a 75.5s maximum gap when planting individually. Add `--guided --plant-only` to extend the shaft without grafting or moving opals. This takes 42m44s with an 88s maximum gap at a row handoff. With four seconds between decisions, `--explore --guided --return-opals` follows the same catalogue, graft and opal targets as the field arrows. It plants 72 trees in 27 pulls, makes 44 graft gestures and matches 38 opals in 25m49s. Four times it saves a matching opal before improving the live graft. The longest input gap is 29.05s. Add `--single-grafts` for the 29-pull, 72-gesture comparison at 31m46s with a 22s maximum gap. These are scripted strategies. The unguided campaign remains a separate check on the cost of missing the cues.
- Each colour has two optional unlocks. The first matched tree to start growing earns Polish. Matching that colour in a different row unlocks Auto. A hand order before 60% delivers a polished ring for half the usual turns. Automatic matching saves 35%. Both use the same shaft position and the receiving tree sets its travel at handoff. Orders, press settings and earned colours persist across saves.
- With Auto enabled, the preview compares leaving the current opal to the press with reserving each matching socket. Both forecasts run until the current planting queue empties, keeping the same drive settings and later automatic deliveries. New gestures can change the estimate.
- The scripted yarn route through 72 trees took 25m14s with the presses handling every eligible delivery. Checking for at least two seconds of savings after twelve seconds without a gesture gave 16 extra hand orders, 8 automatic deliveries and a 24m06s finish. The longest gap fell from 45 to 28 seconds. The twelve seconds are a simulated player habit. The game offers the choice as soon as a match is available. Reproduce with `godot --headless --script tests/focused_route.gd -- orchard --explore --guided --return-opals --presses --orchard-yarn --selective --inspect-pauses`. Omit `--selective` for the automatic comparison.
- Add `--presses` to the four-second guided route. Fir, Citron and Cherry presses unlock Auto in rows 4, 5 and 8. Nine early orders and 24 automatic matches take 25m14s with a maximum input gap of 51s. Add `--hand-cut` to override the presses whenever time allows. This route makes 32 polished deliveries and one automatic match in 23m43s with a maximum gap of 33s. Both are scripted comparisons.
- Rows 7–12 can each prepare one cloth for the first Starloom bay. Twist saves one third of the chosen yarn’s turns and Wax reduces a different yarn’s torque by 40% on both bobbins. The row locks at its final tree. The base yarn costs and the Orchard drive stay unchanged.
- Add `--orchard-yarn --compare-yarn` to the automated press replay to prepare all six cloths. The maximum gap fell from 51s to 45s. A separate simulation sweeps Dawn, Mist and Night across both bobbins for each tapestry, leaving the joins and inlays alone. The same save took 610.5s without preparation and 485.25s with the suggested finishes. Testing each fixed pair over all six cloths gave 484.5–502.5s on this drive. These measurements cover that threading order, not the full Starloom chapter.
- Run `godot --headless --script tests/focused_route.gd -- orchard --walkway --return-opals` for the individual route. Add `--graft-lines` to cover 71 trees with 31 graft gestures in 27m40s. Add `--refine` as well to replace 19 of those queued grafts with climate matches during growth. This took 27m30s with a 28.05s longest pause. All three routes made 52 forward deliveries and 17 returns.
- Matching a queued graft with an opal saves 35% of that tree’s turns. The drive sets the travel at handoff, so a later graft can change load without changing progress. Adding `--bloom` to the refined route prioritizes graft matches, then climate, then the nearest tree. It paired 32 of 55 forward deliveries, returned 14 opals and took 26m27s. The 95th percentile gap was 18.05s and the maximum was 23.05s. Use `ORCHARD_TRACE=1` to report growth, climate, graft, opal and donor at each gesture.
- The campaign checks 90 planting orders per row, gear phase, angular travel, bed separation, offline completion, refunds, stalls and save recovery. The final row alone can yield all nine crosses. Set `OPAL_FILM` to an empty directory during a rendered active campaign for an eight-second replay at 30 fps.

## Starloom

After Opal Orchard, press **W** to follow the twelve output gears into six weaving bays. A 32-tooth idler on each row feeds a train of alternating 28- and 36-tooth gears. Each tapestry grows inward from two independently clutched bobbins. The faster spindle draws more torque for the same yarn. Braking one frees capacity until the other empties its queue.

- When the first bay offers a fresh choice of yarn, the Link preview runs the drive on a copy with both bobbins threaded. It stops when the slower bobbin reaches half of its first band. The faster bobbin still has yarn at that point because the speed ratio is 36/28. The forecast includes the automatic shift and motor acceleration. It assumes no brake or manual gear changes. Holding a treated yarn compares the same sweep without Orchard finishes.
- On the guided Orchard save, Twist on Mist brings that first link from 17.7s to 11.8s. Wax on Night brings it from 18.5s to 13.1s. Untreated Dawn takes 17.4s. A link reduces the yarn load another 22% in this bay.
- Each bobbin uses Dawn (4M brass), Mist (6M) and Night (8M) once. Matching live colours reduces reflected load by 24%. Each completed tapestry adds 0.85 to the trade bonus term.
- In bay one, drag between bobbins once both first bands are half woven to reduce load by 22%. From bay two, link at 34% of each first band. Start on the teal 28-tooth gear for light trim (34% relief) or the gold 36-tooth gear for brocade (22% relief and +0.35 trade). The choice stays on that tapestry. Earlier saves keep their plain links.
- Draw the shuttle across and back at 1.35 and 2.26 bands on both sides in bay one, then at 1.12 and 1.93 in later bays for gold embroidery and a further 14% then 28% reduction. Matching, linking and embroidery multiply together.
- After two tapestries each bobbin holds two bands including its live one. After six, or two with all nine orchard varieties, queue all three individually or copy the last pattern for 18M per side. Undo refunds the last waiting band.
- Sweep a colour across the two bobbins to thread both at once. The drive settles both clutches at the same shaft angle and applies the combined load once. A stalled forecast, a brake or insufficient brass prevents both purchases. The focused replay with `--check-drives --mixed --catalogue --sweep` uses 12 sweeps, 46 copies and 36 links. It took 58m08s with an 18.1s maximum gap. Individual placement on the same route took 58m24s. Both earned 50.25 trade.
- A linked loom exposes three inlay slots at 0.92, 1.81 and 2.64 bands on both sides in bay one, then at 0.75, 1.54 and 2.42 in later bays. A matching offcut adds 0.20 to the trade bonus. Each contrast takes six percentage points off the remaining load after the other reductions, or 18 on a double-row tapestry. A completed tapestry retains its inlays and trade, and the next one starts at full tension.
- Three distinct inlays on one tapestry produce a pattern card. Each early card can thread one cloth. Three distinct inlays on that cloth renew it. Bay three unlocks automatic inlays and restores the most recent pattern for repeated use. The last qualifying completed cloth sets both yarn queues in forward or reverse order for the usual 36M brass. The forecast includes matching yarn tension, both gear ratios and automatic shifts. The reader rejects a stalled first band. Subsequent bands still use the individual clutches.
- A card sets the reed to weave two rows per revolution for this tapestry. The required spindle travel halves. The actual shaft speed, tooth ratios and live yarn tension still govern progress. Older tapestries keep their original travel. Drop the card onto either bobbin for manual inlays or, from bay three, onto the central diamond for automatic matches in forward order. Both need a hand link. The feeder waits for both sides to reach each inlay mark, even when braked, and catches up on a late link. Undo releases the feeder while preserving double rows and any earned inlays.
- Add `--mixed --pattern-card` to the focused replay to make the card on tapestry twelve and alternate reading directions on the last 24 tapestries. Using all contrasts on those 24 took 36m54s with +40.85 trade. Add `--auto-inlays` to feed all 24 through the diamond. That took 38m55s with +55.25 trade and 36 manual inlays instead of 108. Both used eight single copies and 24 card drags with a longest input gap of 18 seconds. The previous single-row card run took 58m22s. Add `--bank-card` to earn the pattern on tapestry ten, carry it through the last two tapestries of bay two and verify the automatic feeder stays locked until bay three. This manual variant took 36m55s.
- Add `--first-card` to the focused `--check-drives --mixed --pattern-card --auto-inlays` replay to take three offcuts directly from the upper bobbin on the first tapestry. Carry the rosette across to the next pair of gears within a bay, using the panel for the first tapestry at each new bay. This route played 35 cards, threaded 36 inlays by hand and used automatic matches on the last 24 cloths. It took 30m46s with +57.45 trade and an 18s longest gap. The campaign comparison still uses the later unlock strategy.
- An unfinished two-colour rosette can be repaired before either next bobbin is threaded when no card is available. The missing yarn adds the final inlay to the previous cloth without changing brass, trade or tension. An offcut already in hand can finish the rosette as the loom moves on. The next card still costs the normal 36M for all six bands.
- Append `--mend` to the first-card replay to miss the last inlay on cloths 1, 2 and 6. The replay saw 7s, 3s and 3s remaining at the first opportunity to place each inlay. Repairs kept all 35 card uses with 56.85 total trade instead of 57.45. The replay checks save restoration, the drag across a handoff, the camera change at the second bay, skipping a repair and the stitched rosette on both halves of the finished cloth.
- The full Active campaign (`--pattern-card --auto-inlays`) took 39m47s for Starloom with 230 gestures. The Hands-on campaign (`--hands-on --pattern-card`) took 36m07s with 302 gestures. Both stayed within an 18s maximum input gap. Astrolabes, Rainworks and Highlift retained their respective chapter durations to within a second of the previous runs without cards. These routes differ in earlier choices as well as weaving. On the last 24 tapestries the normal mixed route uses 32 single copies and 48 separate yarn placements.
- The active replay takes brocade whenever available (60m02s, +55.5 total trade from weaving). The hands-on replay uses light trim (56m54s, +45 trade). Alternating finishes in 58m28s with +50.25 trade. All three include 36 links, 72 shuttle passes, 108 inlays and 40 copies. The longest gap fell from 24.1s to 18s. Total time beyond 15s per gap fell from 274s to 73s with brocade or 28s with light trim. The exploratory route can still skip every inlay. Human timing remains unverified.
- Run `godot --headless --script tests/focused_route.gd -- loom --check-drives` to grow twelve feeder rows from the orchard checkpoint and replay the six bays. Append `--light` or `--mixed` for the other routes. Set `LOOM_TRACE=1` to log the two cloth positions, link, shuttle and inlay availability at each gesture. The clock starts after the orchard. The test checks 96 gear and yarn combinations, including stalls, then checks a disconnected drive. A braked bobbin stays still while its gear turns. The live rpm plates follow the clutches. The yarn drag preview estimates settled rpm after any automatic shifts.
- Set `LOOM_FILM` to an empty directory during a rendered active campaign to record eight seconds at 30 fps. The campaign checks phase, clutch motion, cloth travel, saves, offline weaving and the grouped overview.

## Astrolabes

Each pair of loom outputs drives an astrolabe. Its pointer stays still until a clutch engages. After weaving all 36 tapestries press **Q** to set 12 stars on each of the six dials.

- Drag either drive to the gold socket. Each star costs 24M brass and adds 0.4 to the trade bonus term. Hover over a drive or start dragging its label to preview the path. The Sun drive moves the pointer clockwise and the Ring drive moves it counterclockwise. Before engagement the panel shows required and available input torque and estimates travel time at settled speed. Manual selection holds the chosen pair. Auto predicts the shift for each stroke separately. Stalled routes earn no faster-route credit. During motion the three indices follow actual shaft positions and speeds, including acceleration.
- The pointer stops 22.5° before the final setting stroke. Drag between the two drives to engage both inputs. Their opposing motion gives a slow, high-torque output that raises the star as the pointer arrives.
- The first dial calls out the faster drive. Three stars seated via the faster route unlock a shortcut. It also unlocks at dial two regardless of route. Drag from either drive through the gold socket and release on the opposite drive or its label to queue fine motion. The stroke costs one star and requires enough torque for both phases. The gold socket still accepts an ordinary drop. Teal marks the next star during queued motion or setting, with both forecasts calculated from the final socket at current gearing. The preview ends at each dial boundary.
- The third dial unlocks linking the drives while aiming. Each faster approach from this dial onward teaches the mechanism one step. After twelve such steps, fine motion runs automatically starting with the fifth dial. All stars can also be placed manually.
- From the fourth dial, the next star becomes a selector once fine motion is armed or underway. Drag a drive to the teal plus. S or R shows the selected drive. Drop the other one there to replace it, or tap the letter to clear it. The next approach begins at the previous star’s exact stop if 24M brass and sufficient drive torque for both strokes are available. If either check fails the selector clears for free. The new star still needs fine motion unless automation is trained.
- During fine motion, drag an already seated opposite star to gold to balance that axis. Each of the six axes needs one fitting. Later dials automatically shed 60% of the lift torque as the second star engages, regardless of socket order. Look for the paired clasps. The shaft still drives the entire remaining angle.
- After ten stars, drag the central hub to the teal inlet before leaving the dial. The gear stays connected at rest and throughout the two remaining stars. The first station of the matching Rainworks terrace starts with one drop per bank. This optional head start never gates the next terrace.
- Replay with `godot --headless --script tests/focused_route.gd -- dials --check-drives --link-drives --plan-stars --axes`. The one-second decision route took 18m57s for 72 stars, fitting six counterweights, reusing them 30 times and opening all six inlets. The same route using only the final counterweights before this change took 20m37s. Add `--explore` to alternate directions with four-second decisions and open the first inlet at rest (26m29s). These are simulated times for the dials alone.
- Relative to the last 32-tooth transfer shaft, the input speeds are 32/24 through the idler and −32/68 through the outer race. The pointer turns at (24 × sun speed + 60 × ring speed) / 84. With both drives engaged the carrier turns 16/357 of a revolution per transfer turn. Reflected load uses this net ratio in the ideal lossless model.
- Run `godot --headless --script tests/focused_route.gd -- dials --check-drives` to compare 48 forecasts with engaged gear pairs and measure rotation over the first millisecond. Add `--explore` for the alternating route. Add `--link-drives` to trace 36 linked strokes and test cancellations, stalls and saves. In the isolated alternating replay with four-second decisions, linking reduced elapsed time from 32m10s to 29m41s.
- The active simulation selects the faster path and arms fine motion 24 times. The exploratory route alternates directions and waits for each stop until automation unlocks. Run a rendered active campaign with `DIAL_FILM` set to an empty directory to record a twelve-second clutch transition at 30 fps.

## Rainworks

Each restored astrolabe feeds a terrace through its 68-tooth outer race. Ten meshing 32-tooth gears run along each terrace. Every second shaft takes a removable pinion driving two pumps on opposite banks. After setting all 72 stars press **Z** to fit the gear sets and irrigate the beds.

- Fit 24 → 40, 32 → 32 or 40 → 24 teeth for 44M, 72M or 104M brass. The shaft spacing stays at 3.2 units. A larger pinion raises both output speed and reflected torque. Gear sets can be exchanged for the price difference between lifts on the current station.
- Spend 12M brass on each bed. Flax needs 5 N·m, iris 11 and lotus 18 at the pump before terrain. Marshes multiply the load by 0.6, meadows by 1 and ridges by 1.45. Each card estimates the drive load for a single lotus. Hover over a bed to include the other pump and any automatic runoff.
- Each bank runs one lift at a time. Brake either pump when both are working. The brake releases when its partner finishes. By default a completed bed yields a measure of runoff for the other bank. Drag the drops beside a pump to an unopened bed across the channel to apply the 38% reduction before engagement. This can start a pair that would otherwise stall. Dropping on an occupied pump supplies its remaining lift instead. The water can only be spent once. Prime an empty bed from each side once to teach both inlet valves to reuse available water automatically at launch. The two lessons can happen on different stations. Helping an occupied pump only assists its current lift. Automatic reuse unlocks at station 11 even without the lessons.
- The focused `dials --check-drives --link-drives --plan-stars --axes` replay compares the first ten stations with all six inlets open, 24 → 40 gears and the same three pairs per station. It samples the running pumps every 250 ms and excludes player decision time. Starting both pumps by hand with water on the first pair earned 42 automatic assists and reduced total pumping time from 22m43s to 19m03s. Both routes pay the same brass costs. The replay also checks that braking pauses the water indicator on just that pump.
- Halfway through a lift, drag the flower back to its own pump. The return reduces the remaining torque on that pump by 32% and spends the water that would have been saved at completion. An incoming supply and a local return can work together. The pump then needs 0.62 × 0.68 of its normal torque. The preview compares steady speeds after automatic shifts. The two bank readings follow the moving shafts.
- The crossover pipe opens at station three if mixed queues are unlocked. Otherwise it opens with them, by terrace two. With both pumps running, drag a growing flower to the opposite pump. Before 30% this reserves the water. A dashed pipe shows the route and the valve opens at exactly 30% of the donor’s travel. Tap × or brake either pump to cancel the reservation. After 30%, sending water takes effect immediately. This spends the donor’s water in place of a local return or stored runoff. The recipient needs 38% less torque for the rest of its lift. Stored runoff and the recipient’s own return can still help. The pipe can hold one charge at a time. Braking after the valve opens pauses the flow. Finishing the receiving lift clears it.
- Tap an empty bed on each bank to plan one lift or a pair. The preview starts after the current lifts finish and includes automatic runoff once unlocked. Spending a flower’s water on a return or crossflow changes that forecast. Pair times use the settled rpm with both clutches engaged, then the remaining pump’s settled rpm after the first clutch opens. No manual assists are assumed. The recommended gear set also reserves 24M to start the pair. Pinning spends nothing and starts no machinery. Hovering over a free bed still shows what would happen if opened immediately with the fitted gears.
- Once gears are fitted, drag between empty beds on opposite banks to preview and engage both pumps together for 24M. One matching pair can wait for both pumps to stop. Its successful start unlocks mixed queues. Terrace two always enables mixed queues. Tap either queued bed to cancel. The forecast during a return or crossflow drag shows whether the queued pair can still run without that runoff. A stall or insufficient brass at the handoff clears the pair without charging.
- Pin one bed to see a possible partner. The game first favors affordable gold pairs. With equal rewards, it prefers the lowest peak torque across the remaining pairs, matching heavier flowers to lighter ones. Ties go to the quickest full pair. Pinning a second bed overrides the suggestion. The panel compares the fastest affordable completion with the time and reward for gold.
- Run `godot --headless --script tests/focused_route.gd -- rain --partners` to follow the suggestions without mid-lift assists. The one-second route took 51m59s for all 90 pairs, earned all 20 gold rewards and used each gear set. The longest wait was 50s. Against the final bloom, the first-release estimate differed by 5.68s at p95. Forecasting both stages reduced that to 0.19s, with a maximum observed difference of 0.21s at 250ms sampling near the finish.
- Run `godot --headless --script tests/focused_route.gd -- rain --partners --valves --return-valves` to compare that route with early crossflow, local returns and planning the last beds during the middle pair. With one-second decisions the replay set 75 valves, opened 85 returns and planned 20 pairs ahead, finishing in 45m05s with all 20 gold rewards. The p95 gap between inputs was 18.5s and the longest was 27.5s. Without these actions the same route took 51m59s with a 50s maximum gap. The replay also checks a disconnected shaft, a ratio change, brake cancellation, a late second start, saves and offline motion.
- Run `godot --headless --script tests/focused_route.gd -- rain --pairs --high --explore` for 90 pairs with the 40 → 24 set. Pair flax with lotus, iris with iris, then lotus with flax. Route crossflow at 30%, use available returns at 50% and queue after 68%. With four-second decisions the replay queued 60 pairs in 45m01s, with a longest input gap of 29s. One-second decisions took 43m20s. Omit `--high` to try the middle set on ridges or add `--reuse` to bank more water.
- Stations 11–30 each offer one optional gold pair. Targets vary by terrace and terrain. The comparison uses the settled pump speed shown to two decimal places, including automatic runoff at engagement. Only a paired start qualifies. After engagement both clutches follow actual shaft motion as usual. Each gold flower adds a drop at completion, even after a return or crossflow, up to three stored drops per bank. Both flowers must finish for the single 36M payout. Skipping a pair leaves every location accessible.
- Run `godot --headless --script tests/focused_route.gd -- rain --pairs --high --explore --gold` to try all 27 starting combinations per station and choose the quickest pair completion that qualifies. The replay verifies all twenty payouts against identical lifts with plain flowers, saved progress, the effect of spent runoff on queued pairs and the resulting flower meshes. Add `--refit` to compare the remaining pairs during the gold lift and after it, changing gears between lifts when the time saved exceeds the decision time. Four-second decisions took 54m39s for all 20 gold pairs with the original gears and 50m49s with refits. With one-second decisions, the refit replay took 45m35s. Both refit routes had a longest input gap of 25s.
- Run `godot --headless --script tests/focused_route.gd -- rain --explore --compare` to check all 180 single lifts, two simultaneous ridge lotus beds on each gear set and a change of runoff while pumping. The replay chooses the fastest solo lotus gearing at each station and pins the next bed halfway through a lift. It takes 63m47s versus 82m17s cycling the sets with `--explore`. The longest input gap falls from 58.1s to 38.1s. These are simulated choices with a two-second sampling interval. The other routes and the cost of each action are unchanged.
- Run `godot --headless --script tests/focused_route.gd -- rain --explore --solo` to fit the quickest affordable gear set for six sequential lifts. The forecast applies automatic runoff in lower then upper bank order and assumes no manual transfers. The replay takes 63m47s. Add `--returns` to compare time saved on this lift against the loss of future runoff. Returning unneeded water or gaining at least half a second across the remaining beds took 61m21s, with 97 returns and 53 automatic reuses. The replay compares all six actual pump speeds with the forecast and checks the total time within 13 seconds, allowing for sampling every two seconds.
- Add `--reserve` to `rain --explore --solo --returns` to reserve each next bed from station six onward. Drag the empty bed to its pump while either lift is running. The shared queue accepts a single bed or a pair. Tap a queued bed to cancel. When both pumps stop, the single lift checks available runoff, torque and the 12M fee again. The replay checks 125 automatic starts, save restoration, cancellation, replacement and manual use of the opposite pump. It takes 59m19s with a longest input gap of 38.1s.
- Add `--prime` to the focused Rainworks replay to test a pair of ridge lotus beds on a separate save copy. Compare the cold and primed forecasts, check cancellation and insufficient brass, then reverse the direction after the lifts finish.
- Compare `tests/focused_route.gd -- rain` with `-- rain --share` from the same chapter save. The latter starts ridge beds with flax opposite iris from terrace two, then pairs iris with lotus and lotus with flax. Across all six terraces it sends 43 charges, makes 46 local returns and reuses 91 stored measures in 42m22s. The 95th percentile gap between gestures falls from 26.1s to 21s and the longest from 32s to 27.1s. Set `CROSSFLOW_FILM` to a frame directory on a rendered run with isolated saves to inspect the first transfer, brake and restart.
- In a standalone active simulation, using returns on lotus and the last bed on each bank cut the longest gap between gestures from 58 to 32 seconds. The six terraces took 42m59s with 70 returns and 110 cross-bank transfers. Using returns at every opportunity can slow the route by depriving heavier lifts of water.
- Each station adds 1.4 to the trade bonus term. On the active route the marshes and meadows use the large pinion. Ridges use equal gears and stagger the two lotus lifts. The exploratory route rotates through all three sets and irrigates one bank at a time.
- The campaign verifies all 180 load previews, the gear contacts and the separate clutch angles. It checks stalls, braking, offline operation and recovery from saves. Set `RAIN_FILM` to an empty directory on a rendered active run for eight seconds of pump motion at 30 fps. Ripples advance with pump travel.

## Highlift

Press **B** after Rainworks. Each terrace drives six pairs of 32-tooth gears. A clutch engages the selected pair of screws for one storey at a time. Each turn moves the freight and ore trays by 0.56 units in opposite directions. The building rises by the distance the freight tray travels. Uncoupling the drive stops both.

Each roof hand is part of its screw mesh. Its dial has sixteen divisions. During a fill, every sixteenth of a turn from the start of the pour opens a port. The hands stop with the screws when the clutch opens, even while the lower gears keep turning. The live equation shows the remaining torque at the screw, while the drive reading includes gearing and other loads. A reserved fill starts dry.

With `NORTH_SHOTS` set to a capture directory, run `godot --audio-driver Dummy --script tests/focused_route.gd -- highlift --lift-audit` to compare draw calls and primitives at the first tower, the last tower under load and the full overview.

The Highlift order test checks 80 starting torque forecasts and restarts an overloaded drive through the reduction control. The chapter replay checks the hand geometry and tray travel. Set `BALLAST_FRAMES` to an empty directory on a rendered `tests/focused_route.gd -- highlift --plan-water` run for 96 frames of the first manual fill at 24 fps. Set `LIFT_FILM` for a six-second moving view at 30 fps.

A tower has five freight loads, each requiring 23 to 34 N·m at the screw. Assign each descending carrier once. Its ore offsets 0, 4, 9, 15 or 20 N·m before the load is reflected upstream. Compare both turns and load when reserving the heaviest ore. A long trip can benefit more than a short, heavy one. A dispatch costs 18M brass and contributes 0.4 to the trade bonus term on delivery. The last queued carrier can be recalled until its clutch engages.

Tower two adds a second dispatch slot. On any of towers one through five, finish within 5% of the best dry order to earn a third slot for the remaining towers on that ridge. The target and result use steady screw speeds under the same drive settings at delivery, rounded to tenths. Pausing or taking time to decide is free. The opening replay compares a fastest plan of 86.4 seconds against 98.6 seconds starting with the heaviest ore, checks the reward across save and offline play, then swaps the two waiting carriers at tower two without moving the live load. At the second ridge, a player can line up the whole tower. The active route tests all orders using a dynamic program over available carriers and stages the next load halfway through a lift. From tower eight it uses the last trip to send the next tower’s best opening carrier ahead when available. The exploratory route spends the heaviest carrier first and fills the queue as soon as possible. Filling the queue trades active control for longer stretches of unattended work.

Hover over or drag a carrier to compare the next trip and all remaining unassigned trips. The preview holds external loads constant and compares steady screw speeds with and without water, including the four metering intervals. It allocates only unreserved charges. **H₂O** is a suggestion until the player reserves water or pours it onto a live carrier. It removes the live load from the calculation and leaves completed and staged trips out of the total. Moving between choices reuses the forecasts until the load, assignments or drive settings change. The roof preview uses all five trips of the next tower. Only a released carrier commits a choice.

In a dry run on tower seven of the chapter save, 20 N·m of ore makes the opening trip in about 14 seconds. Saving that carrier and starting with 9 N·m takes about 21 seconds, but cuts the full tower from 93.1 to 89.0 seconds. The largest error across five starting choices was 0.06 seconds at 0.1-second sampling. With two charges, those opening choices take about 74.8 and 74.7 seconds for the tower. Peak prediction error across the five wet orders was also under 0.06 seconds.

The first gold pair to finish on each of terraces three through six grants one 9 N·m charge on towers two through five respectively. Further pairs on the same terrace only feed their own ridge. The shelf challenge scores the dry order even when players speed up travel with water. The sixth tower always has one charge of water from Rainworks. Each subsequent tower gets two by default. Drag from the roof cistern to the descending tray on an active trip. A trip can take one charge, provided it has more than a quarter turn left and the remaining load exceeds 9 N·m at the screw. Water opens four ports at sixteenth-turn intervals. Each offsets a quarter of the fill’s torque, normally 2.25 N·m, before reflection to the drive. The charge drains at delivery. No extra travel is granted. Crossdrive shows the estimated speed with water when the gears are fitted and freight is still moving.

On terraces three through six each gold pair supplies a third fill to the matching tower on its ridge. The fifth pair supplies the last two towers and adds another six fills, bringing the ridge to four fills per tower. It raises the limit from 9 to 16 N·m per fill. Drag a carrier to the cistern to reserve water during loading. The tray and tank forecasts each optimize the remaining order using the water left after that choice. The valve leaves at least 1 N·m after ore and water. Forecasts use the same four steps as the lift. The supply depends on both flowers blooming and survives spending their local runoff. A fill already underway when loading an older save still offsets 9 N·m.

Run `godot --headless --script tests/focused_route.gd -- highlift --carry-water --plan-water --pairs --high --gold --refit` to carry all 20 pairs across chapters. Remove `--gold --refit` to compare the fixed gear route. Both use four-second decisions in Rainworks and one-second decisions in Highlift. These simulations time the two chapters together.

| Rainworks route | Rainworks | Highlift | Fills used | Combined |
| --- | ---: | ---: | ---: | ---: |
| Fixed gears, seven pairs | 45m01s | 52m04s | 72 | 97m05s |
| Refit, twenty pairs | 50m49s | 42m15s | 113 | 93m04s |

Each ridge from the third onward has a crew that learns direct cistern loading at five points. The matching terrace contributes one point per completed gold pair. Each distinct carrier delivered with all four ports open adds one point. A repeat carrier, a stalled lift and an unused reservation contribute nothing. The next ridge starts with its own terrace score. The additional fills and pressure remain exclusive to gold pairs.

Run the fixed gear replay with `--train-crew` to test when the fastest order would keep using familiar carriers. The preview keeps the ore order and number of fills constant, then compares the smallest time saving from an assigned fill with the largest saving available on an untrained carrier. On towers 32 and 33 the replay moved one fill each, spending about 3.4 seconds in total. All four crews learned direct loading and completed 32 combined loads, up from 26. The full gold route also checks a copy of the save with all gold removed. All five carriers can train on ordinary water, including offline.

In the twenty-pair replay, 79 carriers took water during loading. The replay sent 32 carriers ahead and twice waited for the best carrier to finish its current trip. On the first full ridge tower started without a transfer, both drop targets were timed for each carrier. The largest absolute error across ten routes was under 0.07s, with delivery sampled every 0.1s.

The rack between the screws holds the waiting ore in delivery order, starting at the top. Drag between occupied shelves to compare and exchange their loads. Drag from the cistern to a shelf or staged carrier, or tap either to reserve one charge. Tap the reservation to cancel. The tank holds reserved water until the carrier engages. Recalling the carrier releases the charge. A swap may move a carrier to a heavier trip and make it eligible for water. If a charge is free, the footer shows the time for both trips with the newly available fill, while the panel compares the swap alone. The gold offers compare steady travel times with the current external load, including each of the four metering intervals. The first sixteenth of a turn always runs dry. A stalled shaft needs reduction before it can open a port.

On towers 2 through 35, the last two trips open a dispatch ring on the roof once all five carriers are assigned. Send an unloaded carrier ahead for 18M. Preview the next tower’s opening load and travel at the ring and compare times on the carrier rows. Changing the choice keeps the deposit. Cancel to recover it or recall the last queued load to refund both. On the last delivery the current clutch releases and the next engages. Any remaining travel in the same frame goes to the new screws. The exploratory simulation sends the heaviest carrier ahead halfway through the last two trips.

Use `tests/focused_route.gd -- highlift --plan-water` to compare the hands-on route with the same save without `--plan-water`. The planner sends 34 opening carriers ahead and uses 12 live pours and 49 shelf reservations. The replay stages a wet transfer one third of the way up, then reserves the water at two thirds. The 36 towers take 53m20s instead of 55m26s. The 95th percentile gap between gestures drops from 23s to 20s and the longest from 33s to 27s.

On the exploratory route, `--lift-water` returns from Crossdrive for late loads, waits four seconds to decide and spends 0.36s dragging. The replay uses 30 charges. Highlift with parallel gear fitting takes 66m37s, down from 68m56s. The longest gap falls from 82 to 58 seconds. This is simulated timing. The active test pours once on tower six and then targets trips longer than 2½ turns, reserving water for staged carriers and pouring directly on eligible first trips. Set `BALLAST_FRAMES` to an empty folder on a rendered assisted route to record 96 frames of the first fill at 24 fps.

Two waiting loads can exchange carriers while the screws turn as soon as the extra shelf opens or from tower seven by default. The forecast compares the total time of just those trips at steady speed under the current external load. Each reserved charge moves with its carrier. If the new freight would leave 9 N·m or less before water, cancel the reservation first. The live trip cannot move. A delivery during a drag cancels the exchange.

The chapter check in `tests/lift_order.gd` compared all six swaps on tower seven. Moving 9 N·m of ore and its water from the 0.95-turn trip to the 3.95-turn trip saved about 16.6 seconds. Forecast error was under 0.05 seconds on all six, measured at 0.1-second intervals. A separate comparison through towers 7–36 sent the heaviest ore first with four seconds per dispatch. Checking every four seconds after twelve seconds without input and taking swaps worth over a second reduced total time from 61m43s to 61m01s in 15 swaps. The longest interval without input fell from 138.5 to 130.5 seconds. This isolates swapping by skipping water, advance dispatch and parallel Crossdrive work. It does not measure the change in full campaign pacing.

In the single-chapter active replay, 28 advance dispatches lowered the 95th percentile interval between gestures from 31 to 23 seconds. Time beyond 15 seconds per interval fell from 829 to 620 seconds for the same 241 gestures. Both replays used ten direct fills and 44 water reservations. The final tower still had a 39-second interval without a gesture.

The campaign checks screw travel against the displayed rpm, tooth phase across every gear contact, matching floor heights, queue refunds, offline progress and save restoration. Set `LIFT_FILM` to an empty directory on a rendered active run to record six seconds of paired motion at 30 fps.

## Crossdrive

From tower seven onward, the local valve draws from the Highlift cistern. Drag Water to gold to spend one free charge on this carrier. Each sixteenth of a screw turn opens another port. The same screw drives the indicator in both views. Reserved charges stay with their carriers. Releasing after the carrier changes cancels the pull.

Compare `tests/focused_route.gd -- highlift --explore` with the same route plus `--valve`. With four seconds to decide and 0.36s per pull, the simulated chapter took 69m47s with the valve and 75m29s dry. Fifty of the 60 pours started during gear seating. The 95th percentile gap between pointer actions fell from 46 to 37 seconds. Both routes sent all 30 advance dispatches.

After six towers, press **F** to open the first transmission. An equal 32-tooth pair takes power from the lower gear on the ore side of each tower. Three compound stages provide the output for each of thirty workshops. Three external meshes reverse the input direction. Speed magnitudes multiply across the stages. Every fitted pair stays in motion after its commissioning load releases.

A 24 → 40 pair scales speed by 0.6, equal gears preserve it, and 40 → 24 scales it by 5/3. The first stage can run faster to seat a light pair quickly, but a slower stage reduces torque demand during a heavy lift. A tower requests a final speed of 0.6×, 1× or 5/3×. A pair is unavailable if the remaining stages cannot reach the requested speed. Fitting costs 16M, 20M or 26M brass. Each pair contributes 1.2 to the trade bonus term.

Hover over a legal pair to preview the fastest way to finish that tower with that pair next. **Total** assumes back-to-back fitting, enough brass and the same drive settings. It follows the booked freight through water releases and deliveries. **Lift +** isolates the effect of fitting just the next pair. The plan spends nothing and reserves no gears. Each fitted stage reverses the preceding shaft. Its RPM follows the live drive through acceleration and stalls.

During a lift the footer compares the selected pair and the entire existing freight queue with fitting the same pair after the queue drains. For each screw turn shared by both jobs, add the time each would take alone and subtract the time under their combined load. Unshared turns cancel. The estimate assumes settled speeds with the current governor settings. A new reservation, gear change or dispatch can change it. The lift order replay runs all three first pairs both ways during a pour, near a booked trip and just before an advance dispatch. It checks the difference against the forecast within 0.35 seconds.

Run `godot --headless --script tests/focused_route.gd -- crossdrive --check-plans` for all 90 fittings with the last carrier in motion at the start. The test samples shaft angles two milliseconds apart and compares their signed velocity with the panel. `tests/lift_order.gd` plays all seven valid orders on tower seven with a shared lift and checks the fastest continuation for each first choice against the forecast.

The active replay starts fitting Crossdrive during the last Highlift delivery. In a one-second decision replay, two pairs seated before that delivery and a third was underway. Highlift took 10 seconds longer and the remaining Crossdrive work took 25 seconds less. The preview assumes the current motor settings and follows booked water releases, queued carriers and the first carrier sent ahead. The exploratory campaign stages carriers first and fits gears while the lift runs. This is why the two final checkpoints can have the same time. At either angular stop the other workshop keeps its position and the governor responds to the remaining load. A save can contain both operations.

To compare equivalent orders, repeat the exploratory campaign with `--explore --separate` after Godot's `--` separator. With four-second decisions the standalone Highlift replay took 63m 04s and the gear pairs took another 15m 54s. Overlapping the same actions took 68m 56s, saving about ten minutes. The longest gap between gestures fell from 120 to 82 seconds. Human timing and the appeal of multitasking still need playtesting.

## Luminarium

Complete the 180 deliveries and 90 gear pairs to power five galleries of twelve lenses each. Press **S** from Northreach. Each blank costs 48M brass. The first gallery needs one spindle revolution to grind, one and a half to bevel and two and a half to polish. The tools require 17, 9 and 4 N·m at the spindle. Faster outputs draw more torque from the common line. Each successive gallery adds 7.5% of the original travel and makes one of the three operations 32% heavier. The shared load changes as tools engage and release.

With all 90 gear pairs connected, delivery 178 opens the first six spindles for planning. Pay for one blank at the rack. Each drag adds a cut, and tapping the last spindle removes one. Only undoing the first cut refunds the blank. Estimates assume the freight has finished. The blank stays still until delivery 180. The final clutch releases before grinding takes over the drive. A partial route pauses for a manual transfer after its last cut. A complete route teaches the spindle when polishing ends.

The first lens unlocks a second work slot. Completing galleries one and two opens a third and a fourth. A finished lens adds two to the trade bonus term and teaches its starting spindle the path through the other tools. Each gallery has its own transmissions and learns its own paths. A busy destination holds the finished cut until the tool clears or the player redirects it. Tapping a running spindle releases its load and preserves its angle.

From the first blank, a drag from a running grind or bevel to a free spindle replaces the rest of that lens’s route with a single handoff. Repeating the drag clears it. The preview subtracts the outgoing cut’s torque and adds the incoming tool’s demand, holding other jobs fixed. Choosing a destination changes neither spindle angle nor load. When the cut finishes, the existing routing mechanism resolves simultaneous transfers in spindle order. A completed lens teaches its actual path to the starting spindle.

The focused replay `godot --headless --script tests/focused_route.gd -- crossdrive --check-plans --teach` finishes all ninety pairs after starting with the final delivery in motion. It opens the gallery from the completed tower, teaches 2 → 1 → 3 during the cuts and loads the same spindle again. The test compares automatic transfers during live and offline play. Use `-- highlift --explore` instead to fit pairs alongside deliveries and stage the first route before the last load arrives.

Two finished cuts can exchange tools with a single drag. The preview shows the combined load when they land and warns if the swap replaces a queued cut. One carriage serves the gallery. It draws 3 N·m at the gallery input for 0.22 turns plus 0.06 per spindle interval. The tools stay locked even if the drive stalls. Compatible routes survive the transfer. Once the carriage lands, Auto routing remembers this pair until the gallery changes. It exchanges only mutually requested tools and leaves unrelated queues intact.

From gallery three, a grinder can yield torque while another spindle works. When no transfer or new blank needs attention, a mint double ring recommends the pause with the earliest next cut among options that save over three seconds and raise total output. The idle recommendation refreshes four times a second and on tool or drive changes. Hover or drag for the live comparison. Drag the lens to the pause mark. Only one grinder can wait this way. Its angle and route stay fixed until the next completed cut releases the brake. An automatic pad engagement leaves it parked. Tapping the paused grinder or manually braking the last other running tool releases it early. The preview holds current pad settings and uses the governor’s steady rpm. Gallery gain compares the sum of fractional cuts per second across working tools.

Compare `godot --headless --script tests/optics_capture.gd -- --hands-on` with the same command plus `--rest`. The timed route checks after five seconds without input and pauses a grinder when it improves total output and advances the next cut by more than three seconds. Both routes still prioritise transfers, filling slots and queued handoffs. On the chapter save, 11 pauses shortened the replay from 20m 56.5s to 20m 51.5s. The longest gap between gestures fell from 35 to 29 seconds and the 95th percentile fell from 21 to 19 seconds. This optional strategy is separate from the standard campaign traces.

After the first fifth of polishing, an optional upper pad doubles polishing work per spindle revolution and doubles the tool load. Engaging or lifting it preserves spindle angle and work already done. The preview uses steady shaft speed at the proposed load. Gallery gain compares the sum of fractions of cuts completed per second across running tools. It cannot predict a future handoff or a change in gearing.

Run `godot --headless --script tests/optics_capture.gd` to replay from the same chapter save. With one pad throughout (`-- --single-pad`) the active route took 21m52s. Adding a pad by hand whenever it increased both local and combined work rates (`-- --manual`) took 21m07s with 59 pulls.

Finishing a lens with both pads engaged unlocks an independent pad control. The default remains manual. The active replay selects Any gain after the first lens. The cam tests the shared load at 20% polish, or on enabling automation if a cut has already passed that point. It checks each lens once. Manual adjustments take priority. Simultaneous checks run in spindle order and include the torque committed by earlier spindles. Spindle travel drives the same event during offline progress.

Any gain took 20m59s with one manual and 54 automatic engagements. Gain > 20% (`-- --selective`) took 21m34s with one manual and 18 automatic engagements. These are simulated times. The longest interval between inputs rose from 39s on the manual route to 49s with Any gain as the last four lenses in gallery four finished. Use `-- --trace-pads` to inspect spindle progress and drive rpm throughout the replay.

The active test fills available slots and chooses spindles by their combined predicted speed. The exploratory test uses up to two slots and varies the starting position. The exploratory route plans the first lens during Highlift. The active route tests braking and resuming the first cut. The tests also compare clutch motion with the final Crossdrive gear, reload a partially cut lens and exercise simultaneous finishes and a blocked route on copies.

Loading the twelfth blank in each of the first four galleries opens the next row for planning. The projected times use the incoming row’s gearing, load and travel with the current tools released. A reserved blank has no shaft load and cannot move until the preceding row finishes. The last lens releases its clutch before the first planned grind takes over. A partial route waits at its final spindle.

The active replay visits each new gallery early and plans the fastest unloaded tool for each operation. It also queues cuts during quiet intervals when the rack is full. Six early choices gave 51 automatic transfers in 20m57s. Without them (`-- --no-queue`), the same save gave 47 transfers in 20m51s. The longest input gap fell from 43s to 35s and the 95th percentile from 23s to 21s. The early choices can cost time when other tools change speed before the handoff. Use `-- --no-plan --no-queue` to repeat the earlier Any gain comparison, or add `--selective` for the 20% threshold.

## Confluence

Polish all 60 lenses to unlock **C** in Northreach. Each gallery has six spindles. Link each neighbour through a common intermediate shaft. The first mesh reverses direction and the second restores it. Choose between 24 driving 40 teeth, 32 driving 32, or 40 driving 24 for 42M, 54M or 72M brass. The product of the ratios must match the next spindle's transmission. Each completed link adds five to the northern trade bonus term.

The preview shows the only output pair that will complete the ratio and the combined price. Releasing buys the first pair. Drag the turning middle hub to the right spindle to pay for the matching pair ahead of time. The torque preview replaces the first pair’s load with the second. The clutch engages only when the first keeper seats. A stopped drive holds the order, and saving or leaving the game preserves it. A drag that ends just after seating buys the output directly.

A faster output requires more torque at the input. If the line stalls, shift to Reduction. Once the keeper travels 8% of its path you can seat it by hand. This halves the remaining travel and cuts the reflected load by 45%. The active route chooses the fastest viable output and seats every keeper. The exploratory route minimizes purchase price and assists only the second mesh of each link.

The replay checks phase and direction, axial clearance, clutch disengagement, overload recovery, shifting, save and reload, and agreement between offline travel and quarter-second steps. It compares draw calls and primitive counts with and without batching in the finished overview.

## Belfry

Each of the five gallery outputs feeds a pin drum. Fit the pair that brings its speed to 1× before joining it to the other bells. The 32-tooth pair costs 52M brass. The step-up and reduction pairs cost 68M each. Four equal meshes between adjacent drums preserve the direction and speed of the line.

Pin two to five beats per voice. Each number offers a gold downbeat or a teal offbeat. Each completed voice adds two trade points plus one for every gold pin. Each gold pin adds 1.65 N·m at the drum before reflection through the gearing. A voice takes two to three and a quarter revolutions. Catch the hammer on a pinned beat to engage the counterweight once and cut the reflected Belfry load by 48%. A stalled shaft needs a lower gear before you can catch it.

The stationary score accepts taps and sweeps in either direction. Draft pins appear on the drum and score while the shaft turns. The last selection for a number wins. Releasing within the two rows commits the arrangement. Moving outside before release cancels it. The forecast uses teal for unfilled positions and shows the trade reward, torque and steady rpm before a counterweight assist. Gold excites a short bronze octave above the bell. Teal plays the fundamental 6 dB softer without that octave. The two strikes have independent decays.

Both campaign checks play all eleven scores and replay Comets once. The active route drags to the lighter offbeats and catches each hammer. The exploratory route taps the heavier downbeats and lets the shaft carry the load. Replays preserve the pin arrangements and grant no extra trade.

## Celestial engraver

Finishing the eleven scores opens five plates beyond the last bell. Each plate receives its drive through four equal 34-tooth meshes. A clutch turns the carrier around a fixed sun. The stylus on the rolling planet traces a closed curve. Reduce the ratio of sun teeth to planet teeth to read the lobes and carrier turns. For example, 36 to 24 reduces to three lobes in two turns. In the stationary frame the planet turns 2.5 times as fast as the carrier in the same direction.

Each wheel costs 54M brass. A fine stroke adds four trade points and a bold stroke adds seven. The outer stylus doubles the tool’s drag component. Drag from the hub to the numbered rim mark to set a counterweight stop. After plate one a single drag can trace up to three stops in order. The first stop fires at 35% of the next available carrier turn, or immediately if already past that point on an unused turn. Each stop eases the remaining load by 15%. A stopped shaft preserves the settings. The motor supplies every degree of travel.

The preview projects the same orbit and stylus positions used to engrave the plate. Fine and Bold forecasts assume steady rpm before stops. The collection reconstructs all three curves on each finished plate from the saved bore choices. Holding a stroke label isolates its path. The collection test checks all 30 paths for closure, cancels one preview per cut, compares torque forecasts with the running shaft, and follows a mixed route from the songbook to the Causeway.

The active test makes all 15 fine cuts with balancing in 5m37s. The exploratory test makes all 15 bold cuts without balancing in 8m30s. The active route sets three stops together on the first cut of plate two. The longest gaps are 13s and 62.6s respectively. The latter is the nine-turn, fourteen-lobed pattern on the fourth plate. Add `--rim-stops` to `--explore` to keep the same bold cuts and four-second decisions while tracing stops. This takes 7m19s with a longest gap of 16.75s. Both routes check mesh phase, signed rotation, stylus position, closure, drive stops, gear shifts, offline completion and rewind. To record six seconds of the third cut, set `ENGRAVER_FRAMES` to a directory for the rendered active industrial route. The test samples the mechanism at 24 fps.

## North Causeway

Each engraved plate powers one lane of twelve arches. Fit two gear pairs per arch. The first pair raises the stonework. Choose 24 → 40 teeth for seven trade points, 32 → 32 for five or 40 → 24 for three. The second pair sets the press speed together with the first. For a 1× press, for example, the slower 24 → 40 lift requires a 40 → 24 second pair. The teeth determine both the speed and the load reflected to the drive. The engraved lobe counts affect how many turns each operation needs.

At 40% lift the second bearing becomes available. Stage the press to start it automatically when the arch seats. For three more trade points, lay foil on the anvil while the ram is back. The crest appears on the next forward stroke. Stalling the shaft also stops the ram.

The first gilded arch in a lane teaches its engraved plate to plan the next lift and press together. Earlier saves retain this benefit through the recorded foil strikes. The plate shows the three actual cuts and highlights the one that controls this row’s travel. Drag the lift speed to the plate to pay for both pairs. The forecast sums the two stages at steady rpm under the current drive settings. Until the current arch locks the order has no shaft load and can be cancelled for a full refund. The new lift engages as the old press disengages. Its matching press only engages once the new lift finishes. Gilding remains optional and manual.

The active replay stages all 60 presses and gilds every arch in 36m22s. The exploratory replay takes 46m05s with slower lifts, separate starts and plain stonework. Their longest gesture gaps are 27.4s and 34.5s respectively. Set `CAUSEWAY_FRAMES` to a directory on the rendered active industrial replay to capture six seconds at 24 fps.

## Crown Weir

Five equal-speed lanes feed eight tiers of four floodgates. Each gate closes a loop of four 34-tooth meshes between neighbouring lanes. A link costs 76M brass per end. Fit the first link from either side, balance the gate and connect the second lane to engage the lift. The three clutches release when the gate seats. The gears continue driving the network. The outer screws raise the gate by 0.32 units per turn while the middle screw lowers the weight by the same distance.

The last lift pair fitted on each lane of the causeway sets the load pattern. A mismatch adds 3.4 N·m of resisting torque per weight step at the screw, reflected back through the feed ratio. The game forecasts the feed torque and screw rpm for each weight. A gate earns four trade points, plus three for matching the load at halfway and three at the top. From tier two the upper load differs from the lower one. Tier three adds the gold stop on the left screw. Drop an upper weight there before halfway to change it automatically, even while offline.

After halfway, match the upper weight and pull the centre weight to either lane to open a spillway. A free lane takes 30% off the remaining water pressure. The mismatch penalty still applies in full if you swap weights again. A right outlet lets the next gate in the tier join from the left for six extra trade at full pressure. Water advances with screw travel and stops if the drive stalls.

Joining two streams lets you prepare the following gate during the upper lift. The pair earns its six trade whether you prepay or keep building manually. Priming replaces three gestures with one and carries the shaft through the handoff. It costs the same as two manual connections. A stopped drive holds both the unfinished lift and the paid order. The rendered replay in `tests/weir_capture.gd` checks all 15 handoffs, including tier changes, and compares offline advancement with live travel after restoring the first order.

The active replay pairs all 32 gates for 416 trade in 21m39s, with at most 23s between gestures. Pass `--dry-weir` to the same replay to balance every gate without spillways for 320 trade in 22m11s, with a 45s maximum gap. The exploratory campaign keeps the first weight for each lift and takes 26m15s with a maximum gap of 52.2s. Set `WEIR_FRAMES` to a directory during the rendered active replay for five seconds of the automatic change at 24 fps. The test compares gate displacement to the centre wheel angle every frame.

## Kingdom Clocks

After the last gate, twelve watches relay the hour from Gale Reach to Emberfall and Crown Weir. The previous arrival sets the next gold departure. Any gear pair can reach the required teal hour for six trade. One pair also preserves the handoff and earns eight more. The first watch shows the correct departure for the fitted pair. Later watches show a live forecast while dragging. A miss costs nothing. Starting a signal costs 280 million brass.

Each clock keys into a working shaft. Gale Reach runs directly from the Apiary train. Emberfall reverses the Rimeworks input and the Crown Weir retains its direction. The driver and follower have 60 teeth between them at a fixed centre distance. The 24, 30 and 36 tooth drivers multiply hand speed by ⅔, 1 and 1½. The load reflected back to the feed scales by the same ratio. The hand clutch disengages after 6½ to 9½ input turns. The spur gears keep turning. Players can fit the next pair during the current run without changing its load.

A matching pair can link two signals once the input shaft has made half its required turns. The incoming signal costs 280 million brass, reserved on linking and refundable until the handoff. A single reservation survives closing the game. A disconnected shaft holds the pin in place. On the last signal players can instead preselect the Weir’s first pair for Dawn. It goes into service when Grand Chime opens.

If the next pair already matches at launch, players can park the gear setter before linking. The dial keeps 60% of the signal load. Changing the pair re-engages the setter for the rest of that signal. On the final signal the player can return the collar to the current pair independently of choosing the first Dawn ratio.

A gold departure in each town unlocks early links for the remainder of the run. The dial jewels record which towns qualify. A matching pair dropped directly on the outgoing teal hour both fits and prepays the incoming clock. For a link made before halfway, the setter can disengage at 50% even if the transmission changed. The original staging route remains available. The rendered replay in `tests/clock_capture.gd` checks early links, refunds, parked loads, stopped shafts, saves, hand travel and entry into Dawn.

The active replay stages the next pair and links every handoff. Use `--manual-clocks` to keep the same pair choices and start each signal by hand. In the saved Kingdom Clocks chapter, manual starts took 21m55s. Linking took 21m01s with the setter engaged throughout and 20m36s with six opportunities to park it. The longest intervals between gestures were 54s, 42.9s and 27.4s respectively. The exploratory replay changes pairs once per watch and accepts the ordinary reward when the departure differs. Set `HOURS_FRAMES` to an output directory on the rendered campaign to record 60 frames at 24 fps in each town. The test checks the input axle, tooth mesh and angular travel of the gear and hand on every frame.

## Grand Chime

Once all twelve watches have passed, link the clocks with V. Each town takes one of three transmissions. Swap pairs until each clock can deliver its requested number of strikes. A bell sounds when the hand passes it, including at the end and excluding the starting position. The final partial revolution determines which sockets give the extra strike. Emberfall runs backwards. The next movement begins where the last one stopped.

Dawn, Market, Vespers and Moonrise each have six scores with a different chord per movement. The three hands share one load and the same input travel. Each performance costs 480 million brass, earns 15 trade plus five per gold bell, and adds a new enamel ornament to every dial. Open rehearsal after the last score lets players arrange their own rhythms without further costs or rewards.

After a gold bell’s first strike, the player can mark the next score’s gold socket while the current score plays. Any subset of the three bells can be marked or cleared. The final strike, trade and enamel use the original sockets. Only then do the marked bells move. The player still chooses the next gear arrangement. The last score has no successor and opens the Sunline alongside free rehearsal.

The rendered replay in `tests/chime_capture.gd` prepares 69 sockets across 23 transitions. It checks the original strike counts against audio events during Dawn, cancellation, invalid placements, save and reload, a stopped drive, offline completion, control panel bounds and entry into the Sunline.

The active replay matches every gold accent. The exploratory replay accepts the first socket giving the right count. Tests solve every score on all three Delta feeds, compare the first performance’s audio events to the requested strike counts, and verify phase, stalling, reload and offline completion. Set `CHORUS_FRAMES` to a directory on the rendered replay to capture a twelve-second rehearsal. Run `python3 tools/chime_movie.py DIRECTORY chime.mp4` with FFmpeg installed to mix the bell sample at the recorded pitches, gains and frame times.

## Sunline

The Crown Weir drives a freight car around eight stations. Six equal spur meshes extend the first lane to the drive pulley. Both sheaves have radius 3.35, with centres 54.4 units apart. The clutch advances the cable by the radius times input angle in radians. Dropping each order reduces resisting torque immediately. Unloading and building follow cable travel, including during slowdowns. Both pulleys retain their phase between trips.

Drag each requested material to its station. Booking a load costs 195 million brass and Undo refunds it before dispatch. A pull from the drive pulley to the far pulley starts a trip. The next order can be prepared on the move. After 24 deliveries the same pull can automatically dispatch the next car on return. Select Disarm before editing that departure. After 48 deliveries a car can unload twice at the same stop.

The first fitted bearing at each station enables joint orders across adjacent markets. A single drag books one floor at every station between its endpoints on that straight, in either direction. The entire order must fit the car and the brass budget. Its preview uses the materials needed after current deliveries, including repeat stops. The payout includes each market completed by that car, even when its neighbor finishes during the previous trip.

The starter car carries two loads. At four deliveries Light takes three loads and earns 12 trade per floor. Heavy takes four and earns eight. Players can switch chassis for the next departure without changing the car on the track. Each neighbouring pair on the same straight raises a market as both stations grow, earning another 12 trade on completion. All six markets and 24 buildings are reachable with either chassis.

The separate replay in `tests/freight_capture.gd` uses the Eastworks checkpoint with the railway and mosaic cleared. It books the first 16 floors individually and the remaining 80 in 20 row gestures. Switching to Heavy at floor four earned 856 trade over 25 trips in 11m33s of simulation. This run includes one second per booking and manual departure, with bearings fitted immediately. It checks the steady cable speed against the equilibrium under load, each trip’s payout against the preview and all six completed markets.

On the same one-second campaign save with automatic departure, switching to Heavy took 12m19s and earned 868 trade. Staying Light took 14m03s and earned 1,224 trade. Add `--rail-light` to the active replay to compare. The standard exploratory route stays Light and dispatches manually. Tests cover the rope path, tooth phase, load changes, save recovery, a disconnected clutch, double deliveries and offline departures. Set `SUNLINE_FRAMES` to a directory on the rendered active replay to record seven seconds at 24 fps.

## Sunburst

When the last freight car returns, tap Sunburst or press **V**. The eight Sunline stations become enamel presses. Each flips a fixed set of tiles. Running two presses on the same tile turns it back to blue. Match the six tiles in the top row, then drag between the pulleys. The next design can be set and queued while the first travels. Each lap costs one billion brass and adds a ray to the Eternal Sun in Meridian.

The first six designs teach three individual presses. Designs 7 and 17 introduce paired dies. The last twenty have four solutions each. Holly and Ivy each earn six extra trade on top of the eighteen per ray and demand more torque. The lightest program can have more presses than the most profitable one. The one-second replay minimizes load and the four-second replay maximizes trade. Their earlier gearing choices affect the trip time.

For each of the last 20 designs, flipping Holly together with Elm and Fir preserves all six tiles. Ivy does the same with Fir and Grove. These independent swaps expose all four possible plans for a matched ray. One heavy press earns 24 trade and both earn 30 before the crown. The brass preview holds gearing fixed and excludes the optional crown. The speed estimate assumes steady motion under the initial load. Releasing presses changes the load during the lap. The Sunburst counter includes only its own trade. The economic ledger still combines freight and glass.

The rendered replay in `tests/enamel_capture.gd` checks all 80 late combinations and sends the highest trade plan for each ray. It checks press registration, cancellation, refunds after save and restore, stopped shafts, the brass forecast, crowns and entry into Eastworks. The two heavy presses add 240 trade across the last twenty rays, bringing the complete run with 48 crowns to 1,392 trade.

Each arm swings over the track and its ram drops as the assigned tile passes beneath it. The replay checks contact geometry and tile changes on both straights. Delivery requires a full lap, even if the last press is near the start. The prepared program locks at dispatch. The replay checks the load of each trip, a disconnected drive, recovery of a queued trip from disk, offline advances versus half-second steps, all 48 finished patterns and the assembled halo.

After the last tile clears a punch, drag the roller in its column to the station to disengage it for this lap. This removes 0.48 N·m per standard press or 1.96 N·m per heavy press before reflection through the shaft ratio. The car keeps its base 1.25 N·m load. Finishing with all presses disengaged adds a turquoise crown and six trade. After the 48th ray, servicing each used station once restores all missing crowns and their trade. This also works on earlier saves.

The first manual release teaches a press to trip its own clutch. At departure the car takes the trained cams for its design, leaving the last active press under player control. A queued design inherits releases taught during the preceding lap. Each cam trips at the shaft angle where the punch clears its last tile. The solver splits the step there, sheds the load and reevaluates the governor. The same events apply to offline travel. The final press needs a manual pull for the crown.

Run `godot --headless --script tests/mosaic_capture.gd` and repeat with `-- --keep-dies` to compare the same 48 designs on the Eastworks fixture. The replay uses one-second decisions.

| Sunburst strategy | Manual releases | Duration | 95th percentile gap | Longest gap |
| --- | ---: | ---: | ---: | ---: |
| Leave all presses engaged | 0 | 20m24s | 22.5s | 47s |
| Manual release in 0.13.467 | 164 | 19m03s | 9s | 19.5s |
| Train the cams | 48 | 18m56s | 14s | 26s |

Both hands-on runs earned 48 crowns. The test measures known solutions. These figures exclude end-of-run servicing. For screenshots, set `NORTH_SHOTS` to an output directory and use a graphical Godot session.

## Eastworks

After ray 48 the exposed gear at the Sunline drive powers a new street. Drag from a turning gear to seat adjacent idlers for 65 million brass each. You can branch from any wheel. Both towers must be connected before the bridge, and on the first terrace the first tower must finish rising before the bridge can queue. A lift locks the preceding route. Undo refunds loose idlers. The temporary deck folds away as the bridge rises, leaving only the player's train and the truss supporting it.

Hold an empty tower, weight or bridge to trace a shortest route back to a turning wheel. The preview avoids capped shafts and other unbuilt lifts. It quotes the full lift load and steady speed at the current ratio. Release on **Fit** to buy the whole branch or release on empty ground to cancel. Adjacent taps still buy a single gear. Draw by hand to choose a different route. Straight strokes fill missed sockets even when the pointer moves several pitches between frames.

The Twinfalls panel counts only bonus trade already earned. Each 15 pays for a second pump line at one of 24 eligible sites. Each of the four rows starts without an upstream station. Unspent trade contributes to brass income. The replay in `tests/branch_capture.gd` alternates tower order and catches every weight halfway. The serial run (`--serial`) took 45m39s and the linked run took 36m56s of simulated drive and decision time. Both fitted 366 gears in 128 branches and earned 1,360 trade. Of that, 280 funds 18 pump pairs with 10 left over. This measures a scripted route through all five terraces, excluding time to learn the controls.

The Crown Weir runs the lifts in sequence by default. From the second terrace, fitting the second tower in time exposes **Link** on its gear. The auxiliary drum shares all the idlers. Its cable adds 1.8 N·m plus 0.12 for each terrace above the first and 1.2 for each floor above ground level, before gearing. Start the taller tower on the main hoist to reduce this cost. Both cables take up one turn per output turn. **Split** brakes the auxiliary drum until linked again or the first tower finishes. Once both linked towers are halfway up, the bridge gears can engage early. They add load immediately. Both towers still have to finish before the bridge cable moves. When they finish together, neither tower contributes travel to the bridge.

The estimate compares the remaining turns on the first lift at the forecast shaft speeds. Each shared turn replaces two single turns. The second tower finishes the same remaining distance after this overlap either way. The estimate excludes acceleration, new gears and later shifts.

Each local tower needs 4½ to 5½ turns and the bridge needs 5½ to 6½. The load increases by 0.19 N·m per installed wheel before the upstream transmission ratio. A lifted tower or bridge earns nine trade. Passing through the marked socket earns another fifteen per street unless you send its counterweight to the bridge for a 75% reduction in bridge load. While the bridge rises, drag from the bridge back to the weight to catch it once. Each gold segment saves one trade, paid when the bridge opens. Halfway up, seven whole segments remain. The weight stops at that height and the bridge returns to full load. The segments track shaft travel, so stopping the drive preserves the offer. All three routes reach all five terraces. The active replay uses the weights and the exploratory replay banks the trade.

On the Eastworks chapter save, `tests/east_weight.gd` compares all 40 bridges with matching starting states and 0.25-second steps. Bridge motion alone took 14m 20s with full assistance, 16m 06s with a halfway catch and 17m 50s with the weights untouched. Including tower rewards, those choices earn 1,080, 1,360 and 1,680 trade respectively. The active campaign uses full assistance. Hands-on uses the brake described below.

Run `godot --headless --script tests/east_replay.gd` with and without `-- --catch-weights` to compare complete streets at one-second decisions. The catch route queues each weight when the second tower is at least 75% raised and pulls it back at half bridge travel. The weight only assists the bridge. Across 40 streets, the catch route takes 48m 59s versus 47m 17s for the active route. Summing only the part of each pointer gap beyond 15 seconds gives 3m 44s versus 11m 28s. The 95th percentile gap falls from 23.5s to 17.7s. These are scripted timings. A player can queue the weight earlier or leave it alone.

From street 17, the dial on a sent weight toggles a persistent brake. The stop is set in bridge shaft turns. If the pump fund is partway to the next multiple of 15, the brake reserves the exact shortfall. From an empty fund it reserves eight, then seven on the next bridge. The setting takes effect on the current weight only while the mark is still ahead. A hand catch overrides one stop. After 24 pairs all further braking is manual. Trade posts only at full bridge height.

Run `godot --headless --script tests/east_replay.gd -- --hoists --link` to fit 128 branches, link 32 hoists and use the brake after 16 halfway catches. This route finished the streets in 36m30s with 293 bonus trade, then spent 285 on 19 pump pairs in Twinfalls (46m00s). The longest Eastworks input gap rose from 25.5s to 28.5s. Time beyond 15s per gap fell from 688s to 621s. These differences include route selection, tower order and simultaneous hoisting. The brake alone cannot account for the speedup. The separate bridge simulation covers all 15 starting balances modulo the pump price, the cap, late attachment and offline operation.

Add `--plan-streets` to try the early bridge and plan ahead. From street 17, when the bed finishes unfolding at 48% bridge travel, reserve one of the next two towers. The exact branch price comes out of the balance immediately. Undo returns the deposit. When the bridge opens the reserved gears engage through the normal fitting rules. The last crossing offers a four-turn west pump preview. Fitting the east pump and sending the fill still takes place at Twinfalls.

On that scripted route the 40 streets took 36m13s and still earned 293 bonus trade. The 95th percentile gap between actions fell from 28s to 16s, the longest from 28.5s to 19.5s. Summed time beyond 15s per gap fell from 621.3s to 47.5s. The replay groups these pauses by the machine state after release. It measures opportunities to act, not the time a new player takes to understand them.

The stonework beneath each street follows its installed shafts. Wide seats support tower loads, while facing hoists on successive terraces share a span below the Twinfalls pump beds. As the bridge rises, its foundation extends from the inlet over the first 48% of travel. The jig retracts toward the outlet and the foundation joins the truss in one static mesh. The shafts retain their 3.4-unit pitch. Set `NORTH_SHOTS` to a directory and run `godot --script tests/east_survey.gd` for the completed overview and a close inspection. This checks the bearing clearance inside the trim for both the saved layout and every available socket filled.

The street replay traverses every mesh from the Sunline, checks tooth phase on all branches and verifies that the drive angle matches travel under load. It also tests refund, saved queues, offline progress, a disconnected shaft and every transformation in the rendered overview. Set `EASTWORKS_FRAMES` to an output directory on a rendered replay to record the first bridge retraction at 24 fps. The replay checks that the deck remains seated in the bridge bearing. The overview uses two instanced meshes with the same 34 tooth positions and skips bevels at a distance.

## Twinfalls

After Eastworks, press Enter in Northreach. Twenty-eight waterworks link the terraces. Each gets power from the source gears of two streets. The lengths of the player’s routes set the water requirements after the first five basins. Each site has five basins. Every seventh site starts a new terrace.

Drag a matched gear pair onto each coloured shaft. Before releasing a card, check the tank preview. A single gear suggests the turn count that would fill its tank exactly, when possible. The other cards recalculate at that count. When both tanks match, the preview quotes the cost, trade and estimated time at steady speed. The running basin keeps its own gears. Tap a fitted ring to clear a draft slot. Clearing both restores any learned solutions.

The first waterworks teaches four input turns. A 20-tooth driver with a 40-tooth follower turns the pump twice in four turns of the drive. Reversing the gears pumps eight measures. The next six sites let the player choose two, four, six or eight input turns. Terrace two adds a 36-tooth driver and a 24-tooth follower for a 1.5× ratio.

Each basin costs 1.65 billion brass and earns five trade plus two per input turn. Drag the gold handle to preview the output and release at a matching stop to commit. One job can queue behind the running pair. After the first waterworks of each terrace, diverting pressure from the preceding station costs six trade and reduces one pump’s load by 75% for the rest of that site.

Drag Prime over a crank to see the torque reduction and expected time left on the current fill. Continue across the other crank to preview both pumps. Release there to spend six Twinfalls trade and 15 Eastworks bonus trade together. Return to the first crank to buy just that line or release away from both to cancel. If the second line is unaffordable the two-pump gesture buys neither. The pressure lasts for the rest of the site and preserves any bypass, current progress and queued ratios.

Eastworks supplies the optional second pressure line. The 120 ordinary lifts keep their 1,080 trade. Only the surplus from detours and recovered weights is available. Drag the primed crank to its counterpart to spend 15 bonus trade and reduce the other pump’s remaining load by 75% for this site. This lowers ongoing brass income. The estimate compares the current fill at steady speed with and without that relief. Neither the shaft position nor the required turns change.

Run `NORTH_SAVE_TEST=1 godot --headless --script tests/east_replay.gd -- --catch-weights --link` with an isolated save directory. The halfway catches supply 280 bonus trade, enough for 18 of 24 possible links. The replay takes the first 18 and leaves 10 trade. On the Eastworks chapter fixture this shortened Twinfalls from 49m 35s to 46m 59s. The two chapters together saved 54 seconds after allowing for the extra 102 seconds spent catching weights. These scripted figures use the same routes and pump ratios throughout.

After five completed basins, the handle can reuse a finished pump combination at any turn count that fills both tanks exactly. Only the two ratios are learned. The estimate uses steady speed under the next load and excludes the time remaining on the current job. On the fifth basin of each station, the preview also shows the sum of the two ratios. For example, filling four and eight measures in four turns leaves three measures per turn for the gardens and earns 13 trade. Doing it in eight turns leaves 1.5 measures per turn and earns 21 trade.

Six- and eight-turn fills carry freight. Once the basin is half full, the player can disengage one hoist for the rest of this fill. That pump sheds 60% of its remaining torque demand after priming. The crate holds its height and the basin earns three less trade on completion. The same shaft turns still deliver the requested volume. Neither the queued job nor the permanent garden ratio changes. The active replay takes every available bypass and the slower routes keep both hoists engaged.

The active and assisted routes minimize input turns and prime a pump. The exploratory route maximizes trade and leaves the pressure gates shut. The replay measures shaft travel and gear phase, checks each connecting rod and piston, and compares offline operation with a stepped simulation after a save. It also checks the volume of every finished basin against the original order. Set `FALLS_FRAMES` to an output directory on a rendered replay to record eight seconds of the two pumps at 24 fps.

Run `godot --script tests/bench_falls.gd` for a repeatable CPU comparison on the restored terraces. The probe holds the input stationary for 16 samples, then accelerates and decelerates through four turns in 256 samples. It checks the signed travel of every pump, gear contact, rod alignment and the positions submitted to the renderer across close and wide views. The output gives median and p95 update times in microseconds for each district. Use the same machine and renderer for comparisons. With `--headless` the dummy renderer skips checks of submitted instance matrices. With a display, set `NORTH_SHOTS` to a directory to capture the close and wide views plus eight crank positions. The inspection camera follows the first pump of the last station. Its output turns twice per shaft revolution. The test projects the crank and slide pins from shaft phase and rod length and checks their dark caps in the rendered image. It also measures rod insertion and collar clearance on all 56 pumps.

To record the same assembly over a complete input turn, set both `NORTH_SHOTS` and `PUMP_FRAMES`. The probe writes 240 JPEG frames in place of the eight stills. At 30 fps this shows a steady input of 7.5 rpm and an output of 15 rpm.

```sh
NORTH_SHOTS=inspection PUMP_FRAMES=inspection/pump godot --script tests/bench_falls.gd
ffmpeg -framerate 30 -i inspection/pump/%04d.jpg -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart twinfalls.mp4
```

## Hanging Gardens

After Twinfalls, press 4 in Northreach or select Hanging Gardens above the final basin. Draw between adjacent waterworks or tap one stop at a time. Visit all the dew stops in any order and end at Bloom. Returning to a previous stop retracts the route. Hint searches for a short solution from the current path and suggests a step back if the path is blocked. Later terraces add more dew stops and closed sluices.

Each garden costs 1.25 billion brass when the route connects. Each link takes 1.65 measures of water. The final Twinfalls gear pairs at the source supply one measure per output revolution per pump. Priming still reduces the reflected load. Planting takes one more turn of the common input. The next route can be staged while the first runs. Seven trade is guaranteed and fruit adds twelve. V inspects the active or most recently planted garden. Enter returns to the pumps.

Twinfalls stations with both valves primed can irrigate downstream links while the source fills the upstream links. Look for two blue drops. Among eligible stops inside the route, the game selects the one that minimizes the time in shaft turns until both sections are full. It skips a split that saves no turns. Before the last link, the dashed path previews the complete route including Bloom. The quoted turns include planting. A shorter turn count can still draw more torque and reduce rpm.

Each section consumes 1.65 measures per link at the rate set by its own final pump pair. Both loads initially reach the drive. When the first section fills its clutch releases at that exact shaft angle, including during offline play. The remaining pump finishes the other section and drives the planting turn. Previously saved fills without a second pump finish on the single supply. Unlinked waterworks still reach all 112 gardens.

The replay finds both a shortest route and a fruit route for all 112 gardens. It checks dragging, tapping, undo, saved queues, loss of drive, offline completion, water travel and growth. The active and assisted routes minimize distance. The exploratory route collects every fruit.

Run `NORTH_SAVE_TEST=1 godot --headless --script tests/east_replay.gd -- --catch-weights --link --paired` with an isolated save directory. The one-second replay earns 280 bonus trade, spends 270 at 18 waterworks and uses two supplies in 111 gardens. The Gardens took 21m29s compared with 31m26s on the chapter save without the 18 links. Both used the same shortest paths and earned 808 garden trade. The 95th percentile gap between inputs fell from 15.0 to 8.1 seconds. These scripted runs exclude learning time.

## Rain Choir

Press 3 in Northreach after planting the last garden. Each irrigation route seeds an eight-beat pattern at its destination. Slide a band of pins left or right and match the number of pins in each column to the target. Pins wrap around. The first three performances teach a single band, then a second joins. The second terrace introduces three-part chords. Later terraces add denser patterns. Hint searches for a solution that changes the fewest bands.

Each score costs 875 million brass. A turn of the music box consumes 10.5 measures of water. The installed pump ratios determine the cylinder speed and the load reflected back to the drive. Each pin sounds as it passes the front reader. A stopped drive holds its position. One performance earns 9 trade. Encore plays twice for 24 trade. During the first turn, tap a gold ring to add a harmony note on a quiet beat of the second turn. This extends a single play by one turn for 19 more trade or adds 4 trade to a planned encore. Both paths pay 28 on completion. One score can wait in the queue. Its estimated duration starts at changeover, when the new pump load replaces the live one.

Three completed harmonies unlock quartets. A matched lead and three automatic followers cost 3.5 billion brass. Each of the four cylinders can play a bass note on one upcoming pin. The ring follows the reader and disappears when its last available pin passes. The chosen band and beat persist across a save or stall. The extra 6 trade pays at changeover, including offline. A single turn with bass earns 15, an encore with bass earns 30 and a harmonized encore with bass earns 34.

The scripted exploratory quartet route plays 31 leads and 81 followers. With four seconds per arrangement decision, the baseline earned 1,084 trade in 19m34s. Adding reader taps with `--bass` sounded 107 of 108 possible accents and earned 1,726 in 19m32s. The 95th percentile between inputs fell from 29 to 9 seconds and the longest gap from 44 to 23 seconds. Both routes have the same shaft requirements. Sampling accounts for the small timing difference. These timings model input opportunities, not human play speed.

Active and assisted replays play each score once. The exploratory replay chooses encores and collects the harmony bonus. Tests check cylinder phase and triggered note counts, preserve a drag through a score change, stop the drive and compare a saved queue against continuous play. Set `SCORE_FRAMES` to a directory on a rendered active run to capture the final performance at 24 fps. The accompanying `notes.csv` records the zero-based frame and starter sample number for each note.

## Duets

Each channel can earn both Balance and Chord. Compare the predicted time to finish the current cylinder with one or two pumps. Both estimates use the remaining water, reflected load and available gear ratios at steady speed. Actual speed changes with inertia. Disconnect the drive and both estimates show a stall.

For a controlled comparison run `godot --headless --script tests/focused_route.gd -- duet --explore` with and without `--duet-guide`. Both collect 90 medals with four-second decisions. The guided replay engages the second pump when the forecast is faster. These chapter saves start with fixed pumps. The campaign report measures the pumps installed by each full replay.

## Skywire

After the last Rain Choir score, use the comma key in Northreach or select Skywire on the survey. The two corner winches draw water through the gears previously installed in Twinfalls. The western and eastern winches each start with two units of lamp load. Each drag from a connected tower to a neighbour extends supply. Every tower has a single inlet. Replacing an inlet transfers its entire branch. Cycles and disconnected sources are rejected. The old branch remains powered until the new cable seats.

The next connection can start at the tower currently being wired. It has no mechanical cost until its winch engages. A lamp load of one, two or three requires 10, 12 or 14 measures of water for the span. The projected load on the supplying tree sets the resistance. The two winches share the drive with the music boxes. Balance medals earned on the corner pumps lower their resistance, but Duets and the Crown Charter are optional.

In the 3D inspection view, the six lanterns attach on odd twelfths of the span. The leading segment is split at the carriage between cable and pilot line. Its wheel turns by the distance along the sagging span divided by wheel radius. Inspection follows a queued cable automatically. The camera takes the nearer of the two side views and pulls back for the transfer.

Six finished cables unlock separate winch ratios. The gear pair multiplies both pump speed and reflected torque by 1, 5 or 9. A shift preserves paid-out length. The new ratio applies to subsequent shaft travel. A stationary drive cannot pay out cable. A setting persists across queued spans on that side. Estimates use steady speed at the proposed load and include automatic transmission shifts.

Run `godot --headless --script tests/skywire_capture.gd` to replay the two branches from the chapter save. Four shifts took 5m05s. Keeping direct drive (`-- --direct`) took 8m28s. The longest interval between gestures fell from 46s to 23s. Both runs earned the star. These simulated times exclude the optional Duet assists.

Each new tower earns 14 trade. The first completed layout with 28 load on each side earns a permanent 180 extra trade for this era. Moving branches later cannot duplicate that bonus. Night Post opens at any split. With all roofs lit, Balance hint checks for one move and then two moves to reach 28 each. For longer repairs it extends a tree whose path stays in the winch’s own two rows. Each such step permanently extends one of these paths until a short solution becomes available. Each half carries exactly 28 load. The input replay solves 128 seeded layouts using the hints and tests moving a seven-roof branch with one drag. The independent chapter test reaches 544 trade in about 8m 28s without Duets, including one cancellation and a look at the working cable. It then moves a whole row to test a 13 / 43 split and restores the balance. The full campaign replays do their optional performances before Skywire and use two different layouts.

## Night Post

Connect the 26 roofs in any valid Skywire layout. Neither the balancing star nor Duets are required. Each winch has its own rail car and both share the drive. The chapter picker starts at about 13h 58m on a route that skips Duets. The full automated route plays optional Duets first.

Each of three rounds serves every roof once. Letters fit four units, parcels fit six and instruments fit eight. Each round changes the weights at the individual addresses. Tap stops in order to pack the car, then dispatch from their shared winch. The car follows the installed tree to the common ancestor of each pair of stops and returns to its own winch. Each delivery earns 12 trade. Tap the gold ring on the last approach to stamp it for 4 extra trade. The red route shows the current trip, white shows the planned trip. One more trip can wait in the queue. Editing the queue does not change the current load or give early credit. Rewiring between trips can shorten routes without undoing deliveries.

Each tray upgrade changes the pinion. Letters use 1.2 measures of water per span at cruise, parcels 0.9 and instruments 0.6. Express unlocks in round two and halves those amounts at a higher torque requirement. Shifting preserves shaft progress within the span. A loaded car costs more torque until its parcels are unloaded. A stop costs an extra 0.22 spans of input for each acceleration and braking ramp and 0.44 for the stationary turntable. Straight junctions preserve velocity unless the next order is due. Runs saved with the earlier drive finish on the old gearing.

A badge shows the extra spans from appending a stop. Every edge from the new address to the current return path adds two spans. A roof on that path adds none. Its delivery earns 6 extra trade when the car arrives from a child roof. Carrying it outbound adds weight and the extra halt takes time. On the opening line, the nearest two roofs earn 24 trade outbound or 30 farthest first, before postmarks. Swapping the order or sorting updates the prediction. The receipt follows the actual direction of arrival, including during offline progress.

The map estimates travel at steady speed, accounting for turns, each load drop and automatic gear selection. The estimate excludes time waiting in the queue. The optional sort follows each branch out and back once, unloading on the outward leg. This minimizes spans on the installed tree. The fastest order can differ because turns and cargo change the timing.

At a delivery the roof lowers the parcels, then the paired hatch leaves close. Wheel rotation follows the actual distance travelled, including acceleration and braking. The next car starts only after the first returns home.

The chapter test took about 13m 22s with one queued trip and 78 postmarks. The 31 trips earned 1,452 trade. Run the chapter alone with `godot --headless --script tests/focused_route.gd -- post` and add `--explore` for the reverse packing order with slower decisions. The independent comparison in `tests/post_model.gd` uses the same layout, no postmarks and Express whenever available. One order at a time took 16m 30s across 588 spans. Grouping them into 30 trips took 11m 57s across 374 spans. Single trips earned 936 trade. The grouped route earned 1,140 including 34 return bonuses. The comparison excludes decision time and measures each trip to the next whole second.

## Sky Bells

After all three Night Post rounds, a six-position dial couples to the car wheel. Each of the 26 roofs has a target note in each of three movements. Prelude steps forward one beat per span. Mirror reverses the dial. Counterpoint advances one beat horizontally and two vertically. The hand follows actual travel, so it stays still through a turntable stop. Changing speed preserves phase. The hydraulic winch draws from the selected Twinfalls pump and uses the current Duet relief, gearbox and drive. Each strike removes one unit of load.

The starting beat and destination order determine which combinations fit. A car carries up to four bells from a single winch. Passing an unselected roof never spends a bell. The route must match every selected target before departure. The player can make a single trip to any remaining roof by choosing its starting beat. No particular layout, Duet, prestige or linked strike is required.

Each strike lights one collar on the mast and awards 18 trade. Each additional strike in a phrase earns 8 more. The separate chapter model test uses the same post routes with no Duets. Its grouped Express run plays 32 phrases in 359 seconds of drive time. Single-bell Standard trips take 880.5 seconds. The campaign report also includes time to choose beats, stops and winches.

While the car runs, Compose next lets the player arrange one following phrase. Bells already aboard are reserved for the current trip. The next order and starting beat survive a save and engage only on return to the depot. Unsent drafts remain on the board when the car arrives. Each new movement introduces its dial rule before accepting a phrase. Encore has a separate score editor.

Run `godot --headless --script tests/focused_route.gd -- skybells` with a temporary save directory. Add `--queue-bells` for the same 32 phrases with overlapping decisions. With one second per decision the scripted chapter took 495 seconds sequentially and 368 seconds with 29 reservations. Both earned 1,772 trade. The 95th percentile between inputs fell from 15.5 to 9.5 seconds. These figures include input time. The 359 seconds above measure drive time alone.

### Encore · optional optimization

Each movement card shows the trade available from the planner’s route, accounting for bonuses kept from older saves. **Find link** groups recorded trips that share a replacement phrase. It picks a group that can improve the record independently, preferring fewer replacement trips. If the current arrangement is worse than the record, it can combine groups. The selection previews the projected trip count and reward. A single replacement also shows the route and stop order. Lifting changes the working score. A one-step undo remains available in the editor until dispatch or restoration. The best score remains separate.

The Encore model replay starts with both a 26-trip score per movement and a linked score of 8, 12 and 12 trips. On the chapter rails both reach eight trips per movement. The linked score earns 64 additional trade across six group edits. The test checks the preview against each payout, verifies that untouched trips keep their order and checks the reward floor for older saves.

At the end of Sky Bells each movement keeps a score of the successful trips. Select any number of phrases to lift from that score, then send new combinations. The winch still needs torque, changes speed as the car unloads and waits for the return before registering the phrase. The restored collars stay in place. A record requires all 26 bells. A new personal best adds 8 trade per trip saved. Slower runs and ties pay nothing and leave the record intact. Encore is optional and its time is excluded from the first restoration timeline.

Each bell fixes the six-position dial on arrival. The planner uses that property to enumerate playable sequences of one to four bells. It then searches for the fewest disjoint trips covering each winch's remaining roofs. A minimum is shown only when proven. For a costly search, the game offers a playable plan and labels it as a suggestion. The chapter fixture can finish each movement in eight trips. The alternate Skywire layout needs eleven trips for Counterpoint.

Restoring a saved score reopens phrases that no longer work on the installed rails. Their old trade and record remain protected. Builds before 0.13.379 saved only total linked strikes. These saves keep the original bonus as a floor. New records must exceed the old combined link count before adding more trade. An old trip in flight can still finish.

## Duets

After the Rain Choir, press the period key or choose Duets. Two neighbouring music boxes can play together wherever the player laid an aqueduct in the Hanging Gardens. Every channel has two optional medals. Finishing both arrangements keeps both medals and installs the most recent setting. Repeating an arrangement cannot multiply its reward. Changing settings is free and preserves all previous restoration work.

Drag from a supply station to its neighbour or tap both in order. The gold reading is the water delivered per input revolution. The other reading shows the added load with the selected pump gears, priming and current Balance settings. Slide the second cylinder or the teal row to change the offset. Each simultaneous pair of pins counts once, so two pins opposite three produce six pairs. The two settings use the lowest and highest possible totals across all eight offsets.

- Balance lowers the resistance of both endpoint pumps by 12 percentage points per incident Balance channel.
- Chord adds 32 trade per channel until replaced.

The water divides equally between the two cylinders. Together they consume 21 measures for one performance. Tap the ring on the second cylinder to add its pump, or tap again to release it if the drive stalls. Already delivered water stays in the system. The two rotors track the same angle while the second set of pins retains the selected offset.

The active and assisted routes tune every channel for Chord, using the second pump, then refit one channel for Balance. The exploratory route runs each channel on one pump for Chord, then adds the second pump on each Balance replay. The checks cover both input gestures, cylinder phase, a disconnected drive, changing pump load, save recovery, offline completion and repeat rewards.

## Crown Charter

This optional optimization puzzle opens after one duet. The 28 pumps and the waterways the player built form a bipartite graph. The smallest number of Balance channels covering all pumps equals 28 minus the size of a maximum matching. The rest of the channels can supply trade. A disconnected garden can still earn the crown because every pump is a destination on at least one route. The player can use any optimal layout.

On the active layout, 14 Balance and 31 Chord links deliver 992 trade while protecting every pump. Signing fits known settings and never awards medals. The test starts with all Chord medals, earns and switches away from one Balance setting, then signs and runs the 13 missing arrangements. It takes about 7½ simulated minutes with a single pump per performance. This excludes the time to solve the layout and runs separately from the campaign timing tables.

Completing a signed layout activates both bonuses on every channel where both medals have been earned, including medals acquired later. Switching arrangements preserves the crown. The reward is local to the restored kingdom.

The chapter picker opens the charter with 45 Chord medals. Its 14 missing Balance performances can run in sequence. The player prepares one future arrangement at a time. Reserving the next pattern consumes no water or torque, and cancelling leaves the live cylinder phase unchanged. At the end of a turn the new fittings take effect before the next pump connects. A saved queue also runs during offline progress. An unsubmitted slide stays editable if the current duet ends during the gesture.

The separate test in `tests/charter_queue.gd` follows these 14 performances with both pumps, allowing time for controls and tracking camera travel. It checks a cancellation, a stopped drive, recovery, a late release and the resulting 59 medals. Run the same test with `-- --manual` to visit the plan after each performance. With one-second decisions and both pumps, the queue took 5m 01s and the manual route took 5m 45s from first Play through the crown. These times exclude layout design. Both runs earned the same 59 medals.

## Four-second decisions with optional assists

Run `python3 tools/fieldwork.py /tmp/clockhaven-fieldwork` from the project root. This uses a temporary save folder. CI runs the same test alongside the two standard routes and publishes `inspection-fieldwork` with a CSV timeline and a summary. The replay uses the slower route’s four-second decision setting and takes optional hands-on actions. It preserves the low ratios in Gale Reach and the slower lifts on the North Causeway. It fails if any section after the Crown beacon goes more than a minute between pointer gestures.

The assisted replay finishes the North Causeway at 12:52:41, the Crown Weir at 13:16:31, Kingdom Clocks at 13:37:36, the Grand Chime at 14:00:13, the Sunline at 14:10:57, Sunburst at 14:30:28, Eastworks at 15:18:46 Twinfalls at about 16:02 and the Hanging Gardens at 16:38:54. The longest recorded gap was 60 seconds at the Apiary. The opening and Crown have no pointer trace. A script knows when each action becomes available, so these numbers cannot measure how easily players find the controls.

| Section | Optional action | Longest gap before | With action |
| --- | --- | ---: | ---: |
| Crown mill | Oil each cut around 45% depth | 56s | 31s |
| Lantern Arcade | Pass power from the teal lamp to the gold lamp | 73s | 31s |
| Frostmere | Split seams while raising one site at a time | 63s | 21.5s |
| Gale Reach | Trim each sail near halfway through the lift | 90.48s | 41.08s |
| Opal Orchard (chapter save) | Queue the second tree during each row’s first lift and graft the rest | 75.5s | 51s |

The full campaign comparison holds other assists enabled in both runs, including the Fleet, Skyway, silk cards, rim stops, Highlift water, organ bellows, lock cams and Delta pumps. These five changes together removed 24 gaps over a minute and saved 23m16s through the causeway.

## Revisiting the kingdom

After the final timed section the replay tests every survey destination against its actual camera mode. The opening test checks all nine destinations beyond Crown Weir while locked, arrow navigation and cancellation on a new save. The assisted campaign uses the survey to begin Grand Chime and Sunburst at their unlock thresholds. The final checks cover all 42 destinations and verify that looking for a medal leaves the selected duet unplayed. The restored replay checks keyboard travel, clicks, cancelled drags and the angular position of every Luminarium spindle after travel.

The rendered campaign also records 64 samples of the main gameplay update after 16 warm-up steps in each of six views. Find `industry/survey-updates-us.json` in the seven-day `inspection-campaign` artifact. Each entry is a CPU callback duration in microseconds. The test advances the drive at 60 simulation steps per second and excludes rendering and presentation waits. Use the frame overlay in the downloaded build to check actual frame times.

## Finding long gaps between gestures

The Compare campaign timelines job compares the active, hands-on, assisted and exploratory replays. The standard active replay fails if any recorded section goes over a minute without a pointer gesture. Download the `campaign-pacing` artifact and open `campaign.html` offline to compare any pair of runs. The artifact also includes `active.csv`, `hands-on.csv`, `fieldwork.csv`, `explore.csv`, `pacing.csv`, `active-fork.csv` and `pacing.md`. Run `python3 tools/campaign_report.py path/to/industry` to regenerate the comparison. Set `NORTH_CADENCE` to a writable CSV path when running `tests/industrial_route.gd` to record a route locally. Append `-- --hands-on` to run the combined strategy. Compare each section’s duration and exit balance together since earlier decisions affect later purchases.

The first two rows give simulated Eternal Sun and Crown times with empty gesture fields. The remaining rows each cover one section from Crown freight onwards. The `duration_s` column measures that section alone. The `cumulative_s` column includes the opening and all earlier sections. Sort by `longest_s` and use `start_s` to locate that gap on the campaign clock. The summary compares six milestones through Daybreak with the pacing targets. Those times alone cannot establish that each phase is complete.

For CI performance, `wall_s` measures elapsed test time between section reports. The first interval includes startup. The `updates`, `update_s` and `update_p95_ms` columns count and time the synchronous game updates requested by the replay’s drive steps. Wall time also includes gestures, assertions, setup and any screenshot waits. Use the rendered benchmark for GPU frame times. Each headless campaign allows up to 13 minutes with a three-minute limit on silence. The rendered campaign has a 25-minute limit with the same silence check.

The rendered campaign takes one frame per screenshot through Night Signals. From Dawn Carillon onward, some skyline views need a second draw to settle. Set `NORTH_FRAME_AUDIT=1` with `NORTH_SHOTS` to compare each single-frame capture to a second draw byte for byte. The audit fixes the lagoon shader clock in memory so moving ripples cannot mask other changes. Normal captures keep the animated water.

The replay logs real seconds per chapter separately from simulated player time. The final capture summary measures rendering and readback, extra audit draws, and time the main thread spends waiting for PNG writes. A background writer handles one screenshot at a time and the replay checks the final file before reporting success.

The report counts time between releasing a pointer and pressing it again. It includes section boundaries, camera flights, keyboard use and scripted probes. A long gesture stays active until release. The Prism-specific figures above track gameplay events, including completed lenses. Both measurements identify places to inspect in a playtest. Neither measures how long a human takes to decide.

## What earns, what limits and what persists

| Stage | Player decision | Economic effect |
| --- | --- | --- |
| Winding bench | Turn the crank and fit the loose gear | The first six notches fund a mill. Later strokes supply a capped burst of torque. |
| Central plate | Choose workshop upgrades or save for the next district | Brass buys permanent capacity for this era. Upgrade prices generally rise by 1.85× while marginal production depends on shared load. Check the Book for net rates. |
| Sunwheel | Fit a local ratio, turn the rim while saving and choose when to shift | Light terraces favor speed. The tower favors reduction and the sails favor overdrive on the direct route. Finishing the windmill doubles spring charge per stroke. |
| Starwatch | Upgrade the Skyport or finish the orrery | Skyport levels increase output and load. Starwatch adds yield and unlocks the Bell with Skyport level three. |
| Bell and branches | Rewind early, fund trade, add torque or run both branches | Cloudspire raises brass per turn. Tideforge adds 3 N·m per stage and a smaller yield bonus. Running lifts together increases reflected drag. |
| Meridian | Complete four lifts to drive Dawn Gate | A Bell reset earns +0.5 permanent production multiplier. Finishing Meridian earns +2 total and one sun. Future jobs require their base angle divided by the square root of (1 + 0.5 × suns). |

Torque is instantaneous. The spring stores up to three revolutions of assisted input travel. A heavy load stretches that assistance over more time. A stall preserves the remaining charge. Only brass is spent. The live N·m reading during a lift is its load torque, while the Book shows output torque. A 24-to-16 pair turns the drum 1.5 times per shaft revolution and reflects 2.25 times its drag. The 16-to-24 pair reflects 4/9. Compare estimated completion times since the faster ratio can slow the motor more than it helps the drum.

## First shaft readings

The first-fit comparison divides the required shaft turns by the simulated lift time, including acceleration. A fresh Gearmill takes 1.59 turns. With no added winding, the 18 → 18 pair averaged 14.46 rpm over 6.61 seconds and the 24 → 12 pair averaged 15.99 rpm over 5.97 seconds. Starting torque falls from 7 to 3.5 N·m. The faster pair doubles output speed for a given motor speed, and the increased load slows the motor.

The live gauge includes shaft drag. The gearbox inspection compares steady speeds at the current load and spring boost. `tests/first_minute.gd` checks average rpm and lift time against a 240 Hz replay. `tests/first_shift.gd` checks the visible driver and driven wheel against travel on both shafts, including acceleration after a shift.

## Trying the first Sunwheel gears

The first bridge introduces the difference between speed and lifting force before a heavy load can stall the player. A held pair takes one input tooth of shaft travel to engage. The 16-to-24 pair gives two thirds of the input speed and 1.5 times the available torque. The 24-to-16 pair reverses that trade. The drum remains open, so this ideal unloaded test adds no motor load or earnings. The main drive keeps producing brass as usual.

The player can withdraw, release to plan while saving, or release to start a funded lift. Only the wheel angles persist across saves. The rendered choices test follows both wheels through two main drive shifts and compares earnings and shaft angles to an untouched motor. It also checks that a funded drop preserves gear phase.

## Workshop returns

At Gearmill level two, the sockets show the price and main benefit of each upgrade. Both can be planned before payment. Hovering over the center gear shows the full timing comparison. Picking it up keeps the workshop labels visible and clears the comparison so the player can see both fittings. The labels fade when the view lines up with both shafts. They clear as the follower unfolds or the dragged gear reaches a socket. The footer and socket rings still guide placement.

At Gearmill level two in Torque, the next mill costs 27 and recovers its price in 27.3 seconds of steady production. The first Brassworks costs 38 and pays back in 8.7 seconds. A shorter payback can still mean reaching Sunwheel later. In Speed, buying the cheaper mill first opens the bridge in 25.40 seconds versus 26.95 seconds for Brassworks first in the scripted opening. Those two timings use Gearmill 3 and Brassworks 1. The hover estimate divides the price by the added brass per second with the spring empty and the current ratio held. The placement test measures the extra production over that interval on two independent drives after they settle.

The second route uses Gearmill 2 and Brassworks 2. With Torque selected and no spring boost, going from 2/1 to 2/2 adds 3.75 brass per second for 104 brass. Going to 3/1 instead adds 1.02 brass per second and 2 N·m for 27 brass. Each route opens Sunwheel. The second press also satisfies Skyport’s workshop requirement. Running lighter on torque makes heavy lifts take longer. The optional third mill can be fitted later.

At Gearmill 3 with one press, players can lend the press rollers to Sunwheel through the current lift. Doing so feeds three-quarter blanks through the press, adds 0.35 to the press bearing load coefficient and halves viscous resistance at the drum. The resistance reaches the main shaft through the square of the selected ratio. This leaves static torque unchanged, so rollers alone cannot restart an overloaded drum. A paid lift can finish sooner but leave the player waiting longer for the next one. The comparison carries the simulation through the return of the rollers before timing the next payment.

The other end of Overdrive takes a four-blank punch during Terraces and Roof spires. The 24-tooth wheel drives a 16-tooth pinion. Each pinion turn stamps four times two thirds of a batch, adding four batches per powered shaft turn. The die adds 3.0 to drum damping before reflection to the main shaft. Shifting to Reduction leaves the punch mounted but stationary. Opening the clutch lets the player drive the punch by hand for the remaining grip travel. A paid lift, a fitted die and actual travel on the return gear are all required for a payout.

The dock replay starts each route from the same Terraces order with Gearmill 3 and Brassworks 1. It advances in 50 ms steps without winding or hand strokes. All routes borrow the rollers for Windmill on Reduction once paid. In Torque with a single die, fitting Lift on the first two payments finishes Terraces at 27.1 s and Windmill at 147.7 s. Stamping finishes Terraces at 34.8 s and Windmill at 126.7 s. With Speed held throughout, Lift beats Stamp to Windmill by 12.3 s. Arming Speed until payment and stamping in Torque finishes Windmill at 100.5 s with Single or 78.2 s with Twin. These are Sunwheel segment times, excluding camera travel and player decisions.

The center gear also forecasts the Windmill lift and time to open Skyport. The lift isolates the value of torque. The Skyport clock counts saving and building from the current moment, including a second press after the Windmill if needed. It keeps the selected drive and uses Reduction throughout Sunwheel. With 3.5 brass at Gearmill 2, no press and an empty spring in Torque, building two presses takes about 32 seconds to lift the Windmill and 199 seconds overall. Building the press then the mill cuts that lift to 27 seconds but takes 222 seconds to open Skyport. The placement test checks ten forecasts against live simulation in 50 ms steps.

The first Brassworks roof pair establishes two parallel shafts. Levels three through five reuse those bearings. Each adds 0.16 to the load coefficient before division by the free speed. At the old value of 0.85, the added drag outweighed the extra production in 93 of 590 steady-rate purchase checks. The campaign test now covers 886 quotes across both main ratios, all legal workshop levels and a fixed district configuration for each combination. It checks the gain after construction with no spring or active lift. A purchase can still take time to pay for itself.

Each mill upgrade adds 2 N·m of stall torque. The preview shows the extra capacity beside the estimated change in steady brass production. Actual operating torque depends on speed and load.

## Pacing evidence

One cancellable plan buys a workshop, upgrade or district lift when the full price is available. All Gearmill upgrades, every Brassworks level, every Skyport level and the Great Bell allow hand fitting up to 16% of construction travel. While saving, the player can turn the local drum up to a quarter of its travel. The ratchet holds that progress if the player redirects funding. The Observatory dome, Tidal wheel and Sun core accept a second hand turn between 50% and 75%. Grabbing the powered rim temporarily opens its clutch. The stage comparison below uses this stroke only on the Sun and budgets five seconds for it. Only powered lifts load the main shaft. Plans and hand progress persist through saves. Offline simulation is capped at eight hours.

| Scripted fresh run | Duration |
| --- | --- |
| Direct | 16:11 |
| Extra workshop investment, Cloudspire first | 15:21 |
| No assistance after starting | 16:43 |
| Regular spring assistance | 14:46 |
| Continuous winding at 5 Hz / 60 Hz | 14:28 / 14:26 |
| Pointer route with disconnections | 16:25 |
| Pointer route with disconnections and no third mill (`--second-press`) | 17:37 |
| Pointer route with a two-second Bell fitting | 16:20 |

The Great Bell costs 3,450 brass. The pointer route with `--fit-bell` allows three seconds to return from Starwatch, then places the drive gear with 2,849 brass and turns the crown through its stop before automatic funding. Players who save longer can still pay immediately.

At 2,760 brass the blue handle can raise the belfry from 40% to 50%. Full funding engages the shaft and releases the handle up to 58%. The hand sets a minimum height, so a stationary pointer earns nothing and retracing a stroke cannot double the travel. From 58% to 76%, the outer ring engages again to raise the roof. The motor finishes the finial. This gesture spends no brass and adds no power to other shafts.

Reproduce with `tests/campaign.gd` and `tests/route.gd`. The scripts skip human reading time and camera travel. They measure selected strategies, not an optimal solution or a promised human completion time. The next useful human observations are whether the player can predict the effect of reconnecting a heavy load and whether a planned purchase feels safe to leave unattended.

## Lowering the first workshop bearings

The first Brassworks and Skyport shafts reach the socket at 16%. At half price a second grip opens on the outer ring. Each radian of ring travel contributes one radian of spindle travel up to 22%. No brass changes hands until the whole purchase is funded. The same motion introduces the Bell ring.

Across 27 hand-only simulations, the average longest pause on Brassworks fell from 19.08 to 14.83 seconds. The player reached the ring in all 27 runs. On Skyport the player reached it before payment in 13 runs and the average longest pause fell from 14.18 to 13.07 seconds across all 27. Mean time to the Eternal Sun changed from 803.56 to 802.78 seconds. These timings include a one-second response delay.

## Reading the first lift

The Gearmill shaft panel compares finishing as is, adding one spring click and shifting the main gear. Each trial starts at the same angle with the current motor speed, spring reserve and queued handle movement. A full queue shows “At limit”. The compact layout keeps the torque gauge when the camera leaves too little room for the comparison. Run `godot --script tests/first_minute.gd -- --edge --lift-actions` to check the Space and X inputs against the forecast. The test also compares both gears and partial and full queues with a 240 Hz replay.

## Driving the first lifting rings

At 25% the shutter covers the bearing. A one-way clutch lets the outer ring run ahead of the motor until 50%. Only the excess angle advances the walls. The feed shaft, income and other buildings continue at motor speed. Each ring keeps its angular lead on release and reload.

The pacing replay allows one second to react, then sweeps the rim at 4.5 radians per second. Across 27 hand-only routes the mean longest pause fell from 14.83 to 8.83 seconds for Brassworks and from 13.07 to 6.56 seconds for Skyport. The maximum pauses were 9.5 and 9.25 seconds respectively. Mean time to the Eternal Sun changed from 797.88 to 796.06 seconds.

## Back-driving the Brassworks

Level two introduces the gold wheel as a follower. For levels three through five, half funding and a seated input unlock the gold wheel as a second grip. One counterclockwise radian on its 20 teeth drives 1.25 clockwise radians on the 16-tooth input. The new pair stops at 32%. The old pairs stay on the motor. When payment engages the new pair, its angular offset and the start of wall travel both reflect the work already done.

Across the nine hand-only Trade simulations, mean longest pauses dropped from 7 to 5.5 seconds at level three, from 10 to 7.58 at level four and from 23.25 to 14.25 at level five. The simulated player waits one second to react and turns the gold wheel at two radians per second. The other two routes skip those upgrades.

## Lifting the Skyport by hand

For Skyport levels two through five, half funding (44% on level five) opens the 24-tooth lifting nut. The copper handwheel turns 1½ radians clockwise for each counterclockwise radian on gold. A full second stroke extends the screw by 0.064 world units, taking the upgrade from 16% to 32%. Payment starts the wall lift from the current height. It also hands control back to copper.

At 50% the copper grip releases. A new counterclockwise stroke on the gold nut can carry the jack to 75%. The hand speed limit applies at the copper input, so each radian of gold travel uses 1½ radians of the same allowance. Only movement ahead of the motor helps.

In 0.13.249 the longest pause on Skyport level two fell from 8.25 to 5.75 seconds on the direct route with a two-second placement delay and shifts during lifts. Faster arrival left less time to save for Lantern Row. Bringing the center grip forward to 1,250 brass and the full lift to 2,000 kept the longest Lantern Row pause at or below 9.5 seconds in all 54 hand-assisted routes.

With a one-second response delay and a two-radian-per-second turn, the average longest pause fell from 8.28 to 7.58 seconds at level three (27 hand-only runs), 11.39 to 8.94 at level four (18 runs) and 20.44 to 13.78 at level five (9 runs). The mean time to the Eternal Sun across the 27 runs changed from 802.47 to 801.97 seconds.

## Tideforge’s wheel and power coupling

The Tidal wheel axle opens at 5,500 brass. The player can turn the rim from 50% to 75%, then pull the spreading blades from 80% to 92%. The motor finishes the rim. The next project opens its journal grip at 5,500 brass and the carrier stroke at 8,700. The pinions start sliding at 70% of the lift and mesh at 85%. Both projects still cost 8,850 and 11,950 brass respectively.

Across 36 hand-only routes the wheel’s longest pause fell from 15 to 9 seconds. The earlier finish leaves less time to save for the coupling. Its longest pause rose from 14 to 14.25 seconds. The direct route with two seconds for placement and the next purchase protected finished the wheel 5.5 seconds sooner and the coupling four seconds sooner. These timings assume a one-second response delay before pulling the new blades.

## When to offer the Zodiac dial

The 12-tooth copper gear can help with the Zodiac inlay between 63% and 81% of the lift. Across 36 simulated hand-only routes, this reduced the longest gap on the dial from 14.75 to 10.25 seconds. At two radians per second the extra stroke saved two seconds with Reduction held. Routes that shifted into Overdrive saved at most a quarter second. The motor can finish the entire inlay unattended.

The installed dial gives players a second stroke while saving for the Celestial rings and Eternal Sun. The rim ends at 25%. At 36,500 brass for rings or 50,000 for the Sun, the dial becomes usable up to 35%. Payment extends the same grip to 50% for rings or 45% for spires. Holding the dial during payment keeps the motor disconnected until release.

On the Celestial rings, the 12-tooth copper gear used for the inlay unlocks again at 49,000 brass. It drives the 60-tooth dial through another 0.76 radians, raising the cradle from 35% to 45%. Payment at 61,100 transfers the load to the motor. A held copper grip releases because continuing on the dial requires a clockwise turn.

Across 54 hand-only runs, the longest gap on this project fell from 11.75 to 9.25 seconds. On the direct route with workshop advice, local lift shifts and two-second placement delays, the longest gap between productive inputs fell from 11 to 7.75 seconds. The Sun lit a quarter second earlier. Players who leave everything to the motor still finish in the same time.

The outer ring now offers a third stroke between 65% and 80%. Twelve of its 36 markings pass the bearing per drum revolution. The same 27 simulations reduced the mean longest pause on this lift from 20 to 10.5 seconds and the worst from 20.5 to 14 seconds. The mean time to the Eternal Sun fell by 1.4 seconds to 13 minutes 21 seconds. The simulation assumes the player notices the new grip and follows it at one radian per second.

Median time through Meridian changed from 798.25 to 797.5 seconds with hand assists. Automatic runs kept their original timings. These scripted routes assume immediate recognition of each available tool after a one-second reaction delay.

## What does a timely shift earn?

These isolated lifts start from rest with the spring empty. For each row, `tests/campaign.gd` runs both fixed ratios and a third run that switches to the faster pair at the load change. All three use identical workshop levels and advance at 60 Hz. A player can earn a few seconds by attending to the machine while an unattended lift still finishes.

| Project | Best fixed pair (seconds) | Shift at load change (seconds) |
| --- | ---: | ---: |
| Windmill | 29.10 | 25.45 |
| Observatory | 34.90 | 31.58 |
| Tidal wheel | 43.38 | 37.85 |
| Trade fleet | 49.57 | 39.77 |
| Zodiac dial | 46.82 | 40.47 |
| Eternal Sun | 61.62 | 53.92 |

## Time versus production

The main shaft earns brass per revolution. During the lighter second stages of the Windmill, Trade fleet and Zodiac dial, the Overdrive output stamps two thirds of a main shaft batch per roller revolution. Its 24-to-16 ratio adds one batch per main shaft revolution. If the player takes over, the motor continues earning at the regular rate. Only actual forward travel on the isolated output earns the extra brass. The badges show the time and mean brass rate until the next load change or completion. The drag preview compares both gear pairs over the shorter of those times. It includes brass spent by automatic orders and assumes no further input.

The footer calls out a quicker local ratio when it saves at least two seconds and 10% of the current stage time. A pair that will stall at the next load change gets a warning instead. These thresholds affect hints only. Both pairs stay available. Run `godot --headless -s tests/choices.gd` to check both main ratios and both local pairs on every district project against 60 Hz simulation.

The four `stage_route` checks in `tests/campaign.gd` use the direct route, one initial turn over six seconds, assistance every five seconds and one-second steps. All buy the next project immediately when funded. The quick route compares completion times on first fitting and at each load change.

| Strategy | Initial winding | Saving | Construction | Total |
| --- | ---: | ---: | ---: | ---: |
| Keep reduction | 0:06 | 4:43 | 10:14 | 15:03 |
| Pick the shortest stage | 0:06 | 6:43 | 8:20 | 15:09 |
| Timed shifts | 0:06 | 6:44 | 8:18 | 15:08 |
| Reduction with hand work while saving and at the Sun core | 0:06 | 6:01 | 7:42 | 13:49 |

The faster ratios save 114 seconds of construction. Funding takes 120 seconds longer because the motor turns fewer times during each build. The hand route assumes immediate turning to the stop on every unfunded plan.

## Suspended loads

The heavy cams take 19% of the nominal resistance as a constant holding torque in N·m and 66% as a viscous coefficient in N·m·s/rad. These are game balance parameters. A 22-unit Windmill lift needs 4.18 N·m at its drum before it will move. A level-three Gearmill can deliver 12 N·m at rest. Combining Speed and Overdrive multiplies speed by three and leaves only 4 N·m. Engaging Reduction or switching the main drive to Torque gets the machine moving again. The pawl prevents backsliding. An open clutch isolates that branch and removes its reflected load.

## Combined assists

Run `CAPTURE_DIR=/tmp/clockhaven-inspection godot --headless --script tests/strategies.gd` to reproduce the 48 rows in the `inspection-progression` artifact's `strategies.csv`. The script runs each route with instant decisions and with a two-second delay between purchases, doubled when changing sites. Those delays and the first six seconds of winding are included in the total separately from saving and construction.

Three routes take the first available Sunwheel bridge. Press twice upgrades Brassworks before leaving. Press then mill and Mill then press both defer Brassworks 2 until the Windmill is complete. With hand fitting, spring assistance and two-second pauses, they took 898, 878 and 880 seconds respectively. These are simulated runs. The original three routes continue through Northreach for the counterweight comparison.

The accompanying `stages.csv` records each purchase separately with decision, saving and construction times. Saving and construction can include hand work. Use these columns to locate long stretches to play through. They do not measure player inactivity. The assistance column uses 0 through 3 in the order below.

The first strategy gives no help after startup. Each subsequent strategy adds to the previous one. First, plan unfunded purchases, turn each available hand fitting to its stop immediately and wind every three seconds during saving and construction. Next, select the main ratio with the higher steady brass rate. Finally, also select the faster local hoist each second. Shifts and hand strokes take no time in this model. The most aggressive trade run completes in 11:53 with 50 shifts and 29 hand fittings, compared with 15:48 unassisted. These timings give a way to check how much the mechanics reward active play. A human run includes time for aiming, dragging and reading the machinery.


The third route builds the Brassworks and upgrades it once early, takes the Gearmill to level five and stops at Skyport level four before Starwatch. It restores Tideforge first. See the latest strategy trace for timings under the current load model.

## Windmill timing in 0.13.159

After the outer rim seats, the three hand tools unlock at 210, 320 and 430 brass. This puts 110 brass between each tool and between the shaft and the 540 brass purchase. The first grip moved 35 brass later. The collar moved 20 brass earlier and the shaft moved 10 brass earlier. If the player is already able to turn the collar they can skip the first copper stroke.

Across 54 hand-assisted routes, the median longest stretch without Windmill input fell from 10.375 to 7 seconds and the worst fell from 11.75 to 9.75 seconds. Median completion stayed at 176 seconds from the start of the run. Across all 378 routes the time to the Eternal Sun moved by at most half a second. All 54 motor-only traces were unchanged.

The pacing report records when each Sunwheel tool first moves, including the powered crown and sail tip. A run that starts the tower with the collar gets a collar marker instead of a copper gear marker. Run `WINDLASS_FILM=/tmp/shaft godot --audio-driver Dummy -s tests/sail_shaft.gd` to capture the pointer moving from copper to collar and back, followed by the sail pickup and powered finish. The recording skips the saving intervals.

## Sunwheel crown in 0.13.158

The 340 brass price and lift load stay fixed. At 220 brass the blue crown can lift the pier from 25% to 52%. Once funded, the motor finishes automatically. The player can catch the moving crown and pull to 72%. A stroke already underway can cross the payment threshold without changing its on-screen scale.

Across 54 matched hand-assisted routes the median longest interval without input during Roof spires fell from 12.125 to 7.75 seconds. The worst gap fell from 13.25 to 9.5 seconds. Moving just the threshold to 220 made the wait after the pull longer. The second stroke splits that wait. The following Windmill had a slightly longer median pause (9.875 to 10.375 seconds) and a shorter worst pause (12.5 to 11.75 seconds).

Median time to the Eternal Sun changed from 799.5 to 798.75 seconds on those routes. All 54 motor-only traces were unchanged. These simulations assume a one-second reaction to an available tool. Use `tests/terraces.gd` for pointer coverage and append `-- --regrip` when recording with `TERRACE_FILM` to show the second pickup. The film skips the funding waits.

## Great Bell timing in 0.13.152

Across 54 matched hand-assisted runs, the longest pause during the Bell fell from 14.75 to 8.25 seconds. The median longest pause fell from 13.125 to 7.25 seconds. Earlier completion increased the worst Tidal wheel pause to 10.25 seconds. Opening its axle at 5,850 brass restored the ten-second limit. Median time to the Eternal Sun was 13:19.5 with hand assistance and 16:39.75 on motor power alone.

## Tideforge tower lift in 0.13.219

The Floodgates shuttle travels one grate width per 13% of the shaft stroke. At 2,500 and 3,700 brass the handle can close the first and second grates. If both are affordable, one pull covers both. At 4,900 brass the motor starts and the handle can close all four grates. The last 23% closes the end panel and parks the shuttle. In 0.13.224 the longest pause on the direct hand-assisted route fell from ten seconds to six. Across 72 paired routes, the Eternal Sun lit 1–4.5 seconds earlier when finishing each lift before leaving and 0.5–1 second earlier when switching districts after funding, compared with 0.13.223.

At 4,050 brass, the crank raises the first tower halfway. At 5,760 brass, pulling its finial completes the first tower and raises the second halfway. On the direct hand-assisted route the wait after the crank is 5.75 seconds before the pull and another 5.75 seconds before the powered crank.

Earlier tower completion left less brass for the Tidal wheel. The longest gap on that project rose to 11.25 seconds in the Second press run. Moving 350 brass of its cost to the towers and opening the axle at 5,500 brought the longest gap back to 10 seconds. The two projects together still cost 15,700 brass.

## Tideforge handoff in 0.13.202

Both cranks share a four-radian-per-second shaft limit. Each handle travels half as fast. Once funded, the crank can raise the second tower to its full height at 70%. The last tower starts at that same instant.

Extending the stroke alone brought some players to the Tidal wheel too early, leaving up to 10.75 seconds without input. Increasing the Lift travel from 23 to 25 shaft radians brought the worst Tidal wheel gap back to 9.75 seconds. Across 54 hand-assisted runs the longest Lift gap fell from 12.5 to 11.5 seconds. On the direct motor-only route the Lift takes 2.5 seconds longer, and the whole run takes one second longer.

## Time to the next tool in 0.13.151

In 0.13.151 the district footer forecasts the next hand stroke alongside the time to motor power. Both use the current gearing, load, spring and pending winds. Saving enough for the next grip leaves all brass available for the full purchase.

The table compares the longest time without input across 54 matched hand-assisted runs per project. Each set covers six routes, three placement delays and three gear strategies. Times are simulated seconds.

| Project | Previous maximum | Current maximum | Change |
| --- | ---: | ---: | --- |
| Lantern row | 14.50 | 11.00 | Center gear unlocks at 1,350 of 2,160 brass |
| Lift towers | 14.25 | 12.50 | Either crank can carry the paid lift to 60% |
| Tidal wheel | 9.50 | 10.00 | Earlier tower completion leaves less time to save for the axle |

The 70% crank stop left an eleven-second gap on the following wheel. Moving the Roof spires grip to 210 brass increased its maximum pause from 13.25 to 17.25 seconds after the grip. That version kept the 255 brass threshold.

Across the full 378 matched simulations the median change in time to the Eternal Sun was half a second faster. With hand assistance and no additional winding the median was 13 minutes 21.5 seconds. Motor-only runs had a median of 16 minutes 39.75 seconds. These timings exclude time spent learning the controls and exploring the city.

## Timed placement and hand travel

Open `pacing.html` in the `inspection-progression` artifact to compare 432 runs by route, placement delay, assistance and gearing. Sort by longest pause to find stretches without productive hand motion, winding or gear changes. The two timelines show which strokes overlap funding and which help with the lift. A pause can include watching the mechanism or planning the next placement. To regenerate the report locally, run these commands from the project root.

```sh
export CAPTURE_DIR=/tmp/clockhaven-pacing
godot --headless --script tests/pacing.gd
python3 tools/pacing.py
```

The simulation advances in quarter seconds, places one project at a time and starts each project in Reduction. A two-second placement delay doubles on site changes. The player starts helping after a one-second reaction time, turns the rim or Lantern Row’s direct-drive socket at two radians per second and turns the Observatory key, roof or dial at one radian per second. The powered roof variant returns one second after the motor engages on a Gearmill, Brassworks or Skyport upgrade. It samples the grip at 60 Hz and applies only the extra travel above the shaft speed, stopping at 50%. At 4.5 radians per second the first five purchases finish at 87.50 seconds. A separate pointer replay made the same purchases at 87.22 seconds. The comparison without roof assists takes 89.25 seconds through the same five purchases and 13:37.25 through the Eternal Sun on the direct route with Reduction held.

The **Second press** and **Mill before Windmill** routes match through Roof spires. The former keeps Gearmill 2. The latter returns to the bench for Gearmill 3, then starts the Windmill. Across 72 matched pairs the upgrade can move the Windmill from 3.75 seconds earlier to 3.75 seconds later and the first Skyport from 6.5 seconds earlier to 1.5 seconds later. The Eternal Sun lights 31.25–66.5 seconds earlier. These simulations include the placement delay for changing sites. They omit camera flights and time spent reading the interface.

After adding the Observatory footing stroke, 51 of 54 hand-assisted runs had a shorter maximum pause on that lift. The other three runs were unchanged. The median longest pause fell from 13.75 to 7.25 seconds and the worst from 15 to 8.75. The next lift starts with less brass. Adjusting the Orrery grips kept its longest pause within one second of the previous results on every route. On the direct route the gap increased from 10.25 to 11 seconds.

The Tideforge model allows half a second to regrip the paddle after each one-second stroke.

**Workshop advice** and **Small gains** both prioritize hand fitting and powered assists. When free, they queue up to six clicks or shift the main gear if the forecast saves at least one second or 0.15 seconds respectively. Both recover from a predicted stall whenever possible. They keep the main gear between workshops and return to Torque when entering a district. Counts exclude the six startup clicks. Across 54 matched pairs, raising the cutoff reduced median winding sessions from 18.5 to 8.5, clicks from 47 to 29.5 and main shifts from six to two. The Eternal Sun lit between 0.5 seconds earlier and 7.25 seconds later, with a median paired delay of 3.75 seconds.

**Payment clutch** compares the same route, hand assists, local shifts and placement delay. The player takes one second to react to a district order, then uses one tick to set the main clutch if the torque panel offers it. The main gear shifts twice per activation. Across 54 comparisons with hand assists alone, the Sun lit 0–28 seconds earlier, with a median saving of 20.75 seconds. The clutch engaged in 48 runs. A shorter funding window can cut a hand stroke short, so the offer requires five seconds left at Speed and a predicted saving of at least one second. The forecast assumes no further hand work.

**Combined** follows workshop advice and arms the payment clutch when offered. Across 54 matched runs, adding the clutch to workshop advice saved 0–27.75 seconds, with a median saving of 20.25 seconds. The median saving on Trade was zero. The quickest Combined run took 10 minutes 41.75 seconds and the slowest took 13 minutes 12.75 seconds. These timings model practiced input. They exclude learning and camera exploration.

Each of the 144 scenarios runs three times. **Hold Reduction** never shifts the local gear. **Shorten the lift** switches to Overdrive when it saves at least two seconds after a load change. **Protect next purchase** also checks that the shift would not delay the named follow-up. Both shift strategies wait one second, finish any hand stroke and spend one tick shifting. They do not optimize future purchases.

Compared with holding Reduction, shifting after the cam lightens brings the Eternal Sun forward by 10.25–20 seconds across all 144 matched runs, with a median gain of 12 seconds. With two-second placement delays and no further assistance after startup, the direct route saves 17.5 seconds on construction and spends 3.5 more seconds saving. The trade route saves 20.5 seconds on construction and spends half a second more saving.

Open `opening.md` in the same artifact for the latest direct-route times and the longest gap on each lift. The table also appears in the CI summary. It uses two seconds for placement and four when switching sites. It measures each gap from the end of an effective stroke to the next action or completion.

In 0.13.219 the direct route with Reduction held took 16:48.25 on motor power, 13:23.5 with hand fitting and roof assists and 12:36 with additional winding every six seconds. With hand fitting, the longest gap was 10 seconds at Lantern row, the Orrery and Floodgates. The early ring lift split the previous 10.75-second pause after turning the Orrery copper gear into waits of 4.5 and 5.5 seconds. There is still a 10-second wait between finishing the roof and lifting the globe. These simulated timings exclude time spent learning controls or adjusting the camera.

On this route the player can afford the first three Cloudspire projects as soon as they arrive or shortly afterward. The powered winch lets them help through the first quarter even when there was no chance to turn the drum while saving. In 0.13.221 the teal rail stays available after payment from 25% to 40% on the first three projects and to 35% on the fleet. A held grip keeps its target through payment. At 35% the fleet changes load and the player picks up the mast. The simulation allows one second to change grips. On the direct hand-assisted route the longest gaps on Sky docks and Mooring masts fell from 6 and 6.25 seconds to 5 and 5.25 seconds. The Eternal Sun lit at 13:22.75. Motor-only time stayed at 16:48.25.

From 50% to 75% on these three lifts, turning the inlaid rail back-drives the local drum. The replay turns the rail at 0.5 radians per second, driving the drum at 3 radians per second. On the trade fleet, the player can also tow the mast from 35% to 60%. Its 72-tooth rail drives a 12-tooth input six times as far in the opposite direction.

At 25% the Viaduct winch seats on the exposed socket. Its 32-tooth wheel drives a 12-tooth shaft and a 64-tooth winch. Turning the handle back-drives two drum radians per radian. The first arc ends at 40%. After payment, the player can keep turning until the last pier seats at 76%. On the direct route with workshop advice, two-second placement delays and local lift shifts, the longest pause between productive inputs fell from 11.75 to 7 seconds. The table above counts attempted inputs at the start of each quarter-second tick.

Players now reach the dial with less brass. In 54 hand-only runs, moving the first grip from 28,980 to 28,000 alone left a median gap of 10.5 seconds. Pricing the dial at 40,000 reduced that to 9.5 seconds.

The blue spoke lets players back-drive the seated cage from 75% to 90%. At one radian per second, that stroke saves about ten seconds on the direct route. The last 10% needs motor torque. An overloaded drive leaves the core partially lit until shaft travel resumes.

Once funded, the Eternal Sun accepts a Zodiac stroke from 25% to 45%. Each radian back-drives the drum five radians. The motor carries the last 5% of the spires to the load change. On the direct route this reduced the longest gap during this project from 30 to 21.25 seconds and saved 4.75 seconds overall.
In the earlier single-pull design, at 31% on Roof spires, the tower crown clears the footing. The player can lift it to 52% by hand. The simulation allows a one-second reaction and a pull at 17.5 percentage points per second. This cuts the longest gap from 26 to 15.5 seconds. The Windmill starts sooner, leaving less brass on hand.

Once the Windmill reaches 25% and the balance reaches 320 brass, the collar can seat the tower at 40%. A seated tower needs only the lighter sail load at payment. If the load changes before funding, the simulated player waits until one second after payment to consider switching pairs. The sail tip can turn the drum from 71.5% to 89% at two radians per second. On the direct hand-assisted route with a two-second placement delay, switching to Overdrive completes the Windmill 1.75 seconds sooner and Skyport 1 finishes 1.5 seconds earlier.

The first roof on both the Terraces and Lantern Row can stamp brass before the lift is paid for. Between 25% and 34%, turning a 12-tooth copper pinion drives the 32-tooth socket and earns up to one fifth of the project price. The center gear trades that payout for 8/3 times as much drum travel at the same hand speed. Swapping pinions, canceling the plan and restoring a save preserve the remaining stroke. The headless Terraces test checks the full 35 and 400 brass payouts, partial strokes, reloading and the motor taking over. To inspect selected frames, run `TERRACE_FILM=/tmp/roof godot --audio-driver Dummy --script tests/terraces.gd -- --first-roof --stills`.

On Lantern Row the 32-tooth socket drives the drum at 1:1. The center gear stops at 40% while saving and at 50% after funding. It engages again at 66% as the fifteenth house starts rising. The player can raise that house halfway before the motor takes over at 83%. In 0.13.222 this splits the ten-second pause after the 50% stop into waits of four seconds and 3.25 seconds on the direct hand-assisted route. The longest wait on the row is now 7.5 seconds before payment. The earlier arrival at the Observatory leaves less brass saved, so both Observatory grips now open earlier. The two projects each have a longest wait of 7.5 seconds on this route.

After seating the Observatory rim at 25%, turn the center key at 1,700 brass to raise the lantern tops to 36%. At 2,600 brass the outer rim can lower the key and raise the footing to 50%. On the first run this takes 3.08 radians of shaft travel. The gold ring stays fixed as the guide shortens. The load display switches to the dome as soon as the footing seats. Payment during a pull releases the rim and starts the motor. The powered stroke to 75% needs a fresh grip.

At the Orrery, turn the copper gear at 1,650 brass to reach 36%. At 2,300 brass the seated gear lets you turn the roof to 43%. At 2,900 brass the roof can reach 50% even if you skipped copper. The shaft turns three times per roof revolution. Both grips share a 4.2 rad/s shaft limit and a 0.14 radian frame limit. At 3,500 brass the globe can rise to 60%. After payment it can rise to 75%. The simulation raises it at 17.5 percentage points per second.

In 0.13.223 the direct hand-assisted route waits 5.5 seconds after the last roof turn and 4.75 seconds after the first globe pull. The longest pause on the Orrery is now 8.25 seconds while the motor finishes the rings. The full route takes 13:21.75 with hand assistance and 16:48.25 on motor power alone.

Once the crown is seated at 16% and the player has saved half the Bell price, the outside ring can raise the base to 40%. This costs no extra brass. Each radian of ring travel drives the spindle one radian. After funding only the lead over motor travel counts. At two radians per second, the direct route starts this stroke 5.25 seconds after planning, reducing the Bell gap to 13.5 seconds. Floodgates now has a 17-second gap. The longest remaining gap is 21.25 seconds at the Eternal Sun.

The Skyport handwheel can now help past funding on each of the four upgrades. The player can reach 50% before the automatic lift takes over. On this route that cuts the longest gaps on levels two and three from 19.75 and 21.5 seconds to 8 and 9.75 seconds. Reaching Lantern Row sooner increases its wait by 1.5 seconds. Across all five assisted upgrades the player saves nine seconds of lift time and spends another 3.5 seconds saving brass. The run finishes 5.25 seconds earlier than the same route without powered roof assists.

On Tidal wheel, sliding either spindle at 17.5 percentage points per second seats both halves and changes the load at 50%. The first slide starts 13.5 seconds into saving and shortens the longest gap from 23.75 to 15 seconds. In isolation that moved a 26.75-second wait to Power coupling. The wheel now lets players seat the journals at 35%, raise the carriers to 45% and start casting gears to 55% while saving. After payment the paddles drive the coupling to 60%. The motor finishes the cast at 70% before the player can slide the gears into mesh. First contact stays at 85%.

The longest direct hand-assisted pause on Power coupling fell from 9.75 to 7 seconds. A player with the full price on arrival can catch the powered rim immediately. The Trade route with a four-second travel delay now has a longest pause of 4.5 seconds here.

## When should the second district start?

Watch the two district tabs after the Bell opens. You can travel to a second district while the first lift runs. Fit its gears to share power immediately or plan a lift while saving brass. Both loads slow the common shaft. Disengage a gear to pause that lift and free up power for the other one.

Open `branches.html` in the `inspection-progression` artifact to compare 70 ways of ordering four Tideforge and four Cloudspire lifts. Each row pairs a serial run with one that can switch districts after funding. Placement takes two seconds at the same site and four on a switch, including travel. Only the two districts use the selected pair. Both must finish before Meridian. The simulation includes six starting winds and no later help. It samples decisions and overlap every quarter second.

On the kingdom map, compare the next lift in each district before fitting a pair. Each percentage measures the increase over current brass per turn. Base shaft maximum is unboosted starting torque at the main shaft in the selected ratio. A Tideforge lift adds 3 N·m at the motor, giving 3 N·m more at the shaft in Torque and 1.5 N·m more in Speed. Cloudspire leaves that maximum unchanged. Hovering over either district shows its next fitting action.

Across all three workshop routes, both fixed ratios and both scheduling policies, the best Cloudspire-first order finished 0.25 to 1.5 seconds ahead of the best Tideforge-first order for the same settings. The smallest difference is just one sampling interval. Mixing the two districts mattered more than the initial choice. On the trade route with reduction, alternating from Cloudspire took 899.25 seconds for the era. Completing all four Cloudspire projects first took 937 seconds with overlap allowed.

With the trade route and reduction, alternating from Cloudspire saved 59 seconds over the same serial order. It beat the fastest serial order for those settings by 41.5 seconds. In overdrive, the fastest trade order saved no time through overlap. Brass availability and reflected drag both matter. This sweep holds each drive ratio fixed and excludes other strategies such as shifting at a load change.

```sh
export CAPTURE_DIR="$(mktemp -d)"
godot --headless --script tests/branches.gd
python3 tools/branches.py
```

## Northreach

The Goals screen follows the current stroke. Enter frames a single machine during construction or workshop preparation and opens the wide map when a drag needs two endpoints. The Northreach card always opens the wide map. Once all ten beacons shine, a finished pair can cut in either direction. The receiving workshop feeds six leaves into the Crown. While the cut runs or brass accumulates, the game suggests preparing another pair.

The northern gear trains form the upgrade tree. Each western beacon adds 4 N·m. Eastern tables ship blanks once their beacons are lit. For each hub revolution the Mint ships 6 blanks, Exchange 8, Harbor 4 and Vault 7.2 on average. Harbor and Vault use a 32-to-40 reduction. With B blanks per revolution across all lit tables, Reduction multiplies base production by `1.25^(B/6)`. Overdrive scales the additional trade income in proportion to Meridian turns. The reflected load of each installed machine grows with the square of its speed ratio. Foundry and Exchange unlock automatic shifts as the counterweight seats or a lens engages. Restoring the Crown lights the polar sky. Rewind is an optional replay bonus and never a prerequisite.

In `tests/north.gd` a completed Meridian starts from rest with zero brass, workshop levels 3/2/3/1 and two seconds per placement. Base construction costs 1,956,700 brass. Optional counterweights cost 80,000 at Forge and increase by 30,000 per tier to 200,000 at the Crown. Buying all five adds 700,000 brass and saves 37.25 seconds in Reduction. The test samples funding at quarter-second intervals and rounds each wait up.

| Route | Duration | Paid immediately | Funding wait, upper bound | Brass left |
| --- | ---: | ---: | ---: | ---: |
| West first, Reduction | 834.5 s | 21/30 | 80.75 s | 347,601 |
| East first, Reduction | 882 s | 27/30 | 12.5 s | 1,089,710 |
| East first, Reduction with all five counterweights | 844.75 s | 27/30 | 12.5 s | 390,056 |
| Mixed, governor and winding every six seconds | 632.25 s | 26/30 | 13.75 s | 253,819 |

The counterweight comparison runs two copies of the motor simulation until the tower seats. It includes the next tooth engagement, queued winds, spring exhaustion, load changes, governor decisions and any wait for a standard order. The game refreshes the estimate every quarter second and immediately on changes to gearing or affordability. The balance comes directly from the current wallet. The regression test compares these estimates against 24 Hz play across 140 cases, including stalls.

The east route spends less time saving. Lower early torque makes the lifts take longer. These simulations measure the additional chapter only. A player's existing savings, gearing, workshop levels and time spent exploring will change those times.

## Northreach freight and counterweights

Try Foundry before Mint. Send its castings while connecting the Quarry. The delivered weight lets you raise the tower at 5 N·m instead of 20 N·m even before Mint teaches counterweights. Exchange can supply the Harbor lens before Forge. The Kiln supplies the Vault lens and the Vault supplies the Crown tower.

Where both options are available, the lift comparison assumes you fit the weight at the first affordable moment. That can mean buying locally before the cart docks. The countdown above the prices shows how long you need to wait to keep the full surcharge. A delivery never changes an active lift. No freight is required to reach the Crown.

### Northreach bridge loads

The first two 16-tooth wheels run at twice the speed of the 32-tooth drive. Each bearing takes 0.25 N·m, so the pair costs 1 N·m at the drive. After one shaft turn (two at Crown), a second pair and the hub’s 2 N·m seating cam bring the load to 4 N·m. Drag scales with the square of the speed ratio, so the first pair accounts for 8/17 of the full bridge drag. The motor, governor and forecasts use the same pickup angle. Speed stays continuous at contact while acceleration changes.

Across 24 automated campaigns this added 2.5 to 4.75 seconds to Northreach. The opening chapter uses its own machinery and timing.

### Learning the handwheel

Dawn Gate, Forge and Mint start their beacons under 3 N·m. After a quarter of the shaft travel the handwheel seats, the load reaches 6 N·m and the player can help. Dawn Gate teaches a clockwise stroke. Forge and Mint reverse the direction through their incoming gears. The player can let go between strokes without losing the lift.

The seven outer beacons engage at halfway under heavier loads. All ten handwheels use the same 1:1 drive and 6 N·m hand torque limit. The motor integrates through each pickup at its exact shaft angle, including offline progress. The on-screen finish estimate assumes no future hand strokes.

### Burnishing stations

Lighting the Mint opens a short optional task. Follow a moving blank through 0.8 radians of table rotation. A completed station adds a quarter of its own standard earnings to the table until rewind. The bonus applies to future output, including offline production. There is no lump sum for a gesture. A missed blank comes around again.

For example, with only the six-station Mint lit on the trading side, Reduction gives a trade premium of 25% of base output. Finishing three stations raises that premium to 28.125%, and all six raise it to 31.25%. Other tables keep their own bonuses. Teeth, torque, die timing and blanks per turn stay the same. Changing gears changes the time available for each stroke.

### Priming the presses

The Forge has two valves, the Foundry three, the Quarry eight and the Kiln four. Each seated valve adds 0.25 N·m to motor stall torque for the current run. Priming all four presses adds 4.25 N·m. Each press retains the 4 N·m it supplies automatically when its beacon lights.

The crank pin drives a slotted bar. The release window opens when the bar has traveled 78% of the way toward that bank. The opposite bank reaches the same threshold half a revolution later. Dragging requires at least 0.16 radians of actual press rotation. The countdown uses the current shaft speed, and the release check uses the bar position.

With the Forge lit and both valves primed, the standard motor supplies 28.5 N·m. The Torque and Overdrive combination delivers 19 N·m to the Foundry against an 18.95 N·m lens. This narrow margin is enough to keep turning but gives very little speed. The HUD compares the remaining lift under both ratios and recommends Reduction when it saves over two seconds. The test plays the suggested shift through completion.

## Tideforge timing in 0.13.237

The fourth tower rises from 70% to 100%. At 80% its gold tip clears the mechanism. Pulling the tip drives the same shaft as the blue cranks, capped at four radians per second. The grip releases at 96% and the motor seats the roof. A player who releases earlier resumes the selected gearing. An intentionally open clutch stays open.

On the next project, 4,100 brass unlocks axle alignment to 34% and 6,350 unlocks the joint to 50%. A player with both thresholds met can slide straight through. The wheel still costs 8,500 brass.

The figures below average the longest interval without input on each project across 54 hand-assisted routes. The middle trial made the tower faster but left players waiting to afford the axle.

| Project | 0.13.236 | Last tower pull only | Last tower and two axle stages |
| --- | ---: | ---: | ---: |
| Lift towers | 9.54 s | 7.60 s | 7.60 s |
| Tidal wheel | 8.97 s | 9.61 s | 8.00 s |
| Power coupling | 6.64 s | 6.64 s | 6.64 s |

The direct route with a two-second placement delay and Reduction throughout takes 13m 17.25s with hand assists and 16m 48.25s with motor power alone. The simulation assumes quick recognition of new grips. All 54 motor-only traces were unchanged.

## Lantern Freight

After all 33 spans open, the player schedules an eastbound freight run, a westbound mail run and an eastbound express run over each crossing. Cars are spaced a quarter loop apart. Travel uses the installed drum radii, shaft rotation and both wrap arcs. Disconnecting the shaft stops the cars. Each booking costs 200 million brass. One future booking is refundable until the current delivery arrives.

The first service offers a choice between time and torque. Jade earns 45 trade at 3.6 N of cable tension. Iris earns 81 at 5.7 N. Mail adds 45 trade for the requested car. Express adds 24 for the first departure and 32 for a reservation. Stamping a parcel between 35% and 65% of the loaded crossing adds 25 on delivery. A missed stamp never holds up the line.

Delivered freight trade unlocks one stamping cam at each of 250, 1,500, 3,600 and 5,700. A successful hand stamp lets the player assign an available cam to that car until its delivery ends. The assignment lasts for the run. It applies to existing reservations and works offline. Fitted cars seal the parcel when the shaft reaches half the loaded crossing. The reward posts once on arrival. Existing saves retain their trade and start with all earned cams available.

In the chapter model, always taking the earliest pickup took 33m 32s and earned 7,603 trade without stamps. Hand stamping only to fit the four cams yielded 58 additional automatic stamps and 9,153 total trade over the same travel time. A separate route favouring a single equipped car at a time reached 91 automatic stamps but took 51m 56s. The model measures travel without player decision delays.

Express service divides the last 33 crossings into eleven relays of three. Three different cars earn a pattern card and 90 extra trade when the third delivery arrives. The scheduler includes the current car when pricing a reservation. Cancelling leaves the relay unchanged. Existing saves count completed sets toward cards and keep their original trade payments.

With all four cams fitted, the express model earned five cards and 4,576 trade in 11m 20s on the earliest-pickup route. Choosing the first unused car earned eleven cards and 4,876 trade in 12m 48.5s. The pickup forecast uses the unloaded shaft, then the delivery forecast adds the time under load. Reservations measure both from the previous delivery.

Before relay bonuses, the one-second decision route took 33m 30s and earned 9,808 trade. The four-second route weighted toward higher payouts took 37m 14s and earned 10,420. The longest gap between inputs was 26 seconds on either route. These timings use simulated play with installed high-speed drums. The campaign can reach the chapter with different gear choices and belt positions.

## Banner Looms

At about 16h 19m on the active route, the freight streets can weave their own colours. Each of 33 looms uses the two existing output spindles and the final return drum sizes from its bridge. The shuttle follows the common tangent at belt speed. A stopped line holds the shuttle and the visible cloth at the same position. The player can set the next pattern during the current pass.

The first 8 bands teach individual threads. The next 32 couple adjacent threads. The last 92 couple a key with both neighbours. An exact solution takes one to three key presses from the previous target. Any other starting state is solvable. At each new banner the pattern resets to teal.

Eight completed exact bands unlock a comb. It operates two keys together, then three from band 65. It applies the same flips as individual taps, so overlapping changes cancel. Slide above the keys to preview any of the seven positions. Returning to the keys cancels a raised comb. At 16 exact bands a guide marks a one-stroke finish once the moving shuttle passes halfway. The suggestion is also available on an idle loom. Guide preferences persist across saves. The unlocks count existing cloth, including exact bands woven from cards.

After starting band one and before launching band two, the player can assign a pattern card to this loom. It sets the three remaining targets exactly and replaces any draft for band two. It never moves the shuttle or affects another loom. All patterns can be completed without cards.

Each band costs 300 million brass. Tension starts at 3.2 N and increases by 0.44 N per gold thread. A band pays 35 trade, 5 per matching thread and 40 extra for all seven. Four completed bands remain visible on each street crossing.

On the chapter fixture, with no input delays, an all-teal pattern takes 35m 16s and earns 6,860 trade. Matching all patterns takes 38m 05.5s and earns 14,520 trade. Replaying through the controls with exact solutions and one-second decisions takes 40m 16.5s. Four-second decisions take 46m 59s. The longest measured gap between inputs was 20.5s on both routes.

Run `godot --headless --script tests/banner_route.gd -- --comb --guide` to earn cards in Lantern Freight and spend them on the same save. Omit the flags for the manual route or use only `--comb` to work without waiting for hints. The fixture earned three cards. Its guided route used 14 individual key presses, 114 comb pulls and three cards. With 132 shuttle pulls and five navigation gestures that totals 268 inputs, down from 465. The rendered replay includes extra cancellation and guide checks. The 95th percentile input gap measured 19 seconds by hand, 20.5 seconds with immediate comb pulls and 16 seconds when following hints. All three earned 14,520 trade in 40m16.5s of simulated chapter time.

The distant cloth uses one instanced box per finished banner. Each instance carries four seven-bit rows, so the shader can draw the actual weave without separate diamond meshes. The close camera still uses the individual panels and moving thread. In the Linux software renderer at 1280 × 800, the completed banner overview went from 784 draw calls and 793,021 primitives to 511 calls and 767,719 primitives. These counts include the seal markers. The transfer between streets 5 and 6 went from 558 to 452 calls. These measurements describe rendering work. Frame times on Apple hardware need a separate benchmark.

## Songlines

At about 16h 59m on the active route, the 33 completed banners become scores. Each has four pitches and seven columns. The reader follows the fitted drums and stops when its shaft stops. The melody travels out, the answer returns and the chorus plays all three voices together. A player can queue the next voice on the same street.

Each note pays 5 trade plus 6 for matching the thread colour and 4 for each preceding voice on a different pitch in that column. Each change of pitch adds 2 trade and 0.27 N of tension. Base tension rises from 3.1 N to 3.48 N to 3.86 N across the three voices. Each of the three optional bell strikes adds 12 trade once per chorus.

On the chapter fixture, automated input with one-second decisions took 29m 46.5s and four-second decisions took 33m 54s. Both earned 11,963 trade with all bells. The longest gap between inputs was 21.5s on the faster route and 14s on the slower one. The model test also covers all-teal cloth, interrupted drive, queue refunds and a save midway through the first chorus.

One voice on each street may use the bass register. Its heavier hammer adds 5 N, 18 trade and another 6 trade per consecutive repeat. The line torque forecast includes the fitted drum and any automatic gear change. It assumes steady speed. On the chapter fixture a seven-note level melody took 18.1s in treble and 22.3s in bass. The corresponding forecasts were 18.13s and 22.32s. The campaign replay keeps all voices in treble for timing continuity.

## Optional chorus challenges

After the last street, each of the 33 choruses can be replayed independently on its own drive. Each target is computed from that player's cloth, fixed melody and answer, and available bass register. The calculation keeps the highest scoring path ending at each pitch after each column and includes the three manual bell strikes. A replay replaces the stored chorus only on a higher score. It adds the difference to trade, preserving the sum of all recorded scores. These optional challenges add no required time to the campaign.

## Procession

The eight rows unlock together after Songlines, about 17h 29m into the active route. Start at either end, then follow each shared shaft. The installed drum radii set the motion and the saved pitches determine the notes. Up to three rows may draw torque at once. Each can reserve one adjacent crossing. A stopped drive holds all positions and an offline drive can finish its reservations.

Each street costs 500 million brass and pays 65 trade. The final chorus note adds 0 for A, 5 for B, 10 for D or 15 for E. Bass adds 25 trade and 1.3 N to the base 3.25 N of tension. A reservation adds 30 trade on arrival. Engaging the counterweight between 35% and 65% travel reduces that reader's load by 40% until arrival.

On the completed street fixture, without counterweights or input delays, one row at a time took 8m 43s, two took 5m 16.5s and three took 4m 09s. The pointer replay alternated direction by row and used counterweights. One-second decisions took 3m 44s and four-second decisions took 3m 56s. The longest gap between actions was 12.5s in both runs.

In the continuous campaign the same crossings took 3m 44s on the active route and 3m 26s on the exploration route. The line inherits each campaign’s equipment. In the manual Overdrive test, three readers demanded 23.05 N·m against 19.55 N·m of available torque. Parking one left 20.10 N·m of load. Parking a second brought it down to 17.15 N·m and the line restarted. Parked readers stay at their saved rail distances until reconnected.

## Unison

This optional timing challenge opens at the end of Procession. Eleven trios cover the 33 installed belts. Each uses the original row direction, score, drum radii and reflected load. The longest run starts at its shaft. The other two start 20% and 40% along their guides. The shared shaft advances while readers are parked. Each arrival records its exact travel limit, even when an offline update crosses several limits.

Medals measure the difference between the first and last arrivals in turns of the shared shaft. Bronze requires at most 0.50 turns, silver 0.25 and gold 0.10. Each trio retains the smallest gap. There is no trade payout, resource cost or progression gate.

The reference simulation samples the clutches every 150 ms. It completed all eleven gold medals in 4m 04s of simulated play on the completed street fixture. The widest gap was 0.0813 turns. The campaign timeline excludes these optional retries.

The cue replay starts from the Unison chapter, parks the shortest reader after 450 ms and the second shortest after another 450 ms. It samples the visible release condition every 50 ms and waits 200, 300 or 450 ms before engaging the clutch. All three runs earned eleven gold medals. The worst gap was 0.087 turns. Waiting for exact marker overlap before starting a 300 ms response earned eleven silvers in the comparison run. The mint fill marks the start of the release window. These are controlled response delays, and actual playtest timing may differ.

## Canon

After Procession, players can switch freely between Unison and Canon. Canon uses the same drum speeds, loads, starting positions and clutches. The longest run plays beat one. The other two play successively higher bells. The first three trios teach equal intervals of half, three quarters and one turn. Eight more use unequal intervals. The player can change the tempo by shifting the drive. A stalled drive holds the rhythm.

For intervals A and B, compare the first arrival plus A + B, the second plus B and the third as measured. The range of these three shaft positions is the timing error. All three must agree within 0.10 turns for gold, 0.25 for silver or 0.50 for bronze. A recording keeps the smallest error for each trio. The score survives a save after a single strike and an offline finish. Canon is optional and leaves trade and Unison records unchanged.

The cue replay took 4m43s to 4m45s for all eleven trios. At response delays of 200, 300 and 450 ms, all eleven trios earned gold, with worst errors of 0.0735, 0.0547 and 0.0610 turns respectively. These are simulated responses. Canon cues open 0.125 turns ahead of the target and close 0.10 turns after it.

## Firewatch

Procession fixes the direction of all eight avenues. Each of the 33 receiving spindles carries a beacon jack. The player chooses an avenue after each lift, so the order of the eight chains is open. The jack rises 0.40 units per spindle turn for five turns on a direct output and six on a reduction or step-up. Its travel limit uses the Crown Line output ratio and the Rimeworks input ratio. The lamp keeps turning with the loom drum after the lift disengages.

A clear lantern takes 5 N·m at the spindle and earns 80 trade. From 35% travel, jade reduces the load to 3 N·m and earns 110 trade. Amber increases it to 7 N·m for 150 trade. Each completed jade beacon reduces all later jack loads by one percent of their original value. Consecutive opposite colours on the same avenue add 30 trade. A clear lantern breaks that sequence.

On the temporary Unison chapter, alternating lenses earned 5,020 trade in 15m32s with one-second decisions and 17m11s with four-second decisions. Both replays include camera travel and hand fitting on every jack. The longest gap between gestures was under 27 seconds.

## Dawn Carillon

After 25 links, each Firewatch tower can carry a pin wheel. Towers 1–4 have four pins, 5–14 have six, and 15–33 have eight. Each pin adds 20 trade plus 3 per pitch step above note 1. Each correct interval adds 35. From tower 5 onward, matching every interval and the starred note adds another 120. The requested pitch moves from the last socket to an interior socket at tower 15. A transposed melody still earns the interval bonuses. Players can move on without a perfect performance.

The wheel draws 2 N·m plus 0.25 per pin and 0.18 per pitch step above note 1, reflected through the selected beacon. The clutch releases after one turn. A pin reaches the pickup halfway through its division of the wheel. A saved performance tracks unwrapped input travel. Disconnecting the shaft stops the wheel. Offline travel settles trade without playing old notes on return.

The campaign checks all 33 wheels with pointer input and tests the active wheel's rotation against the beacon spindle. Set `CARILLON_WAV` to a writable WAV path on a run with an audio driver to record tower 21 in real time.

## Jubilee · the reward for restoring the kingdom

All 23 Daybreak meetings unlock a performance, even if some suns are missing. Each saved meeting supplies one movement. A sun adds a second bell. The player can conduct by picking the next clock and shifting the drive. Completing a performance saves its order. No further play is required to finish the campaign.

The mixed six-sun test save takes 136.8 seconds to play through at its starting gear. This optional replay is excluded from campaign and medal timings.

## High Noon · optional optimization after Daybreak

Complete all 23 Daybreak meetings to open twelve crossings. Missed suns stay available. Each crossing uses two endpoints from the existing city. Trace up to ten installed pipes without visiting a clock twice, choose an interior meeting clock and delay the shorter trip until both lights arrive together. The proof leaves the installed routes and original meeting records intact.

Each clock draws 0.55 N·m times its shaft speed relative to the drive. Its shutter takes a quarter or half of a local revolution. A faster shaft opens sooner and costs more torque. Teal rewards the lowest total pipe load. Gold rewards the smallest number of drive turns until the lights meet. Switching gear changes real time and stall margin while the turn target stays fixed. The game searches the player's connected paths and meeting points for both optima. Each medal pays 300 trade once, up to 7,200 total. No further unlock depends on these medals.

A legal route may already rule out both medals. The gauge uses the winning pipe sets from the crossing search to check the current path. It tracks the two targets independently and detects whether the same solution earns both. In Double Watch it also checks the reserved pipes and actual turn count of the first run. Players can undo to the last useful fork without revealing the solution. If an older save contains a partially drawn crossing, selecting the crossing again enables the gauge.

During High Noon, the board searches back from B through unused clocks. It highlights a neighbor only if the trip through it can still finish within ten pipes. The same check guards taps and drags. Earlier clocks still undo steps, including on old saves that already reached a dead end. The replay independently enumerates all complete paths and checks every partial route against the board.

On the chapter save, five crossings require separate routes to achieve both targets. The rendered test earned 24 medals in 17 launches over 171 simulated seconds with known solutions and one second per action. This measures execution only. Time spent exploring branches and comparing clock loads needs player testing. Track this challenge separately from time to Daybreak.

## Double Watch · optional optimization after Daybreak

Double Watch opens alongside High Noon. The two challenges keep separate records and neither gates further play. All 38 Aurora pipe mounts are available here, so a player who skipped optional stars can still find a pair. Completed launches install spare pipes without changing High Noon targets or Daybreak records.

A pair connects the same endpoints twice without sharing a pipe in either direction. The two runs use the same drive in sequence. Peak torque is the greater of their loads and total turns are the sum of their meeting times in drive revolutions. One of the twelve chapter crossings requires different pairs to optimize both. Another 24 medals pay up to 7,200 trade.

The automated chapter replay took 26 launches and 274 simulated seconds with the solutions known and one second per action. Measure player planning time separately. Exclude this optional challenge from time to Daybreak.

## Allocating the shaft

The brass balance opens a live production panel after Gearmill 1. A single die prioritizes shaft travel. The twin press mints 75% more brass per output revolution and adds viscous drag of 0.14 × motor stall torque / free speed at the output. The selected pair still reflects that damping by its squared speed ratio. Switching dies preserves the current speed and every partial turn. The game saves the die choice. Older saves and new eras start on Single.

The four settings compare brass per second and rpm at steady load. During city and Northreach lifts, the panel simulates the current work through payment, load changes and spring depletion to compare completion time and cash remaining. The next price is one available option. When idle in the central city, drag a workshop row right to reinvest in an existing workshop. The construction uses the ordinary lift and consumes time and brass. The quoted income gain excludes spring power.

In the one-second simulation in `tests/campaign.gd`, a player who knows the following price can use Twin until it is funded, then switch to Single to finish lifting. All four runs use the same winding policy.

| Route | Single throughout | Twin until funded |
| --- | ---: | ---: |
| Direct | 16m09s | 13m11s |
| Trade | 15m23s | 13m55s |

These timings omit search and decision time. The ordering reverses under the two policies. Extra investment helps the Single route, while a player who actively manages the press reaches the Sun sooner on the direct route. By Tideforge the fourth Gearmill costs less than one second of income in some setups. Its construction time is the larger commitment.

## One bearing set for the outer districts

After the Great Bell, a single Brassworks lets you borrow the rollers from the imported jack. Its plain bushing adds the same drag as lending the rollers to Starwatch. The preview compares steady brass per second at the current load and with the lifts idle, holding gearing, buildings and die constant. The extra drag ends when you return the rollers or complete Brassworks 2. Finishing the press while the rollers are away leaves them on the receiving shaft permanently available for transfer.

Brassworks 4 supplies a bearing set. Buying an independent set at Brassworks 2 or 3 costs 4,900 brass, the price of the Floodgates. Drag the roller bearings from the kingdom map or brass panel to Tideforge or Cloudspire. The same set can move between both districts for free and transfer to Meridian once both are complete. A new era resets it.

The fitted drum loses half as much torque to friction at the same speed. Gravity, remaining travel and shaft angles stay unchanged. A stationary overloaded lift still needs a lower ratio or more motor torque. Both lifts share a shaft, so transferring the bearings may affect both completion times. The drag shows before and after times for each running lift. An idle lift assumes Reduction and includes time to raise the purchase price. Esc cancels before payment.

The one-second direct route in `tests/campaign.gd` pays for each lift first and fits bearings when affordable. With Single, it takes 946 seconds versus 969 without bearings. With active press changes, it takes 758 seconds versus 791. In the separate production replay, starting with exactly the Floodgates price and buying bearings first delays completion by about 15 seconds. A funded Floodgates lift with surplus brass finishes about 3.6 seconds sooner. The estimates depend on the current load and gearing.

## Carrying bearings into Northreach

The first Forge or Mint beacon opens a new socket. Transfer the Great Bell bearings free or fit the set for the first time at the same workshop price. Drag from the map during restoration or from the brass readout, including while inspecting a lift.

The Forge halves friction in the Northreach line and its active lift. The Mint adds the base trade value of a second blank to each of its six impressions and reflects an extra 0.45 N·m per rad/s of table speed into the line. It leaves the physical blank count, polish and die bonuses unchanged. Moving the bearings preserves angular velocity and position. Both options depend on the existing drive.

The comparison uses steady production without winding. A separate simulation includes stored winds, unpaid work and changes in load up to the next stop. When the next stroke accepts a counterweight, the affordability check includes it. Players can still order a plain stroke.

In the zero-brass Northreach replay in `tests/north.gd`, Dawn Gate, Forge and Mint come first, with 1.5 seconds between orders and no winding. The Foundry link and tower take 49.36 seconds on Forge. Mint can fund the counterweight and finishes in 44.51 seconds. Moving back to Forge for the weighted tower takes 43.24 seconds total. With more saved brass the player may already afford the weight on Forge.

## Tooling before the Crown

Lighting the Forge or Mint opens a map shortcut into that machine. Tuning both lets the player drag between gear badges while other districts remain dark. The source machine makes a tool for the destination. Reversing the drag replaces the previous tool. The Crown can eventually keep both.

- Mint → Forge cuts valve seats over six Mint turns. The motor gains 2 N·m for links and lifts, including standard lifts.
- Forge → Mint cuts dies over two Forge turns. The Mint adds 50% of base value per polished blank and can shape future counterweights. For the same brass, the first part of a weighted tower lift needs 2 N·m instead of 5. A weighted lens needs 4 N·m instead of 9 after pickup. A teal stripe marks the fitted collar.

The die must be finished when the counterweight is installed. A reserved delivery uses the tool available when it is funded. Tool changes leave existing weights intact. The Northreach tests compare identical funded lifts across both tool directions. Speed and Overdrive can magnify load differences near a stall. Shifting down can beat either investment.

## Switching dies during the opening

From Gearmill 1, drag the brass balance down to compare dies at the current ratio. The estimate shows time to afford the next purchase when idle. With an order it includes funding, construction and the brass remaining at completion. A short click opens the full panel. Once built, the Brassworks anvil also accepts the gesture at close range.

In the Gearmill 2 replay in `tests/production.gd`, starting one second after enabling the first mill without winding, Torque takes 18.65 s with Single and 14.64 s with Twin. Switching from Twin to Single 150 ms after payment takes 14.14 s total. In Speed the same strategies take 11.80 s, 11.92 s and 10.90 s respectively. These are isolated order times. Keeping Twin through construction leaves more brass for the following purchase.

### Automatic press and the Sunwheel fork

After Brassworks 1 the player can fit a cam once and leave the press unattended. Each setting trades lift speed for the balance available when the lift finishes. The Sunwheel comparison includes both saving and travel at the current ratio. It assumes no further input.

Opening replays in `tests/campaign.gd` use a five-second winding cadence, no bearings and one press selection after Brassworks 1. Times are simulated seconds to the Eternal Sun.

| Route | Twin | Lift first | Bank 1× | Bank 1½× |
| --- | ---: | ---: | ---: | ---: |
| Direct, 27 lifts | 812 | 872 | 817 | 805 |
| Workshops, 34 lifts | 875 | 871 | 846 | 849 |

The other notches allow finer control. The same replay runs all seven settings without changing the cam between lifts.

| Route | 0% | 25% | 50% | 75% | 100% | 125% | 150% |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Direct | 872 | 857 | 842 | 828 | 817 | 807 | 805 |
| Workshops | 871 | 861 | 852 | 848 | 846 | 847 | 849 |

With Gearmill 3 and Brassworks 1, the Terraces replay in `tests/press_view.gd` starts in Torque with Reduction and no extra winding. At 0% the lift takes 28.5 seconds and Roof spires becomes affordable after 47.5 seconds. At 50% the lift takes 29.4 seconds and the next purchase is affordable after 45.6 seconds. At 100% the lift ends before the press reaches its reserve, so 125% and 150% produce the same outcome for this lift.

The two original bank settings finish within three seconds on the workshop route. That is too small a margin to recommend either as a universal strategy. The larger decision is how much to invest in workshop capacity before pressing on.

### Two ways to supply the Great Bell

After the Starwatch orrery, Skyport 3 opens the sky lanes and qualifies the city to build the Bell. Brassworks 4 can cast it without the sky lanes. Brassworks also supplies one movable bearing set for free, even if completed after the Bell. It never refunds bearings already bought. Neither workshop excludes the other.

The campaign test compares the direct route with a city that builds two extra Brassworks upgrades and stops at Skyport 2. Both wind every five seconds while saving and equip each outer lift after payment as soon as possible.

| Press policy | Skyport 3 | Brassworks 4 |
| --- | ---: | ---: |
| Single | 15m 46s | 15m 51s |
| Twin after Brassworks 1 | 13m 00s | 12m 45s |

These are simulated times to the Eternal Sun. The slim timing difference leaves room to choose between a working air route and a reusable tool. The foundry route keeps the sky carrier dormant until the player adds Skyport 3.

### Balancing a heavy drum

Skyport 3 unlocks counterweights on four paid lifts. Tidal wheel and Eternal sun put their heavy cam second. Trade fleet and Zodiac dial start under load. The counterweight costs 20% of the lift price and halves the suspended torque for that lift only. It can be fitted before the heavy cam engages. The offer expires when the loaded part has passed. The drum retains its angle and speed at attachment. Bearing friction and the rest of the train are unchanged.

While dragging, each card previews the fastest fixed main and local gear combination for that drum, with or without a weight. A solo lift also quotes the time from now to funding the follow-up, assuming no further input. A shared drive can change the speed of other active jobs. Dropping on the ring leaves gearing alone.

In the stalled Tideforge input test, Torque and Reduction alone restart the waterwheel and finish in 31.8 seconds. Spending 1,700 shortens that to 27.7 seconds, while the time to fund Power coupling drops from 41.8 to 41.3 seconds. The simulation checks 16 combinations across both gear pairs and the four lifts, including two recoveries from rest, save and restore, and offline travel.

On the direct route with bearings and five-second winding while saving, buying weights as soon as affordable increases the Single run from 946 to 949 seconds and cuts the Twin run from 780 to 770 seconds. Both end with less brass. These timings are measured by `tests/campaign.gd` and exclude time to inspect the choices.

### Skyport delivery

Starting in 0.13.729, airlift quotes include 1.6 seconds of independent flight time. Payment occurs at dispatch. The solver keeps the original load until contact, splits the stroke at that instant, then lowers the shoes over the remaining heavy travel. Speed and shaft position stay continuous. The balloon frame departs over 1.25 seconds. Finishing the heavy stage before landing refunds the fare exactly once.

The campaign checks staggered shipments on a stalled shaft, refunds on both kinds of cam, and frame-by-frame agreement with offline travel. The production test checks clearance against the swept Zodiac pinion and captures approach, contact and departure. To render the five-second stalled Tideforge replay at 24 fps, run the following in the project directory with a display available.

```sh
NORTH_SHOTS=/tmp/clockhaven-air godot --audio-driver Dummy --script tests/production.gd -- --air-film
ffmpeg -framerate 24 -i /tmp/clockhaven-air/air-%03d.png -c:v libx264 -pix_fmt yuv420p -movflags +faststart airlift.mp4
```

### Bridge gears after the Great Bell

In 0.13.730 the first, second and third blanks take one, two and three additional paired drum turns. Each interval credits the smaller powered travel of Tideforge and Cloudspire. Starting the other lift late, opening a clutch or racing ahead on one side reduces the overlap. The same integration handles time away. A player building in sequence can buy the remaining work for up to 12,000, 32,000 and 70,000 brass. No location requires a gear.

Each fitted gear adds 2 N·m of motor stall torque at Tideforge or 15% of the main press batch at Cloudspire. The bonuses within each group add. Moving a gear leaves shaft speed and phase continuous. These assignments survive the Sun and reset on voluntary rewind.

Run `godot --headless --script tests/branches.gd -- --gears` to compare the Trade route starting with Cloudspire and alternating the two districts in Reduction. These scripted runs fit gears at the first quarter-second tick after cutting, without budgeting player decision time.

| Strategy | Sun reached | Brass at Sun |
|---|---:|---:|
| Leave the three gears loose | 14m 58s | 92,232 |
| Fit all to Tideforge | 14m 29s | 92,640 |
| Fit all to Cloudspire | 14m 38.25s | 198,282 |
| Buy as soon as affordable during lifts and fit to Tideforge | 14m 46s | 92,722 |

Early buying draws down the funds for the next lift. Even though it gives earlier access to torque, this policy loses 17 seconds against earning the three gears through overlapping work.

### The first spare gear

Version 0.13.731 opens the first production choice as soon as the starter mill turns. Commissioning Brassworks before committing the roof gear costs 26 brass. Starting the roof first leaves Brassworks at 38. A planned press retains its quote until cancelled or paid, including across saves. The second press opens Sunwheel even at Gearmill 1.

The campaign test runs six starter clicks, two seconds per fitting, no extra winds, Single and Reduction. Each row holds its main ratio from the first mill onward. Times are seconds from the start. The mixed routes finish with three mill levels and one press.

| Main drive | Order after the first mill | Auto available | Sunwheel open | Windmill complete |
|---|---|---:|---:|---:|
| Torque | Roof, press, roof | 60.5 | 69 | 219.5 |
| Torque | Press, roof, roof | 52 | 67.75 | 216.5 |
| Torque | Press twice | 52 | 81.75 | 226.75 |
| Speed | Roof, press, roof | 47 | 54 | 178.75 |
| Speed | Press, roof, roof | 42 | 56.75 | 179.75 |
| Speed | Press twice | 42 | 69 | 260.5 |

Staying on Speed with only one mill slows the loaded windmill. The press route lets you upgrade the mill later. A separate simulation with a five-second wind cadence while saving stayed at one mill through the entire opening and reached the Sun at 18m 59s. The direct route at the same cadence took 16m 09s. These are simulation timings.

### Matching the drive to the load

The first two orders reward different choices. With one Gearmill, zero brass and a stationary motor, the simulation in `tests/workshop_shift.gd` gives these seconds to completion without hand work.

| First order | Torque throughout | Speed throughout | Speed until payment, then Torque |
| --- | ---: | ---: | ---: |
| Gearmill roof | 19.65 | 12.67 | 13.62 |
| Brassworks | 37.87 | 27.91 | 25.66 |

The shift spends no extra brass. It affects the whole shaft and leaves it in Torque. Staying in Speed can make sense when the next purchase matters more than the current lift. The forecast includes the motor's current motion and hand work, so a running city can show different times.

### Two ways to supply the Skyport

After Sunwheel, Gearmill 4 can power an imported jack. Brassworks 2 cuts the screw locally. From Gearmill 3 and Brassworks 1, with an empty treasury, stationary motor and Single selected, the two purchases compare as follows.

| Route | Upgrade | Dock | Total brass | Torque | Speed |
| --- | ---: | ---: | ---: | ---: | ---: |
| Gearmill 4 | 76 | 390 | 466 | 53.7 s | 41.6 s |
| Brassworks 2 | 104 | 300 | 404 | 48.1 s | 45.3 s |

With 410 brass on hand, the Torque times become 19.1 s and 23.8 s. The earlier mill upgrade has time to help with the heavy lift. An imported jack runs on a separate bearing until a local press can recut it for the shared shaft. Only the first dock carries the import charge. Payment fixes the price, including the reserve used by the automatic press.

The imported jack gives the player one movable set of rollers. A plain journal adds drag at Skyport while the rollers halve viscous drag on the Starwatch drum. The load still requires the same starting torque. With Gearmill 4, Brassworks 1, a stationary motor, no brass, Torque and Overdrive, the simulated Observatory reaches payment at 77.1 s with the rollers at Skyport or 81.1 s with them at Starwatch. The respective finish times are 126.4 s and 111.6 s. Moving the rollers just after payment saves about 19 s over leaving them at Skyport throughout. Reduction has a smaller gain. Compare both pairs before committing.

A press finishing with the rollers at Starwatch frees them for subsequent Starwatch projects. If the lift finishes first, they return to Skyport. A remote Brassworks 2 order is offered on the first two lifts after transfer. Its forecast includes the expense and simultaneous load. A missed deadline at release costs nothing. A later change in drive can still change which project wins. The passive routes below leave the rollers at Skyport.

The longer decision depends on reinvestment. Simulated seconds to the Eternal Sun below use the same five-second winding cadence and transferable bearings on both routes. Each run starts from scratch. In the last two columns the second workshop upgrade comes immediately after the first dock.

| Press setting | Mill only | Press only | Mill then press | Press then mill |
| --- | ---: | ---: | ---: | ---: |
| Single | 963 | 982 | 952 | 945 |
| Twin | 778 | 804 | 778 | 776 |
| Lift | 838 | 864 | 838 | 834 |
| Match | 783 | 807 | 783 | 780 |
| Extra | 774 | 798 | 774 | 770 |

These small differences can change with hand work. The comparison in the city only predicts the two purchases through the dock. It makes no assumptions about the player's plans after launch.

### The spare gear and the spring gearbox

The mill and press compete for the first spare. Pay for Gearmill 2 before the first press to use the spring gearbox as soon as the roof seats. A planned discounted press holds the spare until cancelled or paid. Spending it on the press saves 12 brass and defers the spring gearbox to Gearmill 4. Older saves without a record of the first purchase keep the original Gearmill 4 unlock.

The fresh opening replay in `tests/spring_fork.gd` compares a single winding while saving for Brassworks and halfway through raising it. It leaves the main drive in Torque and uses no hand assembly.

| Time remaining | No pull | Long pull | Burst |
| --- | ---: | ---: | ---: |
| Saving for the first press | 26.8 s | 25.8 s | 25.9 s |
| Halfway through the lift | 4.7 s | 4.2 s | 3.5 s |

The limited resource is the work stored in the spring. At a fixed motor rating, the 24-tooth pair supplies 14% extra torque for three input revolutions. A 12-tooth pinion driving 36 teeth supplies 42% for one. The two pairs have the same center distance. A winding queues only the clicks the ratchet can accept. Torque starts on the first click and the barrel unwinds according to actual motor travel, including during offline play. Burst disengages at empty. The Flame guide raises both assist values proportionally.

In the Tidal wheel replay, the motor stays in Torque with Overdrive on the drum. Each row starts from the same state for both alternatives and compares a single pull. The second row starts after ten seconds of unassisted axle work.

| Point of winding | Long pull to finish | Burst to finish |
| --- | ---: | ---: |
| Starting the axle | 47.6 s | 58.0 s |
| Waterwheel engaged | 39.1 s | 32.5 s |

With the trade masts lifting at the same time and the main drive in Speed, the two drums require 23.94 N·m at the motor. The long pull holds at 22.8 N·m. Converting that charge to Burst gives 28.4 N·m and starts both drums. Switching to Torque also works. The choice leaves the local drums and their installed gearing intact.

### Making a gear before the Great Bell

Brassworks 2 opens a three-stroke press job. The ram stamps four teeth at a time. Pay 30 brass for a ready blank or mill scrap under an additional 0.55 N·m·s/rad of drag until impact. Scrap takes three more output revolutions than a ready blank. A stalled shaft holds the work. At the Bell, finished teeth count toward the first bridge gear. Only an unstruck paid blank returns 30 brass. A complete gear occupies the first bridge slot, keeping its torque or income bonus.

The press replay tests all eight feed sequences with Gearmill 1, Brassworks 2, 100 brass and a stopped motor. It fits Reduction throughout Sunwheel, leaves Single engaged, and moves the finished gear to income while saving and torque under load. Times below are cumulative simulated seconds from planning Terraces, sampled every 0.1 s without winding.

| Drive | Feed sequence | Gear ready | Terraces | Windmill |
| --- | --- | ---: | ---: | ---: |
| Torque | Three brass | 10.5 | 32.2 | 130.5 |
| Torque | Scrap then two brass | 24.2 | 25.8 | 129.2 |
| Torque | Three scrap | 47.4 | 26.8 | 130.0 |
| Speed | Three brass | 8.3 | 27.3 | 143.0 |
| Speed | Scrap then two brass | 23.9 | 25.4 | 145.1 |
| Speed | Three scrap | 46.8 | 27.6 | 150.1 |

In tests/campaign.gd each route finishes the windmill on Gearmill 3 and Brassworks 1. It then buys one more workshop, winds every five seconds while saving, and follows the same path to the Eternal Sun. The forging routes feed each paid section at the first affordable one-second check and keep the gear in one place. These simulations omit time spent learning or manipulating the press.

| Die | Gearmill 4 | Brassworks 2 alone | Gear on Gearmill | Gear on Brassworks |
| --- | ---: | ---: | ---: | ---: |
| Single | 16m 24s | 16m 45s | 16m 10s | 15m 52s |
| Twin | 13m 22s | 13m 56s | 13m 23s | 13m 42s |

Twin produces more brass per turn but adds drag. In these runs the extra torque pays off with Twin, while Single gains more from extra brass. Players can also change the fitting between lifts.

### Choosing between the lift and the next purchase

Before the Bell, drag the forged gear in the city, district, production panel or map. In the city the two targets follow the roof shafts. With a gear fitted, the center of the turquoise collar starts a transfer and the surrounding wheel stays available for workshop controls. Shift-click still moves the camera pivot. The forecasts stay available when a roof is hidden. Before ordering a Sunwheel or Starwatch project, compare funding and total finish time assuming you fit Reduction now. After placing a pair, the comparison uses that plan. Both sockets simulate from the current flywheel speed and spring charge. For a solo Sunwheel or Starwatch lift, the last line includes the time to finish the lift and fund its successor. Any later winding or change in gearing can change that time.

In tests/press_jig.gd, a Gearmill 2 and Brassworks 2 city spends its entire 175 brass on Terraces in Reduction. With no winding, the Gearmill fitting finishes in 13.8 seconds and funds Roof spires in 31.5. The Brassworks fitting finishes in 14.5 seconds and funds Roof spires in 29.0. The test advances both choices in 10 ms steps and buys the spires. A separate Windmill replay checks the opposite case, where the Gearmill leaves a shortfall but still funds the Skyport first.

### Windmill clutch

Restoring Sunwheel adds an automatic clutch to the first bridge gear. A manual fitting stays where you put it. Auto adds 15% of the base batch between lifts and switches to 2 N·m of motor torque when a lift is paid. It waits for the last active lift to finish before switching back. Only one bonus applies at a time. A second and third gear remain available for fixed production or torque. The first gear retains its setting through the Great Bell and save loads.

The opening campaign test now also fits Auto as soon as the Windmill and first gear are both ready. With the same routes and winding policy as the table above, Single reached the Eternal Sun in 15m 51s and Twin in 13m 21s. With the Lift first cam, the two fixed placements took 14m 18s and 14m 23s. Auto took 14m 07s. The automated clutch removes repeated transfers. Choosing the die, timing the investment and choosing when to hold a fixed output are still up to the player.

### Precision gears after the Great Bell

The Windmill can time a second district order. This requires Auto on the first gear and an unfinished second or third gear. In Overview, start one district lift and drag a spare pair from the other bridge. Three routes use the same pair, motor and current spring charge. No extra winding is assumed.

| Route | When the second lift starts | Both finished | Brass at finish | Reward |
| --- | --- | ---: | ---: | --- |
| Together | As soon as funded | 28.3 s | 4,600 | One gear and a partial blank |
| Windmill | At the shared cutting mark | 34.4 s | 6,012 | One precision gear |
| Queue | After the first lift finishes | 46.2 s | 8,770 | No gear |

These are simulated results for Gearmill 3, Brassworks 2, Skyport 3 and the Bell, starting with 10,050 brass, Floodgates and Sky docks both in Reduction and no stored spring power. The end balances occur at different times. Together can already be earning on an idle shaft or starting the next job by the time the other routes finish.

The cutter advances at the slower drum's speed. The Windmill waits until the running drum has just enough travel left, accounting for a scheduled ratio change, then releases the brass order. Putting the final tooth on the same stroke as a lift stop earns a gold rim, worth +3 N·m or +20% of base brass per turn. Normal gears give +2 N·m or +15%. The bonus follows the gear. Winding and shifting the main drive change the wall time without moving the mark. Spending the reserved amount elsewhere, turning by hand or changing a local ratio after engagement can spoil the timing. The player keeps any actual cutting progress. No precision gear is required to open Meridian.

Run `godot --headless --script tests/cut_cam.gd -- --logic` to check the route forecasts, reload and offline behavior. The rendered replay also covers incorrect ratios, fitting by dragging onto the Windmill, the live gauge and moving the earned gear to Tideforge.

### Choosing what to save for at the Great Bell

With Auto fitted, dragging the first bridge pair now compares three ways to run both drums. Starting each as soon as it can be funded can leave too little shared travel to cut a gear. Queue avoids a combined stall. Windmill holds the first lift until both prices are covered, then charges each at engagement. Spending elsewhere after that first payment can still spoil a cut. The forecast assumes unchanged settings and no further input.

Seconds from the Bell to the Eternal Sun in the direct opening simulation, rounded to tenths.

| Press | As funded | Precision gear on Tideforge | Precision gear on Cloudspire |
| --- | ---: | ---: | ---: |
| Single | 481.9 | 464.3 | 453.9 |
| Twin | 425.6 | 411.8 | 432.1 |

Run `godot --headless --script tests/cut_cam.gd -- --logic` to reproduce. The simulation forges the first gear, fits Auto and winds while saving through the Bell (420 seconds Single, 348 Twin). From there it stops winding, starts with Floodgates, uses Reduction throughout, fits the reward immediately, finishes Tideforge, then Cloudspire and Meridian. These are scripted routes. Single gains most from extra brass, while Twin already produces enough that reducing lift time matters more.
