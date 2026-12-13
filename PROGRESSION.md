# Clockhaven progression review

The first era targets roughly fifteen minutes of active play. That is a design target for this game. The comparisons below use the cost curves, generator efficiency and prestige concepts in Anthony Pecorella’s [The Math of Idle Games, Part I](https://blog.kongregate.com/the-math-of-idle-games-part-i/) and [Part III](https://blog.kongregate.com/the-math-of-idle-games-part-iii/).

## What earns, what limits and what persists

| Stage | Player decision | Economic effect |
| --- | --- | --- |
| Winding bench | Turn the crank and fit the loose gear | The first six notches fund a mill. Later strokes supply a capped burst of torque. |
| Central plate | Choose workshop upgrades or save for the next district | Brass buys permanent capacity for this era. Upgrade prices generally rise by 1.85× while marginal production depends on shared load. Check the Book for net rates. |
| Sunwheel | Fit a local ratio, turn the rim while saving and choose when to shift | Light terraces favor speed. The tower favors reduction and the sails favor overdrive on the direct route. Finishing the windmill doubles spring charge per stroke. |
| Starwatch | Upgrade the Skyport or finish the orrery | Skyport levels increase output and load. Starwatch adds yield and unlocks the Bell with Skyport level three. |
| Bell and branches | Rewind early, fund trade, add torque or run both branches | Cloudspire raises brass per turn. Tideforge adds 3 N·m per stage and a smaller yield bonus. Running lifts together increases reflected drag. |
| Meridian | Complete four lifts and decide when to reset | A Bell reset earns +0.5 permanent production multiplier. Finishing Meridian earns +2 total and one sun. Future jobs require their base angle divided by the square root of (1 + 0.5 × suns). |

Torque is instantaneous. The spring stores seconds of assistance. Only brass is spent. The live N·m reading during a lift is its load torque, while the Book shows output torque. A 24-to-16 pair turns the drum 1.5 times per shaft revolution and reflects 2.25 times its drag. The 16-to-24 pair reflects 4/9. Compare estimated completion times since the faster ratio can slow the motor more than it helps the drum.

## Workshop returns

The first Brassworks roof pair establishes two parallel shafts. Levels three through five reuse those bearings. Each adds 0.16 to the load coefficient before division by the free speed. At the old value of 0.85, the added drag outweighed the extra production in 93 of 590 steady-rate purchase checks. The campaign test covers both main ratios, all legal workshop levels and a fixed district configuration for each combination. It checks the gain after construction with no spring or active lift. A purchase can still take time to pay for itself.

Each mill upgrade adds 2 N·m of stall torque. The preview shows the extra capacity beside the estimated change in steady brass production. Actual operating torque depends on speed and load.

## Pacing evidence

One cancellable plan buys a workshop, upgrade or district lift when the full price is available. All Gearmill upgrades, every Brassworks level, every Skyport level and the Great Bell allow hand fitting up to 16% of construction travel. While saving, the player can turn the local drum up to a quarter of its travel. The ratchet holds that progress if the player redirects funding. The Observatory dome, Tidal wheel and Sun core accept a second hand turn between 50% and 75%. Grabbing the powered rim temporarily opens its clutch. The stage comparison below uses this stroke only on the Sun and budgets five seconds for it. Only powered lifts load the main shaft. Plans and hand progress persist through saves. Offline simulation is capped at eight hours.

| Scripted fresh run | Duration |
| --- | --- |
| Direct | 16:00 |
| Extra workshop investment, Cloudspire first | 15:16 |
| No assistance after starting | 16:36 |
| Regular spring assistance | 14:42 |
| Continuous winding at 5 Hz / 60 Hz | 14:28 / 14:25 |
| Pointer route with disconnections | 16:15 |
| Pointer route with a two-second Bell fitting | 16:11 |

The Great Bell costs 3,450 brass. The pointer route with `--fit-bell` allows three seconds to return from Starwatch, then places the drive gear with 2,850 brass and turns the crown through its stop before automatic funding. Players who save longer can still pay immediately.

Between 40% and 58%, pull the handle above the dial to raise the belfry. The shaft keeps driving the lift. The hand sets a minimum height, so a stationary pointer earns nothing and retracing a stroke cannot double the travel. The handoff leaves the roof and finial to the motor. This gesture spends no brass and adds no power to other shafts.

Reproduce with `tests/campaign.gd` and `tests/route.gd`. The scripts skip human reading time and camera travel. They measure selected strategies, not an optimal solution or a promised human completion time. The next useful human observations are whether the player can predict the effect of reconnecting a heavy load and whether a planned purchase feels safe to leave unattended.

## What does a timely shift earn?

These isolated lifts start from rest with the spring empty. For each row, `tests/campaign.gd` runs both fixed ratios and a third run that switches to the faster pair at the load change. All three use identical workshop levels and advance at 60 Hz. A player can earn a few seconds by attending to the machine while an unattended lift still finishes.

| Project | Best fixed pair (seconds) | Shift at load change (seconds) |
| --- | ---: | ---: |
| Windmill | 28.62 | 24.98 |
| Observatory | 33.70 | 30.33 |
| Tidal wheel | 41.78 | 36.23 |
| Trade fleet | 46.15 | 38.93 |
| Zodiac dial | 45.75 | 39.40 |
| Eternal Sun | 59.08 | 51.37 |

## Time versus production

The main shaft earns brass per revolution. Overdrive can finish a light stage sooner while leaving fewer main shaft turns to fund the next lift. The gear badges show both consequences. The brass estimate counts gross production until the next load change or completion. It assumes no further input.

The three `stage_route` checks in `tests/campaign.gd` use the direct route, one initial turn over six seconds, assistance every five seconds and one-second steps. All buy the next project immediately when funded. The quick route compares completion times on first fitting and at each load change.

| Strategy | Initial winding | Saving | Construction | Total |
| --- | ---: | ---: | ---: | ---: |
| Keep reduction | 0:06 | 4:48 | 10:13 | 15:07 |
| Pick the shortest stage | 0:06 | 6:58 | 8:28 | 15:32 |
| Reduction with hand work while saving and at the Sun core | 0:06 | 6:02 | 7:40 | 13:48 |

The shorter stages save 105 seconds of construction, but funding takes 130 seconds longer. The hand route assumes immediate turning to the stop on every unfunded plan. With the five-second Sun stroke it saves 79 seconds overall. Its saving column includes time available to work the shaft or rim. Its longest wait is 27 seconds at the windmill. Different orders, parallel lifts or another spring cadence change the tradeoff.

Compared with 0.8.5, the revised prices and longer drum travel cut total saving time on the reduction route from 6:15 to 4:48. The longest single wait fell from 29 to 24 seconds. The next playtest should check whether the player notices the handoff and finds the longer powered stages engaging.

## Combined assists

Run `CAPTURE_DIR=/tmp/clockhaven-inspection godot --headless --script tests/strategies.gd` to reproduce the 24 rows in the CI inspection artifact's `strategies.csv`. The script runs each route with instant decisions and with a two-second delay between purchases, doubled when changing sites. Those delays and the first six seconds of winding are included in the total separately from saving and construction.

The first strategy gives no help after startup. Each subsequent strategy adds to the previous one. First, plan unfunded purchases, turn each available hand fitting to its stop immediately and wind every three seconds during saving and construction. Next, select the main ratio with the higher steady brass rate. Finally, also select the faster local hoist each second. Shifts and hand strokes take no time in this model. The most aggressive trade run completes in 11:52 with 50 shifts and 29 hand fittings, compared with 15:41 unassisted. These timings give a way to check how much the mechanics reward active play. A human run includes time for aiming, dragging and reading the machinery.


The third route builds the Brassworks and upgrades it once early, takes the Gearmill to level five and stops at Skyport level four before Starwatch. It restores Tideforge first. It takes 15:08 unassisted or 11:33 with 64 shifts and 29 hand fittings under the instant-input assumptions. The trade route now trails this aggressive run by 19 seconds. The routes use different district orders as well as different workshop levels.

## Timed placement and hand travel

Open `pacing.html` in the CI inspection artifact to compare 27 runs by route, placement delay and assistance. To regenerate the report locally, run these commands from the project root.

```sh
export CAPTURE_DIR=/tmp/clockhaven-pacing
godot --headless --script tests/pacing.gd
python3 tools/pacing.py
```

The simulation advances in quarter seconds, places one project at a time and holds reduction. The player turns at two radians per second after a one-second reaction time and can help on three heavy lifts. During the Orrery lift the player turns the smaller roof at one radian per second after funding and seating the plinth. A two-second placement delay doubles on site changes. On the direct route, hand fitting takes 14:38 and the motor alone takes 16:41. The longest gap after placement at the Observatory fell from 50 seconds to 26. The Orrery gap fell from 48.75 to 24.75 seconds with the roof drive. Hand driving the paddles reduced the Tidal wheel gap from 48.5 to 21.25 seconds. During power coupling the player pulls a paddle through 1.66 radians in one second with half a second to regrip. This reduced the coupling gap from 46 to 21.25 seconds. Turning the zodiac dial at one radian per second after funding and seating the pedestal cut the Celestial rings gap from 45.25 to 20 seconds. Turning the growing dial from 25% until the inlay starts at 50% reduced its own gap from 40.5 to 15.5 seconds. At Cloudspire, the player can tow a mast from 35% to 60% of the fleet lift. The 72-tooth rail drives the 12-tooth input six times as far in the opposite direction. The longest gap at the fleet falls from 34.25 to 16.25 seconds. Turning the Windmill collar reduces its longest gap from 40 to 23.5 seconds. Raising the Bell frame cuts the gap there from 37 to 20.25 seconds. Turning the twin cranks cuts the gap at Lift towers from 34.5 to 13.75 seconds. Pulling the gate from 25% toward 60% at 17.5 percentage points per second reduces the Floodgates gap from 32.5 to 14.75 seconds, including the wait for funding. The longest gap on the direct hand-fitting route is now 30 seconds at the Eternal Sun. These are opportunities to observe a playtester, since the model cannot tell how engaging it is to watch the mechanism.

## When should the second district start?

Watch the two district tabs after the Bell opens. You can travel to a second district while the first lift runs. Fit its gears to share power immediately or plan a lift while saving brass. Both loads slow the common shaft. Disengage a gear to pause that lift and free up power for the other one.

Open `branches.html` in the CI inspection artifact to compare 70 ways of ordering four Tideforge and four Cloudspire lifts. Each row pairs a serial run with one that can switch districts after funding. Placement takes two seconds at the same site and four on a switch, including travel. Only the two districts use the selected pair. Both must finish before Meridian. The simulation includes six starting winds and no later help. It samples decisions and overlap every quarter second.

With the trade route and reduction, alternating from Cloudspire saved 59 seconds over the same serial order. It beat the fastest serial order for those settings by 41.5 seconds. In overdrive, the fastest trade order saved no time through overlap. Brass availability and reflected drag both matter. This sweep holds each drive ratio fixed and excludes other strategies such as shifting at a load change.

```sh
export CAPTURE_DIR="$(mktemp -d)"
godot --headless --script tests/branches.gd
python3 tools/branches.py
```
