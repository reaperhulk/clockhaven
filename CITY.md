# Building a working city

Clockhaven grows from the winding bench. Meridian carries that motion north to a branching production line. In the wide view the silhouette should tell the player which district does what. In a close view the player should be able to trace a tooth, follow its shaft and see the work it performs.

## From the winding bench to the city

The winding idler drives either the 18-to-18 pair or the 24-to-12 pair. A bridge holds the upper output shaft while the city deck rises. The steel pinion on the deck forms at full pitch once it clears the winding idler. Until the two shafts align at 34% of the first Gearmill lift, the pinion and the central wheel hold their engagement angle. After contact, one output turn drives the 40-tooth wheel through 18/40 of a turn in the opposite direction.

Run `tests/starter.gd` to check the swept clearance of the lower pinion against both detail levels and replay the lift across a shift and reload. `tests/network.gd` checks tooth contact from the pinion through the central wheel to the three branches during operation.

## From drive to street

1. Choose the service the district provides. Give it a recognizable moving part and a useful reading. The western presses add stall torque. The eastern tables process brass. The Crown carries the large polar instrument.
2. Choose a parent, street bearing and tooth count in [north.gd](north.gd). A street runs 9.6 units from arbor to arbor. The four intermediate gears reverse the direction five times in total. Bends happen at shafts. Phase travels unwrapped until the last joint so fractional turn ratios survive a full revolution.
3. Fit a work head to the output. The wheel center lies one sum of pitch radii along the chosen bearing. Reserve the full swept diameter and the travel of the tools. [works.gd](works.gd) builds the mechanical assembly. The same specification sets the inspection readout and reflected viscous load.
4. Shape the streets around the drive. [streets.gd](streets.gd) partitions a shared coastline at the perpendicular bisectors between arbors. Each court gets recessed service channels, a structural rim and piers. The front gallery reads spring charge. The two banks carry light scales for installed capacity. Leave the gear lanes visible.
5. When a remote terminal is needed, place a second sheave and check the return lane. [tram.gd](tram.gd) uses distance along a closed cable, including the two semicircles. A carrier travels one sheave radius per radian of shaft rotation. Its trip is a visual indication of drive motion. It has no separate inventory.

## How the work reads

| Site | Tool | What to look for |
| --- | --- | --- |
| Forge, Foundry | Radial press | The rotating crank drives the slotted slide toward the cylinder bank. |
| Quarry, Kiln | Opposed press | A common slide drives both banks. The larger Quarry wheel runs slower. |
| Mint, Exchange, Harbor, Vault | Coin table | Two guided dies follow a face cam on the coin table. Each blank passes under both tools once per revolution. |
| Foundry, Exchange, Kiln, Vault | Cable terminal | The far tower turns with the near sheave. During a stall both stop. |
| Crown | Polar instrument | A 32-tooth output drives a 56-tooth table. The rings share its axis. |

## Drive routes and crossings

Four journal centers in each bridge locate both the pinions and their piers. The landing at Meridian extends to the lower quay. Beams stop short of each hub so cable carriers can clear the corner at the Exchange.

On the overview, hovering over a running workshop or terminal follows the same parent links used to compute the shaft phase. The selected route reuses the bridge meshes. Only the parapets light up, leaving the moving teeth visible.

The bridge survey casts a ray down each axle to check the street below its support. To check cable crossings, it projects the edges of each bridge into the cable plane and measures clearance from the entire swept path of the carriers. The test covers the bridges and loaded cables. Separate surveys check tooth contact and follower travel.

## Restoring a district

In Clockhaven, the first Gearmill powers the central street. The first lift in each district restores the entire surrounding street in proportion to its shaft travel. Turning the drum by hand counts, even before payment. Opening the clutch holds the color. Later lifts add machinery to the restored street. Each live lift replaces its gray preview as assembly starts.

In Northreach, unfunded parts use the baked gray model. After the first powered movement, the current stage switches to its full-size live assembly. Color fades in across every part of that assembly at once. The street follows the gear train, the workshop follows the tower, and a cable terminal follows its beacon. The fade depends on the fraction of shaft travel completed, so a stall holds the current color and loading a save restores it. Completion removes the overlay. The gear train, tower and beacon engage in separate operations.

## Die timing

Each cam has one low point per blank. The two followers sit half a turn apart. An even station count brings them down together. With an odd count, one die rises as the other lands. The table, blanks and cam share one shaft, so a stopped table holds both dies at their exact stroke positions. The counter reports blanks per minute. Each blank receives two strikes.

Each follower rides on the triangular facets of the cam. In the pointer test, rays cast onto the baked vertices measure the clearance at both tips throughout a revolution. The test also checks that each die reaches the blank surface once per station and only when centered.

## Extending the system

For a larger district, lay out the primary drive first. Keep the clearance survey local to neighboring courts as the map grows. Use the next drive to open a new neighborhood with a different type of work. The current coastline and work placements are authored. The court geometry, channels, motion, material restoration and inspections derive from that plan.

CI bakes static blocks and the sleeping model with `godot --headless --script tools/bake_dormant.gd`. Run this again after changing the layout if either generated scene exists locally. Source runs can build both in memory. The map uses simplified working gears and switches the inspected tool to its detailed casting.

Run `godot --headless -s tests/north_input.gd` for a full pointer campaign and drive survey. The survey checks tooth contact, unrelated wheel envelopes, pin travel and carrier paths through reversal and rest. It does not certify every building mesh. Use the rendered inspection captures for sight lines, overlap, lighting and overall scale.

The overview groups identical gears and cable carriers into shared draws. Each shaft retains its own transform. During construction and close inspection, individual meshes allow the renderer to cull hidden parts. Set `NORTH_SHOTS` to a capture directory in a graphical run to compare both paths at one, five and ten beacons. The test checks pixel identity, triangle counts and draw calls at the same pose.
