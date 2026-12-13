# Clockhaven progression review

The first era targets roughly fifteen minutes of active play. That is a design target for this game. The comparisons below use the cost curves, generator efficiency and prestige concepts in Anthony Pecorella’s [The Math of Idle Games, Part I](https://blog.kongregate.com/the-math-of-idle-games-part-i/) and [Part III](https://blog.kongregate.com/the-math-of-idle-games-part-iii/).

## What earns, what limits and what persists

| Stage | Player decision | Economic effect |
| --- | --- | --- |
| Winding bench | Turn the crank and fit the loose gear | The first six notches fund a mill. Later strokes supply a capped burst of torque. |
| Central plate | Choose workshop upgrades or save for the next district | Brass buys permanent capacity for this era. Upgrade prices generally rise by 1.85× while marginal production depends on shared load. Check the Book for net rates. |
| Sunwheel | Fit a local ratio and decide when to shift | Light terraces favor speed. The windmill favors reduction on the direct route and doubles spring charge per stroke. |
| Starwatch | Upgrade the Skyport or finish the orrery | Skyport levels increase output and load. Starwatch adds yield and unlocks the Bell with Skyport level three. |
| Bell and branches | Rewind early, fund trade, add torque or run both branches | Cloudspire raises brass per turn. Tideforge adds 3 N·m per stage and a smaller yield bonus. Running lifts together increases reflected drag. |
| Meridian | Complete four lifts and decide when to reset | A Bell reset earns +0.5 permanent production multiplier. Finishing Meridian earns +2 total and one sun. Future jobs require their base angle divided by the square root of (1 + 0.5 × suns). |

Torque is instantaneous. The spring stores seconds of assistance. Only brass is spent. The live N·m reading during a lift is its load torque, while the Book shows output torque. A 24-to-16 pair turns the drum 1.5 times per shaft revolution and reflects 2.25 times its drag. The 16-to-24 pair reflects 4/9. Compare estimated completion times since the faster ratio can slow the motor more than it helps the drum.

## Pacing evidence

With no further winding after the opening, the first two saving periods fell from 23 and 26 seconds to 14 and 17. The wait before the windmill fell from 45 to 30 seconds on the serial route. Fitting a district gear early now automates one purchase, so the player can tend another site. One cancellable plan preserves the choice of which branch to fund. The plan spends only when fully affordable and survives saves. Offline progress is capped at eight hours.

| Scripted fresh run | Duration |
| --- | --- |
| Direct | 15:02 |
| Extra workshop investment, Cloudspire first | 14:37 |
| No assistance after starting | 15:46 |
| Regular spring assistance | 13:58 |
| Continuous winding at 5 Hz / 60 Hz | 13:43 / 13:41 |
| Pointer route with disconnections | 15:16 |

Reproduce with `tests/campaign.gd` and `tests/route.gd`. The scripts skip human reading time and camera travel. They measure selected strategies, not an optimal solution or a promised human completion time. The next useful human observations are whether the player can predict the effect of reconnecting a heavy load and whether a planned purchase feels safe to leave unattended.
