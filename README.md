# VanaDice

A compact Corsair HUD for Ashita v4. See your Phantom Roll total, lucky and unlucky numbers, and every possible Double-Up outcome before you roll again.

## Install

Extract the ZIP into your game folder so the entry point is `addons/vanadice/vanadice.lua`. If installing from source, copy the five Lua files from the repository root into that folder.

1. Load with `/addon load vanadice`.
2. Type `/vd preview` to position the HUD without using a job ability. Drag the panel, then lock it for click-through.
3. Open **Rolls** and select a roll. Try a few sample totals and toggle **Snake Eye**. Close settings to exit preview. A real roll also ends preview.
4. Optionally add `/addon load vanadice` to your Ashita startup script.

VanaDice uses Ashita's bundled Lua libraries. Settings are saved per character. No external service, plugin or companion is required.

## Reading the HUD

The badge on the left shows the current total. The timer counts down from your initial roll, with up to 45 seconds to Double-Up. The sequence shows each observed die, so a 3 followed by totals of 4 and 7 reads `3 + 1 + 3`.

Each tile shows a possible next die above the resulting total. Green `*` marks lucky, amber `!` marks unlucky, violet **XI** means eleven, and red **BUST** means over eleven. The bar and percentages summarize the next roll only. For example, at **Chaos Roll 7** the six outcomes are:

| Next die | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Total | 8! | 9 | 10 | XI | Bust | Bust |

Four sides are safe (66.7%) and two bust (33.3%), assuming a fair die. **Safe means 11 or less.** An unlucky 8 can still give you a weaker buff. On Horizon a lucky roll is second only to XI, so the HUD calls out whether a single Double-Up can improve it. VanaDice does not estimate exact buff strength or a general improvement probability.

- **HorizonXI** is the default. The reference lists the 18 rolls by Horizon level. Snake Eye shows a single +1 outcome. Matching party jobs grant no bonus on Horizon.
- **Retail** adds 13 rolls. An optional indicator checks the matching main job in your six-person party where applicable. It reports presence only. When Snake Eye merits can produce XI instead of +1, both possibilities are shown without guessing your merit rate.
- **Active rolls** is optional. It keeps your observed totals visible while their buffs remain. The current roll is shown once. XI and Bust stay on screen briefly before the full forecast closes.
- VanaDice listens for your own resolved actions and reads your buff list. It never issues a game action. It cannot recover totals from before loading or confirm which party members received your roll. A Double-Up observed mid-sequence starts from that reported total with a `?` timer. Zoning clears tracking.

## Commands

Use `/vd` or `/vanadice`. Right-click the unlocked HUD to open settings.

| Command | Action |
| --- | --- |
| `/vd` or `/vd settings` | Toggle settings, including scale, colors, history and rules |
| `/vd rolls` | Search roll names or effects, and job abbreviations in Retail mode |
| `/vd preview` | Toggle the sample HUD |
| `/vd show` / `/vd hide` | Enable or hide the live HUD |
| `/vd lock` / `/vd unlock` | Toggle click-through or allow dragging |
| `/vd resetpos` | Restore the default position |

## References

Horizon levels, lucky numbers and mechanics come from the HorizonXI wiki pages for [Phantom Roll](https://horizonffxi.wiki/Phantom_Roll), [Double-Up](https://horizonffxi.wiki/Double-Up) and [Snake Eye](https://horizonffxi.wiki/Snake_Eye). Retail references include [Phantom Roll](https://ffxi.gamerescape.com/wiki/Phantom_Roll), [Snake Eye](https://ffxi.gamerescape.com/wiki/Snake_Eye) and the [Windower job ability data](https://github.com/Windower/Resources/blob/master/resources_data/job_abilities.lua).

## Development

Run `luajit tests/run.lua` from the repository root. Tests cover roll data, forecasts, synthetic incoming actions, buff transitions and mocked Ashita rendering. Live game testing is separate. The tag workflow checks the declared version and builds a ZIP rooted at `addons/vanadice/`.

## Changelog

### v1.0.0

- Added local Phantom Roll tracking, Double-Up odds, six die outcomes, and a Snake Eye view.
- Added HorizonXI and Retail rules, a searchable reference and optional active roll totals.
- Added per-character HUD positioning, preview, scale, lock and colors.
