# Safari Zone

Buy a Safari Zone ticket in the Shop, then use it from the Bag. A ticket costs 250M tokens at the lowest shop difficulty.
The ticket is consumed when a starting area is chosen. An active trip can be resumed
from the Bag even when no tickets remain.

Choose a starting area from eleven regions with a representative Pokémon. The
fixed roster contains 231 Gen I–V species in regular regions and 37 in Astral Ruins.
Select an area to preview its legendary and mythical Pokémon and any other species
with a base stat total of 515 or higher.
Explore with 20 Safari Balls; using all of them finishes the trip. Each area allows ten
encounters (every wild Pokémon that appears counts, whether it is caught, flees or you
run). After an area's tenth encounter ends, a picker of every unvisited area opens by
itself and cannot be dismissed; nothing moves until Confirm, and the new area's first
Pokémon appears at once without using a ball. A trip covers three areas (30 encounters):
the tenth encounter in the third area finishes it. Running out of balls finishes the trip
first, and the keep/replace choice is made before the picker opens. The window shows
"Area n/3 · Encounter k/10", and Finish stays available. Trips saved under earlier rules
(area rules version 4 or older) restart the three-area count from their current area and
keep their balls, catches and phase.
The same species cannot appear in consecutive encounters, including after a restart.
If a wild Pokémon’s species has a graduation record, a small Poké Ball appears beside its name, after the shiny sparkle when present.

Astral Ruins can be selected on the second move, as the third and final area of the trip.
It has an original observatory backdrop. Its encounter pool consists of the remaining Gen I–V
legendary, mythical and pseudo-legendary Pokémon. Each eligible species is equally likely and
uses the standard legendary capture rate of 3 before capture modifiers.
Arceus can appear in any of its 18 supported forms.
Its encounter type and form carry over when it is brought home.

Every regular area has a type-matched legendary or mythical encounter. Each eligible legendary/mythical
species has a 3% encounter chance. Volcano's Moltres and Ho-Oh each have 3%, for a
combined 6%; areas with one legend have a combined 3%. The immediately preceding
species is excluded first, so it contributes no probability on the next encounter;
remaining legends still receive 3% each. Legendary/mythical placements are fixed:

| Area | Legendary / mythical Pokémon |
|---|---|
| Plains | Regigigas |
| Dense forest | Celebi |
| Lake | Suicune |
| Mountains | Regirock |
| Desert | Groudon |
| Volcano | Moltres, Ho-Oh |
| City outskirts | Zapdos |
| Dojo | Terrakion |
| Dark cave | Darkrai |
| Mystic cave | Lugia |
| Ice cave | Articuno |

Throw a Safari Ball, throw a rock, give bait or run. Ball/rock/bait throws follow a
parabola; ball art, particles, bounce and capture sounds use the bundled PokéRogue
assets. Existing Pokémon GIFs and static fallback bobbing remain active. Current
capture and flee probabilities and the numerical rock/bait effects are
shown in the Pokémon panel and action buttons. Rock adds 5 percentage points to
capture and 10 to flee; bait subtracts 5 from capture and 10 from flee. Both effects
stack for the current encounter and reset when it ends; probabilities stay within
0–100%. The displayed ordinary flee chance
becomes 100% before the forced fifth-turn response; a successful catch takes priority.
Running pauses exploration until Continue is pressed.

Only one Pokémon is brought home. After another successful catch, choose whether
to replace the retained individual. Finish registers the retained Pokémon as a
level-100 graduate in the capture log and Collection, then closes the window. Its
nature and six individual stat grades (1–32) are rolled on encounter and preserved
through capture, save/reload and registration. Species base stats stay fixed.
Native window close asks for confirmation before finishing a running trip.

![Safari Zone production UI rendered locally with sample data in Korean](../../assets/battle/safari-zone.png)

![First move with Astral Ruins locked, rendered from the production UI with sample data](../../assets/battle/safari-area-picker-locked.png)

![An Arceus encounter with a graduation marker, rendered from the production UI with sample data](../../assets/battle/safari-arceus-encounter.png)

This is a new screen; no previous Safari screen existed in a released build.
See `Sources/PokeTokenBar/Resources/BattleText/safari-assets-notice.txt` and the
existing PokéRogue asset notices for capture rules, source revisions and artwork
attribution. Capture-result RNG and visual animation RNG remain separate.

After a new wild Pokémon appears, Ball/Rock/Bait/Run ignore clicks for 0.5s: the automatic advance
replaces the Next button in the same spot, and a click meant for Next must not throw anything.
