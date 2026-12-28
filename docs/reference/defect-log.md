---
summary: "결함 대응 프로토콜로 축적된 구체 규칙 — 한 번 겪은 부류의 실수를 다시 겪지 않기 위한 원장."
read_when:
  - 결함·회귀·공백을 고치는 중 (프로토콜 4단계의 '부류 스윕'·'영구 캡처' 근거)
  - 동시성/await·옵셔널 판정·캐시 무효화·외부 로그 포맷을 건드릴 때
  - 크기 상한이 없는 사용자 파일을 읽는 코드(사용량 로그 파서)의 메모리를 손볼 때
  - 메뉴바·플로팅 펫 등 상시 표시 애니메이션의 성능을 손볼 때
  - 스프라이트·이미지를 고정 크기 프레임에 그릴 때(비율 왜곡 부류)
  - 세이브 이전/병합·외부 파일 입력 경로를 만들 때
  - 뷰가 네트워크 연결·타이머·세션 같은 외부 자원을 @State 로 쥘 때
---

# 결함 대응 축적 규칙

## A native button inside a SwiftUI container needs `.disabled`, not only its own flag

- `SafariFinishButton` (NSViewRepresentable) set `isEnabled` from its `enabled` argument, but the
  enclosing `.disabled(false)` environment re-enabled the NSButton afterwards. Finish was clickable
  during the keep/replace choice (the store rejected it, so only an error appeared). The new Change
  area button would have set `choosingArea` with no picker shown, disabling the whole window.
- **Why tests missed it:** the earlier test checked a button inside the overlay, outside that
  container; no test read Finish's state during the replacement choice.
- Guard: Finish also uses SwiftUI `.disabled(...)`. The free travel button was removed in area rules
  version 5 (2026-12-01); `testTenthEncounterOpensAreaChoiceWithoutCancelAndMovesOnConfirm` now asserts
  Finish is disabled during the replacement choice. The next-area picker covers the window, so it
  carries its own Finish button (`safari-picker-finish`).

## A timer must not swap controls under the cursor

- After a Safari catch or flee, "Continue" (Next) and a 1.2s auto-advance both start the next
  encounter. When the timer won, the action row replaced Next in the same place; Next overlaps Rock
  and Bait, so the click meant for Next threw a Rock or Bait at the new Pokémon.
- **Why tests missed it:** they checked that the timer advances, never a click landing after the swap.
- Guard: `SafariInputGuard` ignores action clicks for 0.5s after a new wild Pokémon appears.
  `testClickAtNextAfterAutoAdvanceDoesNotThrowARock` posts real mouse events at Next's position after
  the auto-advance (fails without the guard) and checks a later click still throws.
- Sweep: other UI timers only sequence animations; none replace a clickable control.

## A learned policy needs a "cannot work" check, not only an imitation score

- The singles challenge CPU chose moves that could not help (Protect at full HP with no reason, Calm
  Mind into a resisted target, Iron Defense at +6, a fourth Spikes layer) — 490 of 5,202 moves.
  Attacks with data base power 0 (Seismic Toss, Return, Grass Knot…) scored as no damage, and state
  features were identical across candidates, so they could not separate a useful boost from a wasted one.
- **Why tests missed it:** the policy was validated only by how closely it imitated human replays and
  by rollout win rates; no test asked whether a chosen move could succeed in the visible state.
- Guard: `BattleEngine/challenge-cpu-rules.cjs` plus `tests/challenge-cpu-rules.test.cjs`, whose
  encounter sweep fails on any wasted move. Re-run the sweep after retraining or changing rosters.
- **Saved runs replay CPU decisions**: never change scoring under an existing policy revision. Keep the
  previous model bytes (`challenge-policy-v2.json`) and add a new revision; `ChallengePolicyCompatibilityTests`
  replays each preserved revision.

## A species the battle overlay adds must be swept across every stock-dex lookup

- Admitting Arceus (2026-11-18) added Fairy Arceus, a Gen VI form, to the overlay in
  `battleDex()`. Three lookups still read stock Gen V data and each rejected or mislabeled
  only that form: `validateTeam` (`species.gen > 5`), the doubles lineup model
  (`speciesProfile`), and the name aliases in the generated `catalog.json` (battle log
  showed the unknown-Pokémon label). The first tests used Fire and Normal, which exist
  in Gen V, so they passed through a different path than the Fairy trigger.
- When the overlay gains a species or form, grep `Dex.mod('gen5')`, `.gen > 5` and the
  generated BattleText resources, and test with the form that is absent from stock Gen V.
  Stock BW2 also forces a plateless Arceus to Normal through the `arceus` species
  condition, so overriding Pokedex types alone is not enough.
- Regression tests iterate all 18 forms in the engine, the doubles lineup and the
  battle-log name lookup.

## Species caches need form context in information views

- Do not resolve that context inside each move title/tooltip. The type-aware wrappers
  re-entered `formSpecies` for every row in each of four menus, aggregating and sorting
  the entire collection 864 times for 108 choices. Correctness tests used one catch
  and three moves, so they did not reveal the main-thread cost. Capture one immutable
  `PokemonDetailPresentation` per body evaluation, scope form aggregation before
  sorting, and share one move-text table across all menus. Rebuild on normal view
  invalidation so form, shiny, individual, language and loadout changes remain live.
- Arceus labels come from the bundled localized type catalog, with no form-name
  requests. Native loadout menus retain their menu object when the rendered contents
  have not changed. Regression coverage includes 1,000 collection entries, the full
  106-move BW2 fixture plus two Fairy exceptions, and menu identity checks. Copied-save
  performance measurements are opt-in and never read/write the real save directly.

- Arceus's detail picker changed its sprite while type badges and move metadata
  still read the default #493 cache. Existing form tests covered labels and assets,
  not the detail page's metadata path. Project the selected form for presentation
  without mutating the shared cache or the saved profile. All Arceus forms share
  stats, Multitype and learnsets; only Judgment's displayed type follows the form.
- Sweep both the detail page and active-companion type badges. Regression tests
  exercise the detail view's owned-form path for all 18 types, including Fairy,
  and verify ordinary move types and the shared cache remain unchanged.

A square crop for a static animation placeholder must never be smaller than the
sprite's opaque bounds. Wide static Mega sprites such as Raichu X and Y need a
rectangular crop when the source canvas is too short for a square. Fit that
result to the view using its original aspect ratio. Verify opaque pixel counts
for both forms and their shiny variants, in addition to rendering the sheet.

`CLAUDE.md` §결함 대응 프로토콜의 4단계(근본원인 → 부류 스윕 → 회귀 테스트 → 영구 캡처)를 거쳐
남은 규칙들이다. 각 항목은 실제로 확인한 결함·회귀·표시 공백에 묶여 있다.

## Login agents must follow the registered bundle

- An absolute executable path let an older copy in `/Applications` launch at login
  after a newer copy had been opened elsewhere. The older writer retained purchases but
  dropped challenge cash receipts it did not recognize. Use a bundle-relative agent and
  retire the absolute-path registration, including when the replacement needs approval.
- After the main merge, register the main app directly. Recognize both prior agent
  labels. Only keep the bundle-relative job while direct registration awaits approval,
  and defer removing any job that currently owns the process until an ordinary launch.
- Save import tests already covered receipt merging, but did not exercise normal startup
  with a valid save rewritten by the older encoder. Recover only missing receipt IDs
  from local backups before normal snapshots can rotate. Existing amounts and the rest of
  the save take precedence, and reopening must not credit the same run twice.

## Release-wide battle assertions must follow approved UI and catalog changes

- Back-sprite fixtures must use the current `back-<species>-<variant>` cache key.
  The merged sulking tests expected the older `<species>-back-<variant>` name and
  wrote their back image where the loader never reads it. Keep an explicit key
  contract assertion and construct disk fixtures through `SpriteStore.cacheKey`.

- The old height-fit test counted the new visible turn log as empty command clearance.
  Measure that panel and check the actual unoccupied gap after it. Do not remove the
  panel or increase a magic height to satisfy the old assertion.
- A legacy Fairy test cast Flower Shield with no Grass targets and Aromatic Mist with
  no ally, then required a successful animation. Supply a real Grass target for the
  successful cast; require no effect for the legitimate no-ally failure. Keep the PP
  and failure-event production rules unchanged.
- Held-item assertions still excluded the already approved Fairy Feather and counted
  100/36 items. Update the catalog assertions to 101/37 and require its presence while
  preserving the unsupported Mega-stone exclusion and all localization checks.

- Reserve the native scroller lane inside vertical panel content so it does not overlap
  controls. Declare new SwiftUI view boundaries as main-actor isolated.
- Keep challenge shiny claims with the imported Dex snapshot and cash claims in the
  account ledger. Keep direct reads of developer-only launch flags in AppEnv.

## AI context must change action differences, not just add a shared constant

- Runtime speed used species base Speed, foe survivors were hard-coded to six, and
  several context-only values (status, survivors, Trick Room) contributed the same
  additive value to every action in the linear ranker. Such terms cancel when actions
  are compared. Earlier tests checked finite vectors, legal actions and privacy, not
  effective stats, KO-count flow or state-dependent score margins.
- Preserve the original learned priors explicitly as priors. Add separately learned
  state/action interactions using owned effective Speed, BW paralysis/stages/field/item/
  ability effects, public foe speed estimates, status applicability/physical burn and
  endgame counts. Public KO totals replace the constant six. Opponent hidden stats,
  items, abilities and bench move availability remain excluded.
- New schema requires actual replay retraining; never relabel old weights as a newly
  trained model. Split by entire games, audit frozen seeds, and report lower-performing
  candidates honestly. Keep new evaluation seeds outside model selection. Synthetic
  battle results are not human or full-campaign win rates.
- Existing in-flight checkpoints must select the archived exact v1 weights AND v1
  feature/scoring implementation by the saved digest. New encounters use v2. Package
  both files, pass the requested revision through Swift/Node and reject unknown digests
  without writing the save. Replay combat logs exclude only real-time `|t:|` stamps.
- Real-engine regressions cover effective Speed, speed abilities/weather, Trick Room,
  actual knockout counts, nonconstant learned score margins and hidden-data/RNG isolation.
  Restoring stale Speed and constant-six inputs fails them. Native regressions replay
  a saved legacy encounter and compare decisions, HP, PP and combat records.

## Health queues must distinguish spread damage from drain, recoil and repeated hits

- The queue coalesced consecutive health events whenever their source slots differed.
  That condition merged defender damage with attacker drain recovery/recoil and could
  merge unrelated recovery on different battlers. Earlier mounted tests constructed
  only same-target repeats and distinct-target spread damage, without real drain or
  recoil protocol frames, so both misleading paths passed.
- Give only direct damage from one explicitly `[spread]` move a local health-group ID.
  Batch matching groups with distinct targets; recovery, recoil and residual damage
  remain sequential. Optional group IDs keep older engine events decodable.
- A real five-hit Skill Link turn previously emitted one move animation followed by
  five health-only events. Preserve the authored move, then use the original common
  normal-hit blink/sound before each subsequent strike's HP drain. Passive hit timing
  is not multiplied by move speed. Keep the native GIF mounted underneath playback.
- Real seeded singles/doubles fixtures cover both perspectives, five separate strikes,
  drain, recoil (including user KO), Protect, direct KO, spread damage, poison/burn/weather
  residuals and residual KO. Mounted queue tests assert every event starts with the prior
  checkpoint's HP, HP animation never overlaps the next action, and replacement requests
  wait for completion. Original-player tests verify the common-hit route and volume.
- Mutation check: restoring broad health batching fails eight assertions against real
  drain/recoil frames; restore the explicit-group predicate before final validation.

## Turn logs must follow the presented public frame

- The engine sends a bounded 160-line public window while the authoritative frame
  can already contain the next turn's results. Logging `battle.frame` directly would
  reveal moves and knockouts ahead of playback; replacing history on each frame
  would discard earlier turns and appending every frame would duplicate actions.
- Feed only `presentation.frame ?? frame`, retain raw public records by absolute
  `logOffset` ID, and translate when rendering. Preserve repeated identical actions
  at different IDs, reset on a new/rewound stream, and bound retained records to 1000.
  A truncated reconnect prefix is labelled as earlier records, not an invented turn.
- Regressions cover pending/finished playback, overlapping frames, same-length stream
  replacement, a sliding source window, repeated moves, bounded accumulation through
  real-sized windows, misses, statuses, abilities, perspective and every app language.
- The default collapsed panel and fixed-height expanded viewport must leave battlefield
  and commands unchanged. Capture both production modes offscreen and ensure the footer
  remains below the controls. Scroll only the log's contents.

## Battle display size must be absolute per species and form

- Active-roster fitting still rescaled every battler when an opponent switched or a
  Mega changed the largest bounds. The earlier reserve-only fix missed this: tests
  required reserves to leave scale unchanged, but explicitly accepted a different
  scale for each active scene. A front/back maximum *width* also shrank the body of
  wide Mega Raichu artwork. Compare actual front/back heights, not just atlas extents.
- Derive absolute display points from species/form height and preserve each facing's
  original aspect ratio. Apply one per-form fit across both facings, bounded to 177
  points wide and 112 high. The camera is always 1 in singles and doubles; it must
  never measure a lineup. Viewport and stage dimensions are authored constants.
- Native GIFs and original-player entry, recall, switch and Mega actors must use the
  same `battleSize` dimensions and fixed scale. Scene resolution changes identity/form
  without changing the camera. Authored temporary attack/Mega animation zoom remains.
- Regressions must change the *active opponent*, both modes, Mega forms and queued
  scenes while retaining the observed Pokemon. Also pin small-species separation,
  Mega Raichu body height and all supported forms fitting the fixed slots. The new
  active-switch regression fails against the old implementation before the fix.
- Sizing rules and reference measurements live in `battle-sprite-sizing.md`.

## Doubles command summaries must not resize on selection

- A three-line summary grew when the selected checkmark and Mega icon changed
  the first row's intrinsic height. Text-only and initial-state layout checks
  did not exercise those symbol combinations.
- Reserve a fixed three-line card height and keep full truncated text available
  through help/accessibility. Test both selected states, Mega, ally/foe/spread
  summaries in every app language. The regression failed in all eight languages
  before the height reservation was added.
- Resolve target markers from the current request's legal target locations.
  Random and scripted targets must not be presented as a guaranteed recipient;
  spread attacks include allies only when the request's scope includes them.

## Battle inspection must follow current mechanics without running an action

- Static move data described Weather Ball as Normal regardless of public weather and
  displayed resistance/immunity for typeless Struggle. The prior accuracy/target
  tests covered static metadata without these dynamic branches.
- Resolve supported type-changing move callbacks on a copy, respecting suppressed
  weather and the current ability. Never run the complete action or consume RNG to
  populate an inspector. Struggle gets an explicit typeless presentation flag.
- Regressions cover weather, Cloud Nine, Normalize, Ghost immunity, Curse targets,
  unchanged log/RNG, disabled reasons, effect expiry and own-only disclosures.
  Restoring static lookup and ordinary type matchups makes these tests fail.
- Additional native fields are optional for older frames. Preserve ongoing effects
  through HP interpolation and clear them only with the authoritative next scene.
  Switch summaries expose the owned team's HP/status/item, while opponent private
  items and volatile state stay outside public combatants.

## Shop migration arithmetic must follow validation, and debit must share the recovery commit

- Legacy challenge saves lack a points field. Deriving `completedVictories * 100`
  before validating the decoded count can overflow on an edited/malformed save.
  Validate the existing bounded run first, derive missing fields, then atomically commit.
  The same boundary caps imported max HP at the engine's supported 1...1000 before
  percentage-heal addition. Huge counts/HP are rejected with original bytes preserved.
- Publish debit and healed resource state only after one atomic run write. Regression
  forces the actual file-write failure, checks neither value changes and retries. A
  separate real zero-balance/partially-injured target tests the affordability predicate;
  removing that predicate makes the test fail even though commit validation also rejects
  a negative balance. Native cards must not misleadingly enable unaffordable purchases.
- Sweep the mandatory reward and optional shop paths: points do not claim the reward,
  no purchase is required for Next after a reward, repeat purchases are explicitly allowed,
  terminal-state retries do not mint points, and fresh runs discard the old balance.

## Team rewards need independent encounter lifetimes and a frozen replay snapshot

- A team reward is not a mutation of the collection's owned stats or an ordinary move
  boost. Multiplying imported stats would compound with stages incorrectly and could
  survive the intended expiry; setting ordinary boosts once would lose it on switching.
  Keep challenge instances separate, combine stages only during synchronous calculation,
  and expose the same combined stage view in combatant frames.
- Each instance expires on the one terminal-frame save transition. Snapshot the original
  list with the encounter for replay; nonterminal frames, reopens and reward application
  must not consume it. Persist random offers in that same victory commit, so rerendering
  cannot reroll them. Migrating a legacy pending offer must write before publishing it.
- Native trigger tests stack consecutive choices, reload mid-encounter, finish each
  encounter exactly once, replace a member, revive/cure the whole team, keep consumed
  items gone, and traverse every reward tier through the pre-Red reward. A real engine
  session verifies the serialized payload and deterministic replay. Removing duration
  decrement deliberately fails six assertions in the independent-expiry regression.
- Sweep both Next paths: the standard phase guard and test-only encounter traversal.
  The old QA reward-footer shortcut could bypass mandatory rewards. Remove it, reject
  ended/reward-state test traversal, and leave no no-reward skip: the rolled buff remains
  a valid choice even when HP/PP are full. UI-model regression verifies both paths stay
  on the reward until application, across all 26 non-final victories.
- Engine regressions compare actual damage/critical damage with normal stages, exercise
  Contrary, Simple, Unaware, real turn ordering/Trick Room, switching and Mega changes,
  and verify temporary combined boost views restore the underlying state afterward.

## Champion Close must follow the trophy presentation stage

- The Champion footer originally rendered Close unconditionally; prior screenshot tests
  waited only for the completed scene and never checked the six-member introduction.
  With the requested trophy-only close behavior, that old test path could not detect
  a premature action. Other result/reward close controls have separate lifecycle rules.
- Render the footer only when the shared celebration completion state reveals the trophy.
  The production-view regression captures the introduction and completed scene, recognizes
  the actual rendered Korean text and requires Close absent before, present with Champion
  afterward. SwiftUI's prominent button is drawn without an NSButton descendant here,
  so checking only native button subclasses would falsely report absence at both stages.
- Temporarily restoring the unconditional footer makes this same pre-trophy pixel/OCR
  regression fail. Restore the condition before the final passing suite. The native X
  handler and deferred/exactly-once shiny-reward transaction retain their existing behavior.

## Arena audit totals must track the bundled arena catalog

- Adding Red's original End biome increased the two-format/four-move/two-direction
  rendering matrix from 240 to 256 cases. All render assertions passed, but an old
  hard-coded final total still expected 240; the earlier focused arena suite omitted
  this separate visual test class. Sweep found no other fixed arena count in its tests.
- Derive the final audit count from both enum catalogs and the tested move/direction
  dimensions. Keep the actual render/occlusion assertions for every case. The full
  visual matrix reproduces the old-count failure and must pass before committing.

## Cross-file champion rewards require an atomic collection receipt

- A clear is stored separately from the collection. Saving only a run-level “claimed” flag
  after making a Pokémon shiny leaves a reachable crash window: on restart, another recipient
  could be chosen. Happy-path persistence tests do not exercise that interruption.
- Persist recipient intent in the run first. Atomically save the shiny mutation and a run-ID
  receipt in the collection; acknowledge the run last. Recovery finishes the original receipt,
  and collection-side retries reject another recipient. Publish state only after disk succeeds.
- Sweep: native X and bottom Close share the same offer handler; deferred offers survive
  reopening; new runs cannot overwrite them. Released/already-shiny individuals are excluded,
  while stored legacy graduates and non-team graduates remain eligible. Tests interrupt the
  two-file transaction and force a real collection-write failure, then reopen/retry.
- QA and the production app can run concurrently. Reading the real collection into a second
  writable store risks stale-process overwrite. The marked challenge test app now snapshots
  once to its own collection path and preserves that snapshot across launches. A regression
  verifies both source isolation and repeated-launch preservation.

## Terminal battle frames may contain no new effect events

- The test opponent-surrender command really ends the engine and saves the reward phase,
  but adds no move/HP animation. The shared effects view previously completed only after
  draining new events; unchanged event arrays left the challenge on the ended battlefield.
  Existing tests manually called presentation completion, masking the production trigger.
  Disabling the decision-token idle completion reproduced the stuck `battle` screen in
  the new production-window regression; the fix makes that same test pass.
- Pass the authoritative decision token to the effects layer. After event ingestion has
  yielded, settle an empty idle queue too; never skip a pending move/damage/entry queue.
  The production-window regression waits for the opening to finish, sends a real instant
  victory, verifies the unchanged event list and reaches the reward footer without any
  test-supplied presentation completion. Ordinary final-knockout rendering is retained.
- Champion awards persist exact individual IDs, not species, and atomically commit the
  collection before publishing badges. Reopening a cleared run retries missing awards
  idempotently; retired/replaced and other same-species individuals do not gain trophies.

## Entry transitions must not hide uninvolved native Pokémon

- The shared battle view hid every native sprite whenever WebKit was playing. That
  contract suits moves which animate both actors, but a trainer handoff splits the
  two opening entries and leaves the first Pokémon stationary during the second ball
  flight. Existing entry tests checked queue completion, timing and GIF advancement,
  not the native visibility of a nonparticipating actor; the blank handoff escaped.
- Entry playback now hides only its incoming/recalling positions. Other Pokémon keep
  their native GIF and floating animation continuously. Their duplicate WebKit actors
  are invisible for entry events; moves and Mega effects retain full-actor rendering.
  Restoring the old global mask made that regression fail throughout the ball flight.
  A real renderer test samples the opponent's entire entry and checks both native
  visibility and duplicate WebKit visibility. The same path handles peer openings,
  forced replacement, voluntary switches and simultaneous doubles entries.
- Extreme physical heights formerly scaled down every other member through a shared
  camera, including large unused forms. Smoothly compress only extents above 140;
  retain ordinary species' height-based proportions, shared camera and ground anchoring.
  A Charizard/Pikachu/Wailord/Rayquaza regression checks readable Charizard size, size
  ordering and viewport bounds. Do not replace height scaling with equal-sized squares.
- Normal Charizard previously used the BW PokéAPI GIF provider; Mega-only original-asset
  tests did not cover it. Its four original PokéRogue variants are now pinned, reconstructed
  at authored 10 FPS and provenance-keyed so old cached BW GIFs cannot mask an update.

## Challenge reward UI must resume from disk without a live battle frame

- A victory is already atomically recorded before the reward screen opens. Reopening that
  screen creates a new session with no frame; requiring `frame.ended == true` blocks every
  reward after restart even though the storage-only reward tests pass. Accept the saved
  reward phase with no frame, while still rejecting an unfinished presented battle.
  The real-engine victory/reopen/replacement regression exercises this exact branch.
- Replacement builds only the incoming owned individual. Rebuilding the other five from
  collection profiles would break frozen run stats, learned Sketch moves or availability.
  The regression's provider deliberately rejects requests for every existing member;
  the ordinary six-member registration contract is separately tested.
- Shared battle labels must not assume peer singles uses three in every mode. The challenge
  window's offscreen render exposed the inherited three-member label; it now has an
  explicit localized six-member label while preserving the peer label.

## Persistent battle resources must use simulator identities and original PP slots

- A copied `baseMoveSlots` object list stopped tracking `moveSlots` PP. Previous tests
  checked displayed PP and transforms separately, not switching or cross-battle export.
  New spent-PP/export/switch tests failed before replacing object clones with Showdown's
  normal shallow array copy (shared slot objects). Transform still replaces current
  slots and therefore exports the original slots, not copied opponent PP.
- Team order changes when combatants switch or dead leads are skipped. Carry state and
  reward targeting use stable individual IDs, and exports retain registration order.
  Real engine win/reward/next-encounter tests exposed positional assumptions that pure
  storage fixtures missed. Keep those end-to-end tests as well as storage tests.
- Sketch changes base move slots permanently within a run. Keep both the latest run
  team and the encounter's original team: replaying old commands with the newly learned
  move would fail PP validation or execute a different move. Real Sketch/resume tests
  retain the learned slot while leaving the collection untouched.
- Restore resources before switch-in events, retain zero HP, validate PP against base
  limits, reset encounter-only conditions and recalculate Mega eligibility from the
  carried item. Save an input intent before submission, then atomically acknowledge
  resources and the command; model/engine/catalog versions must match silent replay.

## Hosting-controller minimum sizes can change after the frame already matches

- With the current native hosting runtime, a reused preparing battle window received a
  zero minimum size although its frame width already matched. Waiting only for the
  frame produced a false readiness signal; waiting for both then reproduced a persistent
  reset. Keep the width contract at the NSWindow minimum-size accessor boundary while allowing height
  measurements to change. Switching modes updates that boundary explicitly.
- The existing singles/doubles/singles reuse test now also injects the same zero-size
  reset, then checks the preserved 660/680 minimum width. Do not remove an assertion or
  weaken the sizing contract to hide a framework-driven reset.

## Ground contact shares one baseline across native GIFs and original effects

- The earlier five-point hover and team-wide oval width implemented the previous
  presentation rule. They made small Pokémon appear detached from an oversized
  platform. Grounded placement now puts the cropped animation's lowest pose at
  the oval centre; original moves, entries, outgoing actors and Mega transitions
  consume the same `footInset`, so switching renderers does not move the baseline.
- Keep the team-wide camera and physical-height size ratios, but size each ground
  footprint to that Pokémon's facing/scale. Centre variable-height ovals on the
  shared baseline. Brown gradients and a black contact shade replace the green
  platform and white ring. Preserve duration-weighted stance centring and GIF crop
  unions rather than anchoring each frame and cancelling the original motion.
- Native raster tests now assert ground contact despite transparent padding and
  asymmetric tails. Small/large footprints are compared in both formats; original
  move/entry tests retain the shared physical scale and actor placement contract.

## Stage-changing abilities may apply correctly without naming their cause

- Showdown's Contrary and Simple modify `ChangeBoost` silently. Close Combat on Mega
  Staraptor correctly raised Defense/Sp. Def, but its plain `-boost` lines carried no
  ability source. The native notice extractor intentionally requires an ability cause,
  so the change appeared in the stage panel without a temporary ability notice.
- The previous full-ability initialization sweep covered availability, not each
  handler's emitted protocol. Explicit-trigger tests for Intimidate/Moxie did not cover
  silent stage modifiers. Sweep supported Gen I–V species and permitted Mega forms:
  Contrary and Simple are the only supported `onChangeBoost` abilities.
- In the isolated battle dex, delegate to the original handler unchanged and annotate
  its actual emitted stage line with the ability cause at `AfterEachBoost`. This keeps
  log/scene IDs unchanged. Suppressed handlers do not run; caps and Mist/TryBoost blocks
  never reach this hook and therefore produce no false stat-change notice.
  No simulator arithmetic, RNG, turn order or shared Showdown dependency is changed.
- Actual single/double Mega Staraptor Close Combat, reversed increases/opposing drops,
  Simple's doubled changes, stage limits, switch reset, Mist and Gastro Acid suppression
  are regression cases. Pre-fix tests failed on public attribution while arithmetic
  passed. Native engine frames verify stages and localized presentation in all eight
  languages from both perspectives. Preserve both engine and presentation tests.

## New moves must be exercised through their actual emitted protocol

- Adding original timelines and a move allowlist did not make Fairy Lock a global
  field animation: unlike Misty Terrain, Showdown emits `-fieldactivate` for it.
  The old field translator handled only `-fieldstart`. Static timeline audits
  cannot catch protocol-to-presentation omissions, and prior field tests used
  weather/Trick Room fixtures instead of the new move's emitted log.
- Sweep field effect dispatch, localized log text, and temporary-notice filters
  together. Accept `-fieldactivate` only through the existing recognized field-ID
  gate. Preserve one animation by replacing its preceding move event.
- Real native single/double executions for all fourteen Fairy moves verify
  localized notices, original timeline lookup, charging, and global field dispatch.
  The missing Fairy Lock branch caused four assertions to fail (phase and global
  scope in both modes) before the fix. Keep this actual-protocol regression test.

## Physical sizes and transformations need semantic data, not only image swaps

- Battle sprites used original atlas bounds, while collection species information
  displayed PokéAPI decimetres. Earlier tests protected atlas pixel ratios, not
  physical size ordering. Use a separate offline PokéAPI height catalog covering
  all 649 species and 64 permitted Mega forms. Compress height to a common display
  extent, preserve atlas/facing proportions, and use the same extent for native
  GIFs, source-player atlases, entries and moves. Keep one roster/form camera.
- Mega logs previously used generic text transitions. Adding animation only at
  `-mega` is insufficient: the real engine first captures `detailschange` with the
  new form. Applying that precursor changes the native sprite and previous-actor
  snapshot before transformation starts. Defer only adjacent same-individual
  detailschange/-mega pairs; unrelated form changes keep their normal processing.
- Real engine tests assert deferred IDs, the dedicated Mega phase and localized
  messages in both formats. The native queue includes the precursor and requires
  old/new sprite transition, continued GIF cadence and next-scene waiting.
  Disabling precursor deferral produced 32 real-engine assertion failures; restored
  before the final passing run. Source-region inspection confirms the deferral
  insertion, physical extent calculation, previous-state Mega path and guarded
  reveal execute. Original
  particle/audio references, bounded sound cache, effects volume, layer separation
  and transparent cleanup remain part of the shared original-player contract.

## Every distributable ZIP must carry its own release notes

- Local Desktop archives were created by one-off ditto commands, and public
  release.sh only supplied notes to GitHub. Neither path put change history in the
  downloadable ZIP. After files were renamed or overwritten, exact per-build
  provenance could not be recovered from the app version or commit date alone.
- Route both local ZIPs and release.sh through package-zip.py. Require completed
  notes in the requested date/sequence/bullet format, include UTF-8 Release Notes.txt
  beside the unmodified signed app, store package metadata separately in Release
  Metadata.json, verify CRC and executable
  bytes, and atomically refuse existing output paths.
- User policy updated 2026-10-27: include the existing release history in each ZIP,
  but append entries and advance release numbers only when explicitly instructed.
  Packaging, building, committing/pushing or requesting note inclusion alone does
  not authorize history updates; package metadata remains separate from that history.
- Tests cover missing/empty notes, invalid dates, empty entries, repeated sequence numbers, Unicode notes in a real archive,
  unchanged app bytes/permissions, refused overwrites, invalid output locations,
  archiver failure cleanup and the public-release integration. Historical notes
  must distinguish delivery evidence from inferred build dates and missing binaries.
- The 3.3.2 entry exposed a test that expected the previous release date
  to remain first. Derive the expected newest date, numeric release number, and
  changes independently from `history.json`. This checks that a new entry
  appears at the top without requiring a test edit for each release.

## A fixed outer frame does not contain a larger battlefield's drawing

- The battlefield clipped its natural-size contents before an outer 310/260-point
  frame was applied. With Mega forms included in the shared camera, two native
  battler rows plus padding exceeded that frame. SwiftUI centered the larger child,
  letting the arena cover the header and the move-command title above and below it.
- Earlier layout tests only compared the command block, footer and total window
  height; those reported frames stayed valid while the battlefield itself overflowed.
  Large regular forms and held-item/status HUDs belong to the same class of trigger.
- Let native battler rows determine the battlefield's intrinsic height, apply only
  the minimum height before the original-player layers, then clip that final viewport.
  The existing window fitter measures the resulting content; keep widths unchanged.
- Measure header, arena, native battlers, roster and command title in one coordinate
  space. Assert containment and ordering for singles/doubles with the registered
  roster's Mega sizing forms, alongside existing exact footer-clearance checks.

## Sprite provider and atlas identity must be verified beyond “is an image”

- Mega sprites were downloaded from PokéAPI's Showdown GIF/static endpoints, so the
  image was valid but did not match the requested PokéRogue design. Earlier tests
  verified decoding/form availability and never asserted the provider or source pixels.
- Import every Mega from pinned PokéRogue source PNG/JSON, preserving front/rear and
  standard shiny identity. Some shiny atlases have a different layout/frame count;
  using normal-color JSON can fail cropping or silently sample the wrong frame.
  Support both TexturePacker `textures` and Aseprite top-level `frames` metadata.
- Validate all 256 variants' provider, source hashes, facing/color paths, frame counts
  and original cadence. Keep a native animated + static original-player integration test.
- Form-only cache keys also retain earlier providers' decoded GIFs and static files.
  Include the Mega artwork hash in native cache keys; leave ordinary GIF keys unchanged.
  Regression tests seed the actual legacy disk paths and require both cached frame
  and static image lookups to ignore them before fetching the new original resource.

## Native item rows must constrain text vertically, not return a bare label

- The held-item table returned an `NSTextField` as its entire row view. Its intrinsic
  text height did not center the glyphs in the 29-point row, leaving names at the top.
  Selection/localization tests checked values only and missed the actual row geometry.
- Use an `NSTableCellView` with its text field constrained to the vertical center and
  padded horizontally. Sweep native table row providers; the held-item picker is the
  only custom provider. Test the production provider at both 29- and 35-point heights
  and assert the text frame's center and containment, not just the displayed string.

## Mega evolution must preserve the owned HP scale as well as non-HP stats

- The original owned-stat adapter only overrode `spreadModify`. Mega evolution also
  calls `Pokemon.updateMaxHp` through `formeChange`, which directly uses `statModify`;
  a custom 500-HP Charizard silently became a 153-HP Mega. Earlier base-species tests
  never reached this transformation-specific path, so preserving `spreadModify`
  alone falsely appeared sufficient.
- Keep the separate Mega dex, add the calculated non-HP delta to the actual owned
  stats and skip max-HP recalculation only for owned Mega forms. Do not heal, rescale
  damage, clear stages, or globally alter ordinary transformations/species data.
- Sweep all 64 allowed stones in both formats with custom 500 HP/current 350 HP and
  custom non-HP stats. Check the first captured Mega scene, not only a final frame
  after weather/residuals. Verify saved stats through the native process bridge.
- In an isolated engine copy, disable the Mega HP guard: the sweep fails for every
  stone. Keep the mutation outside the working source. Static-only Mega art also
  needs a terminal GIF-unavailable branch; otherwise the original player's recovery
  await never finishes. Native real-player tests cover both GIF and static Mega forms.

## Weather HP loss needs an explicit awaited hit presentation

- Weather residuals previously shared the generic health event. Tests proved that HP
  changed and notices were hidden, but never required a hit animation/audio, so the
  presentation gap remained. Sweep all residual causes: BW2 damaging weather is
  Sandstorm/Hail; poison/burn retain their status animation and Fire Pledge stays a
  separate field residual. Do not infer damage from active weather or animate immune
  or weather-suppressed battlers.
- Build a weather-hit event only from the engine's actual weather damage scene, with
  its affected side/slot. Await the normal-hit blink and original se/hit.wav before
  the existing smooth HP drain; the queue then advances. Share effects volume and
  keep the background surface silent. No transient weather damage notice is added.
- Pinned PokéRogue deliberately skips blink/audio for INDIRECT weather damage. This
  user-requested adaptation reuses its normal-hit sound and 100ms blink cadence, not
  an assertion that original weather damage already behaves this way. Preserve source
  references/hashes and the original audio bytes.
- Real engine regressions cover both formats, perspectives, slots, immune leads and
  Cloud Nine. Offscreen native tests verify foreground-only audio, live volume/mute,
  blink cadence, GIF progression and hit -> interpolated HP -> next-scene ordering.
  Disable the initial blink in an isolated module copy: the cadence regression fails.
  Region inspection confirms both weather/type/slot branches and weather event routing;
  malformed engine-token fallbacks remain unhit because the engine produces valid slots.
  Wait for the WebAudio render quantum before reading gain values in volume assertions;
  sound-event diagnostics record the requested weather gain rather than a stale AudioParam.

## HP changes must be awaited presentation, not immediate frame replacement

- HP HUDs rendered the captured integer directly. The queue delayed a damage scene with
  a generic text transition, then applied its final HP at once. Earlier timing tests only
  checked that damage followed a move, not that intermediate HP existed or that the next
  move waited for the gauge. Damage notices also exposed the captured remaining HP.
- Remove ordinary damage notices; status/ability causes retain localized text without HP
  amounts. Explicitly preserve critical/type-effectiveness notices. Route health scenes
  through an awaited 0.4–0.8s, 30fps presentation interpolation shared by HUD numbers/bars
  and auxiliary panels. The engine frame and legal commands remain authoritative/separate.
- Snapshot individual IDs and max HP: do not tween across switches, bench HP changes or
  a different max-HP scale. Keep faint/status/identity transitions pending until the last
  tick. Reset/cancel cannot resurrect an old frame. Consecutive different-target health
  scenes share one drain; repeated hits on the same target remain separate. Finish every
  grouped notice, not just the first one.
- Offscreen queue tests sample intermediate health, assert the next move has not started,
  then verify it starts with final HP. Cover simultaneous spread targets versus repeated
  hits, healing/faint, replacement/max-HP changes, reset/cancel and translated status,
  ability, critical and effectiveness notices. Existing real engine scene/status tests
  remain relevant for post-effect ordering.
- Mutate the positive-duration guard into immediate application: the interpolation test
  fails three assertions (no intermediate damage/healing and no drain duration). Restore
  the guard before final validation. Inspect region coverage for the animation loop,
  cancellation/reset and different-target batching branches.

## Entry audio must include the incoming species cry and retain its lifetime

- The adapted entry sequence imported ball/shiny sounds only. The native move facade's
  `cry()` is intentionally a no-op, so copying the summon motion did not copy SummonPhase's
  explicit post-growth cry. Previous entry tests checked release sounds, motion and GIF
  cadence without asserting a species-specific cry, allowing this audio gap to remain.
- Sweep own/foe opening, voluntary switch, forced replacement and paired entries through
  the shared entry player. Bundle all 649 BW2 species plus six distinct-form cries with
  pinned hashes/provenance. Pass visible species/form and HP ratio, resolve the original
  form suffix rules, and play once after growth. HP <=25% uses rate 0.85. Recall itself
  does not cry; only incoming entry sources load/play cries. Background surfaces stay silent.
- Share the effects manager volume (including live changes/mute), bound the shared audio
  cache and keep decoded cry length in entry/reduced-motion completion. Do not alter BGM,
  ball speed, GIF/floating or simulator mechanics. Mark native playback inactive immediately
  before clearing the finished surface; otherwise observers can see an empty JS entry list
  while `isPlaying` still reports true across the finish evaluation await.
- Node tests cover every species/form mapping, HP threshold, once-only post-growth timing,
  long cry tails and recall separation. Native offscreen WebAudio covers both sides,
  actual distinct outgoing IDs for switches, original audio decoding, form cries, rate,
  volume/mute and silent background ownership. Use tolerance for AudioParam Float32 values
  and allow an audio quantum after setting volume before reading it back.
- Disable the cry trigger deliberately: the timing regression fails (0 cries versus 1).
  Restore it: five Node source/dependency/cry tests and four native cry/entry regressions
  pass. Region coverage inspects native species/form/HP payloads and completion state;
  the existing entry regression also verifies GIF cadence and serialized scene commits.

## Status activations need original common animations, not only notices

- The presentation queue mapped status application, blocked actions and residual damage
  to generic text transitions. The original player/catalog imported moves and weather,
  but no common status entries. Existing status tests asserted translated notices and
  engine damage, so they never exercised an original status animation or its dependencies.
- Sweep all common BW2 conditions: sleep, poison, toxic, paralysis, confusion, burn,
  frozen and attract. Import their complete pinned timelines/sounds and replay activation
  log scenes through the same serialized original player as moves. Do not synthesize
  procs from a persistent status, replay cure/flinch events, or double-play attract's
  `-activate` plus `cant` or confusion's activation plus self-damage.
- A status inflicted by an ability can also produce an ability notice. Prefer its common
  animation without losing the localized cause. Distinguish toxic residual `[from] psn`
  with the affected battler's captured status. Keep simulator mechanics authoritative;
  the renderer must not adopt PokéRogue's different damage/probability rules.
- Regression fixtures invoke real BW2 condition handlers and turns in singles/doubles,
  both perspectives and all four active slots. Offscreen production WebGL tests exercise
  all eight timelines in both formats/directions, sleep particles, poison tone on the
  affected actor only, authored audio, cleanup and original GIF cadence. Queue tests keep
  poison HP unchanged until original playback ends, then commit damage before the next scene.
- Remove the status lookup deliberately: the ability-caused status regression fails eight
  assertions across the supported languages. Restore the lookup and nine Swift status,
  field and scene-playback regressions pass; three source/hash/dependency Node tests pass.
  `llvm-cov show --show-regions` confirms activation, non-activation, both slot/side routes,
  toxic/poison/burn and ability-notice alternatives execute. Optional string-splitting
  fallbacks have no real nonempty protocol trigger; do not invent engine states for them.

## Battle matchmaking must separate requested formats before pairing

- Every battle advertised the same service without its requested format; the coordinator
  listed all available peers and the host changed the guest's mode after connecting.
  Previous fixtures only set the host's mode, so even doubles tests depended on that
  override and never tested two different requests. The direct mixed-format regression
  fails five assertions on the original code.
- Include an optional generic discovery group in Multipeer advertisements, discovered
  peers and invitation context. Battles require the exact singles/doubles group in the
  browser, selection and invitation paths. Ungrouped/unknown old battle peers cannot enter
  a requested-format queue. Ordinary trades keep legacy advertisements and raw-code contexts.
- Hello independently carries and verifies the requested mode, including manual connections.
  Lock the format once pairing begins; old mode packets cannot rewrite it. Changing format
  while searching replaces the transport, clears peers/manual state and invalidates queued
  callbacks through the existing generation token. Reconnect advertisements retain the group.
- Native delegate regressions exercise matching/mismatched metadata and invitations without
  starting network discovery. Coordinator fixtures cover both queues, stale callbacks,
  cancellation, missing/mismatched hello and matched-format locking. Existing singles/doubles
  engine, reconnect, manual TCP and trade tests remain relevant. Remove the guards and the
  six focused regressions fail 40 assertions; restore them before running the final suite.
- Wire-injection tests derive match IDs from the two hello identities, rather than relying
  on the removed host-mode proposal. Preview peers advertise their actual requested format.
- Validation: 78 non-window battle/transport/manual/trade regressions pass; the 23 native
  transport tests also pass after adding the matching-group connect branch. Region coverage
  verifies mismatch guards and matching/nil-group alternatives execute. Preview code typechecks
  without opening windows. Actual over-the-air discovery is not required by these delegate tests.

## Timed move backgrounds need their own viewport and independent fade channels

- Timed background/foreground surfaces inherited the Pokémon camera scale. Their source
  256px textures repeat every 320 source pixels, so native battle widths exposed repeated
  spotlights and changing crops as team size changed the actor camera. Existing audits
  proved command execution, layer ordering and some visible pixels, not visual framing.
- Render those surfaces with a separate centred cover matrix for the authored 320x180
  arena. Keep aspect ratio, authored scrolling, original clocks and foreground/background
  layers; leave actor/particle/GIF transforms untouched. Using an inverse actor transform
  instead introduces avoidable Float32 sampling differences at small camera scales.
- Some exported frames put a fade before background creation. Scrolling update events
  also carry a default zero opacity that overrides an independent fade-in (Thunder),
  while late scrolling fades are intentional (Psychic/Psybeam). Execute creation first
  within the same frame and separate movement-only defaults from explicit/final fades.
  Alpha-only fades retain the current scroll position rather than sliding back to origin.
- Audit all 106 timed-background timelines at singles 660x310/doubles 680x260, both sides,
  and two actual Pokémon camera scales. Compare rendered pixels (allowing a one-pixel
  nearest-neighbour edge), including late-created backgrounds. Representative scrolling
  moves must show multiple fade-in/out steps, retain opacity and clear all rendered pixels.
  Run borderless windows at (-10000,-10000) and assert no physical screen intersects them.
- Surf/Muddy Water/Sludge Wave omit coordinates in opacity-only events and opacity in
  movement-only events. Preserve that optional-field contract rather than converting
  undefined values to positions/zero alpha. The layer regression caught NaN geometry
  in the initial adapter; the complete audit now rejects non-finite sprite coordinates
  even for surfaces intentionally hidden on the background WebView.
- Keep upstream timeline/runtime bytes and source hashes unchanged; the adaptation lives
  only in the host. Preserve it in the asset-import notice so regeneration retains context.
  Disabling both host corrections fails the rendered-pixel and fade regressions; the old
  path renders Thunder/Confusion with peak opacity 0. Restoring the adapter passes both.
  Seventeen related native regressions pass, followed by the actual-size background audit.

## Playback-rate sampling must exclude the completed renderer's reset clock

- The native WebKit playback test could enter `inspect()` while `isPlaying` was true,
  then receive its response after `ptbFinish()` cleared tracks and reset the clock to 0.
  Treating that terminal snapshot as the final rate sample produced a negative rate
  despite successful original-speed playback. Earlier runs missed this scheduling race.
- Keep terminal snapshots for cleanup assertions, but calculate rate only from active,
  unfinished tracks. The real native playback regression still checks the 1x clock,
  actor motion, backgrounds, spread targets and cleanup. A repository sweep found no
  other first/last playback-rate sampler using the reset clock.
- During the same gate run, a stalled host WebAudio clock also delayed gain updates;
  an independent AudioContext diagnostic confirmed the stalled clock and subsequent
  recovery. Keep actual gain/audio assertions intact and prevent sleep during UI gates.

## Species size must survive both native GIF and original-player rendering

- Cropping every GIF then fitting every species into the same square erased PokéRogue's
  relative sprite sizes. Existing GIF tests covered cadence, stance and bounds, but used
  one species, so they could not detect normalization across different species.
- Use pinned species/form/front/back atlas bounds with a shared camera for both teams.
  Pass the same scale through native stages, move actors and recalled/replacement actors.
  Keep the full-animation crop and delay sequence; fit artwork without stretching it.
- A new native-player size regression exposed NSImage.lockFocus's Retina backing: PNG
  pixels were twice the logical width/height. The old 64px atlas loader masked this by
  resampling every image back to 64px. Variable atlas cells reveal the incorrect 2x size.
  Rasterize into explicit 1px NSBitmapImageRep buffers and retain physical atlas dimensions.
  Tests assert 47px Pikachu / 88px Wailord heights, common scale, distinct species sizes
  during both original moves and entries, all supported forms, and continued GIF playback.
  The initial doubled-raster implementation fails eight native-player size assertions.
  Native rendered-pixel tests additionally require species-dependent body height and the
  unchanged foot inset above the shadow; a fixed-size native stage cannot pass them.
  Validation: 19 integration regressions plus the native geometry regression pass; region
  inspection confirms both camera modes and native/atlas sizing paths execute. Allocation
  failure and unsupported-species fallback branches remain defensive, not user-reachable tests.

## Shiny entry must preserve the actor flag and wait for the original sparkle

- Entry presentation previously carried no shiny flag into the original actor adapter;
  normal-only entry tests could not exercise shiny sound/animation or its longer tail.
- Carry public shininess with each actor, import the pinned standard shiny atlas and
  sparkle.wav, and append the authored 35 frames at 32fps after summon settles. Await
  the full 1093.75ms animation rather than cutting it at the source phase's 1000ms wait.
- Share sound ownership by sound key/time, not the first double slot: a normal first
  slot must not suppress a shiny second slot. Coincident identical sounds play once.
- Native regressions cover normal/shiny, each double slot, two shiny entrants, background
  silence, live FX volume, GIF progression and queue commits after the sparkle. Removing
  the extra duration fails 12 assertions; restoring it passes the five entry/cancel tests.

## Ball entry must finish before revealing the new state or advancing actions

- Public switch/drag events previously received a generic 450/750ms transition hold,
  instantly swapping sprites. Technical entry assets live outside move JSON timelines,
  so importing/testing move animations could never cover ball throws or recall.
- Route authoritative switch/drag slots to a separate entry event. Preserve perspective,
  double slots and original balls/particles/pb_rel audio. Illusion `replace` is a disguise
  update, not another ball throw. Only living, different outgoing actors receive recall;
  fainted replacements and initial sends enter without recall. Preserve GIF progression.
- Await the original entry's completion; commit its immutable scene while the original
  surface is still visible, then restore native GIFs and advance the queue. Track the
  last presented scene so a hazard KO cannot incorrectly recall a still-alive stale actor.
  Opening sends hide not-yet-summoned actors and defer partial starting rosters. Bound
  this opening behavior to the initial batch IDs so appended real turns still replay HP.
- Phaser's multi-atlas loader stalled in the embedded player, while previous asset tests
  only loaded individual sheets. Register the untouched original atlas JSON/images directly
  with the existing texture manager and decode the original sound into the same sound cache.
  Mounted WebGL regressions must load both real atlases, emit particles and audible events,
  test the final 1ms completion boundary and verify normal cleanup on both surfaces.
- A mounted production queue regression requires one scene commit, original visible-frame
  handoff, continuing GIF frames and a delayed following event in singles and doubles.
  Removing the original settle pause must fail both the clock and queue-order regressions.
  Real engine frames cover both perspectives' initial and fainted replacement slots.
- Appearance runs at the requested 1.25x (1520ms including settle), independently of
  the original recall clock. Adjacent same-side entries in doubles share one playback;
  never group across an intervening action or opposing side. Advance every track before
  testing collective completion (avoid short-circuit `every` that skips later actors).
  The mounted doubles regression requires both tracks at the same clock, one commit per
  source scene, and completion within one pair's duration rather than two sequential runs.
  Replacing full-track advancement with short-circuit `every` fails 114 assertions;
  restoring it passes the four native entry/cancellation tests. Region coverage confirms
  the pair-consumption body and both single/pair source payload branches execute.

## Global battle effects must use arena coordinates and both active sides

- Original SCREEN-focus particles retained fixed 320×180 source coordinates under a
  Pokémon-size scale. On the wider native battlefield rain/hail covered mainly the own
  side. Global USER-focus field particles inherited the move caster, so Gravity and
  Mud/Water Sport only animated that Pokémon. Earlier tests proved source commands ran,
  but never asserted their reach across both teams.
- Map SCREEN-focus graphic positions and scales from the original arena to the current
  viewport in the host subclass, without editing pinned timelines/runtime or actor motion.
  Run USER-focused global field graphics once per active battler, sharing the original
  background and audible sound owner. Keep side conditions and ordinary USER moves local.
  Sweep all SCREEN graphics and global fields, including doubles, while retaining layer order,
  original timing, GIFs and cleanup. Use the same mode-specific preferred/minimum width (660 singles, 680 doubles).
- Mounted native-player regression samples actual rain/hail particle positions in both outer
  quarters and requires all four active actors for Gravity/Mud Sport/Water Sport. Removing
  viewport mapping and global actor routing must fail the corresponding assertions. Engine
  fixtures distinguish global/side conditions; real singles/doubles windows verify mode-specific
  layout and command height. No new Swift conditional branch was introduced in the player.
- The app retains its battle window across matches. Refresh its preferred/minimum width when
  its mode changes, including doubles back to singles; merely lowering minSize does not shrink
  an existing window. A real connected pair reuses the same controller through singles → doubles
  → singles and verifies both widths. Initial-window tests alone miss this reuse path.

## Battle audio controls must open inside the battle window

- The toolbar volume popover used SwiftUI's default macOS edge and opened above its
  button, outside the battle content. Accessibility still exposed both sliders, so settings
  persistence and audio-player tests passed without checking where users see the controls.
- Explicitly use the macOS bottom presentation edge, keeping both labels, percentages and
  sliders below the toolbar. Give the shared button both localized audio labels. Sweep the
  other two popovers: move descriptions and keychain help are not battle-toolbar controls.
- A mounted production-control test clicks the actual button and requires a full-height popup
  below its anchor. Restoring the default edge fails that geometry assertion. Separate settings
  and original-player tests cover persistence, independent channels and live sound volume.

## Weather/field presentation must follow authoritative scenes, not selected moves

- Move-only imports omitted common weather timelines. Field state existed in engine scenes
  and the auxiliary panel, but no corresponding original common animation played. Import pinned
  SUNNY/RAIN/SANDSTORM/HAIL timelines into a separate fieldEntries manifest, preserving all
  existing move entries, upstream bytes, licenses and source hashes. The pilot covered rain and
  Trick Room in real-engine frames and the mounted original player before expansion.
- Replay original weather visuals at start and upkeep; let the engine determine weather damage,
  duration and suppression. Suppression does not erase the weather itself. Ending weather/fields
  gets a localized transition notice and normal cleanup. BW2 has no later-generation terrain
  moves; do not enable those mechanics to obtain a visual. Field conditions without a dedicated
  common animation reuse their existing original move timeline at the field-start scene, removing
  only that same move's earlier visual to prevent double playback. Mud/Water Sport use -start,
  screens/hazards use -sidestart, rooms/gravity use -fieldstart.
- Ability weather must win routing over ability-only notices at the same log ID. Initial window
  cursors must permit field events, otherwise opening Drizzle/Drought silently disappears. Include
  these in timer allowance and retain the same ordered HP/state queue and native GIF lifecycle.
  Real-engine fixtures cover all four weathers, fifteen fields and four entry weather abilities;
  native WebGL audits exercise all original move/common tracks in both directions. Mutations
  removing move deduplication and opening-weather replay must fail separate regressions.

## Original move audio needs a single audible owner and independent volume

- The original timed sound events and assets were already imported, but every adapter owner
  explicitly muted them. Rendering tests ran without audible playback, so they could not
  prove WebAudio output or detect duplicated spread-move audio. Keep authored sound volume,
  pitch and clock unchanged; only the first foreground target is audible. Other tracks retain
  silent sound durations so their source animation timing stays identical.
- Store effects volume separately from music, including zero; apply it to the foreground
  sound manager immediately and before each move. The production volume popover exposes both
  sliders. Respect the existing audio-disabled test/window configuration. Verify actual audio
  using both WebViews mounted in a real window: an unattached WebView cannot establish the same
  WebAudio lifecycle. Assert its context runs, both-target sound events occur only once, live
  mute changes the manager, and a new settings instance restores the effects level independently.
- Stopping Phaser sounds does not destroy instances created by play(); interrupted sounds
  never emit COMPLETE. The cleanup regression failed six assertions with stopAll alone.
  Remove all sound instances when finishing/cancelling while retaining decoded cache entries.
  Removing the first-target restriction must also fail the mounted regression. Preserve
  original upstream hashes and licenses; host changes do not rewrite the authored player.

## Transient battle notices must include status outcomes and remain bounded

- The engine already captured public cant/status/damage scenes, but presentation only announced
  moves, switches and abilities. Cant had no localized description, so even its existing
  transition produced no visible text. A single optional announcement was also overwritten
  by each subsequent scene. Earlier tests exercised move/ability notices, not flinch or
  non-ability residual HP changes. Sweep the captured protocol kinds and retain sequential
  scene application while announcing cant, damage/healing, status/cures and activations.
- Translate inability reasons and residual causes using the configured language. Confusion
  as a condition must read as the status rather than the identically named attacking move.
  Keep a bounded chronological notice queue, pin the active event until it finishes, then
  independently expire it after a brief readable interval. Append new notices beneath older
  ones. A height-fitting stack drops the oldest visible rows on smaller fields, truncates
  long copy, and clips to the existing battlefield without affecting command layout.
- Real-engine public frames cover flinch, sleep, poison, burn and sandstorm on both sides in
  every language. Queue tests cover overlap, expiry, long animations and burst eviction;
  image tests cover long translated copy inside small/normal bounds. Removing damage from
  the presentation visibility list fails the real-engine regression (mutation restored).
  Mounted ability and scene playback regressions retain automatic dismissal and
  effect-before-HP sequencing.

## Move selection menus must expose types without hovering

- Move type metadata existed in the localized tooltip but the open loadout menu only
  displayed names. Prior menu tests checked tooltip contents and selection state, so they
  missed the visible-label gap. Format candidate labels as localized move name plus localized
  type from the shared catalog; keep the choice ID and stored moves unchanged.
- Sweep the production move-choice construction sites and verify every catalog move in every
  supported language, plus the native NSMenu item titles and existing individual-selector
  rendering. Removing the type suffix must fail the existing menu regression.

## Battle UI must pass shared UI integration guards

- Feature-specific battle tests passed while the full source guards still found six View
  declarations without explicit MainActor isolation, UI-local localization extensions and
  two scroll containers without a scroller lane. Run the repository-wide gate before committing
  a new feature: mounted battle fixtures alone do not inspect these cross-cutting contracts.
  Move existing translations into the Core localization table, explicitly isolate each View,
  and reserve the scroller lane inside each scroll container. Development comparison copy
  stays centralized as well; its existing Korean-only harness is separate from production copy.
- Adding ability/move menus also invalidated an older individual-selector rendering assertion:
  it counted every NSPopUpButton in the detail screen. Identify the individual selector through
  its numbered individual menu entries, then assert its conditional presence and item count.
  The unchanged count assertion had conflated independent controls. The original full-gate
  failures establish that the guards catch these omissions; retain the guards and exercise
  both one-individual and multiple-individual mounted branches.

## Combat announcements must follow actual execution, not selection order

- Slowing effects alone still rendered the authoritative end-of-turn frame immediately,
  so HP, switched species, stages, weather and even the result jumped ahead of playback.
  Previous mounted regressions observed notices/particles, not the combat state at effect
  boundaries. Capture immutable owner/public scenes at actual simulator protocol emissions,
  atomically selecting private split branches. Replay those scenes in the same ordered queue:
  announce/animate a move, apply its damage/status events, then proceed to the next actor.
  Switch/faint transitions get their own moment; legal replacement requests and terminal
  results become visible only after the queue drains. The battlefield and auxiliary panels
  share this presented state, while the simulator remains authoritative for priority, speed,
  Trick Room, forced replacement and victory. Keep snapshots bounded to the retained public
  log and assert encoded frames stay below the transport limit. Add presentation time to the
  decision allowance, and preserve waiting metadata while replaying (manufacturing a waiting
  label caused an extra 23-point height change during opening playback).
- Real-engine fixtures cover both perspectives and both modes; mounted SwiftUI tests inspect
  HP at each effect start, delayed switch identity and forced replacement. An actual Moxie
  knockout exercises ability-scene application and the corresponding Attack-stage change.
  A production-window
  integration traverses three KOs, replacements and the final result. Replacing historical
  engine scenes with final state fails the pre-hit regression; applying the final native frame
  early fails 14 assertions. Both mutations are restored before final verification. Reopening
  a window adopts the latest state instead of waiting for already-consumed event IDs.

- Minimum notice hold time did not slow the animation's own clock, so short source timelines
  flashed before the next move. Foreground/background now share 65%-speed presentation progress
  with at least 2.2 seconds of animation, a 0.45-second notice lead-in and a 0.55-second empty
  interval. Native Pokémon sprite animation and source resource durations remain unchanged.
  A task keyed by newest event also canceled in-flight playback and consumed queued IDs when
  another frame arrived. Append immutable event/message snapshots to one stable drain task;
  keep input gated through the entire sequence. Mounted tests append a third event while the
  first of two queued moves is playing and require all three in order with full spacing.
  Replacing append with overwrite makes that mounted regression lose the middle move and fail;
  restored before the final passing run. Region inspection confirms enqueue-during-playback,
  lead-in, ability hold, clear interval and slower presentation progress execute.

- The effects scheduler played engine move events without readable move names, while ability messages accumulated in an auxiliary window. Generate a localized, ordered presentation stream from the same public log: moves and ability consequences share its IDs and playback queue. Keep current owned abilities in snapshots, including Trace changes; do not expose hidden opposing abilities.
- The event-ID sweep found that IDs were indexes into a log truncated to 160 lines. After rollover, the task/cursor could stop seeing new effects. Use absolute public-log offsets; a 35-turn regression checks monotonic IDs and two actual move events every turn.
- Temporary overlays do not participate in content-height measurement and remain readable with Reduce Motion. A mounted ability-only regression checks actual announcement pixels and their removal; mutating away the announcement assignment must fail. Queue and eight-language tests cover interleaving and move/ability text. Explicit execution tests cover speed, priority, Trick Room, Tailwind, paralysis and weather suppression.

## Surrender confirmation must name the actual actions

- The battle-close prompt reused generic confirmation and matchmaking cancellation labels, so it displayed “Confirm / Cancel matching” during combat. Keep the matching label in the lobby; use the existing localized “Surrender” and generic “Cancel” actions for active-battle window/app closure.
- The mounted close regression now checks the actual alert button titles in Korean, as well as cancellation preserving the battle and surrender awarding the opponent victory. Earlier checks only supplied modal response codes and could not catch incorrect wording.

## Battle window height must follow measured content

- The first auxiliary-window change replaced clipping with a fixed 960-point main window. Its GeometryReader expanded a top-aligned stack to the available height, leaving a large blank region above the confirmation footer. Tests required the window to be tall and checked bounds, but never measured content-to-footer clearance.
- Remove that expanding container. Measure the actual SwiftUI content and command/footer bounds, fit the AppKit content height to that measurement (including after a manual height resize), and leave no extra bottom padding below the command area (the initially requested 30 points were subsequently removed). Disable automatic hosting sizing so AppKit and the measured-height controller do not compete over the frame. Reserve the largest of the four move detail cards so selecting a move does not add unplanned height. Keep header reopen buttons and double-battle controls in the same natural measurement. Preserve the existing window width. Remove the combat-window log section; saved opponent-filtered history remains in matching.
- Sweep: the main battle no longer uses a screen-derived fixed height after layout or an expanding GeometryReader for its vertical content. Screen clamping remains for physical display bounds; battlefield/effect GeometryReaders remain local to drawing.
- A mounted production-window test measures command/footer clearance, content height and fitting AppKit frame in singles/doubles, Korean/English and 800/1000-point widths. Injecting extra bottom padding must fail this test. This replaces the former assertion that larger windows are inherently correct. It also enlarges the mounted window without changing its width and asserts that the fitted height is restored. Schedule the resize correction on the next main-actor turn and update minSize only when changed: synchronously resizing from AppKit's layout notification caused a view-layout exception, which the mounted lifecycle regression caught.

## Battle controls must fit beside live auxiliary information

- A fixed 660-point battle window placed field effects, active stat stages, ability notices and commands in one outer ScrollView. Selecting moves could leave the second move row or description outside the visible battle area. Earlier rendering tests checked isolated button size and animation pixels, not the complete window hierarchy.
- Weather/field information now has a left companion window; active stage changes and ability notices have a right companion window. Closing these windows only updates their visibility, exposing localized reopen buttons in the main header. Main-window close retains the surrender confirmation; confirmed surrender hides all three windows.
- The main window fits its measured content, clamped to the visible screen. Battle/commands have no enclosing ScrollView; compact move descriptions expose full text in a localized information popover. Auxiliary information can scroll independently; saved battle history is shown in matching, not combat. A sweep of the battle presentation found no second outer command scroller.
- Tests exercise actual auxiliary close/reopen identity, continued live battle, main surrender, visible-screen layout including negative-coordinate displays and small screens, and long move descriptions in all eight languages. Mutating the closed-field visibility back to true must fail the lifecycle regression.

## Full engine mechanics need public snapshots and privacy-aware adapters

- Ability mechanics already used the complete `gen5` event system, but previous tests concentrated on three visible abilities. Weather/room/side effects had no structured frame representation; field start/end protocol lines were discarded by the native log renderer. Add public state snapshots and eight-language display instead of reimplementing damage/stat rules. A new two-client test traverses actual weather/Gravity/screens/Tailwind choices in both modes.
- The rendering adapter read real opposing species directly even when Illusion was active. Sweeping the same pattern found target names and type-only matchup previews too. Use the disguise until the real hit reveals it; track public type-change events such as Soak without revealing the hidden original type. Regression restores the old appearance read and must fail; forcing the runtime to a newer generation must fail Gen V weather-duration tests.
- Upstream Regenerator changes bench HP silently. Report the actual owned switch-out HP increase through the existing private split-log protocol. Do not broadcast an unrevealed passive ability or bench HP to the opponent. Tests assert healing, owner-localized text and opponent exclusion.
- A no-op fixture must stay legal under the condition being tested. Gravity disables Splash, so a Splash-only waiting Pokémon uses Struggle and adds real damage/contact randomness. Field-state integration/preview fixtures now use Amnesia.
- All 164 Gen V abilities are inventoried from actual inherited function hooks. Every non-Arceus ability initializes in both six-member modes; triggered category tests cover combat effects and weather/fields. This is distinct from claiming exhaustive pairwise coverage. Keep existing item/final-evolution restrictions and no-battle-effect Gen V abilities explicit in the generated inventory.

## Metadata loading must not regenerate an existing default loadout

- `loadPokemonDetails` runs when the Pokédex opens, including cached details. `enrich` previously rebuilt every automatic moveset and ability name on every call. Deterministic enrichment with identical fixtures and custom-selection tests passed, but never exercised changed metadata against an already formed automatic loadout.
- Record the resolved species/form and automatic-move level. Preserve existing saved moves/ability on same-identity refreshes, including legacy profiles with no tracking fields. Resolve missing fields once; refresh automatic values on real evolution/form changes and automatic moves on actual level growth. Explicit custom selections remain preserved by their existing flags.
- A legacy active individual can evolve before old metadata resolves. Stamp the old identity at the real evolution transition before changing the path so deferred new-species enrichment can recognize it. Ditto identity rebasing clears all resolution tracking.
- Regressions cover caught/evolved defaults under changed metadata, legacy coding, level growth, store evolution before metadata availability, manual choices and restart. Reintroducing unconditional automatic-move replacement must fail the captured-default regression. Ability-menu checks compare actual canonical names rather than assuming a matching slot implies a matching selected ability.

## Starting without Team Preview must refresh initial move requests

- Six-member singles/doubles now start in the submitted roster order, with no public Team Preview. Removing the preview starts Showdown immediately, before the adapter applies its no-PP-Up policy. The cached first request therefore still exposed PP-Up maxima (Thunderbolt 24 instead of 15) even though the Pokémon’s move slots were correct. Existing preview-based tests advanced to a fresh request and concealed this initialization ordering dependency.
- Refresh the initial move request after resetting every move slot/base slot. Tests assert the initial displayed maximum PP as well as preserved numeric stats, all six roster members, the first one/two submitted leads and absence of public preview rosters. Reject old three/four/five-member teams. Restoring the old size rule must fail the six-member regression test.
- Preparation UI reads only local selected IDs for cards/order. Opposing slots are six fixed question marks; battle snapshots contain only opposing active combatants. Readiness submits the local order directly, with no second team-preview ordering step.

## Match search lifecycle must be separate from battle timers

- The original ten-second automatic manual fallback contradicted continuous matching. Existing tests connected peers immediately and never exercised a search beyond that deadline. Search now has no deadline; manual connection is explicit. Invitation/reconnect/turn timers retain their separate purposes.
- Canceling an unpaired search must not send a cancel packet over an unconnected transport; doing so produces a spurious send error on real Wi-Fi while memory links silently accept it. Send only after a peer handshake, then clear lobby errors during cancellation.
- Stopping browsing after selection must retain the browser handling the pending invitation. Both inviter and receiver pause discovery, and cancellation releases it. Reconnection advertisements are marked unavailable to unrelated match searches.
- Delegate tasks can already be queued when callbacks are cleared. Every link callback checks its search generation, and discovery callbacks also check the phase. The same sweep covered manual listener/code callbacks and disconnected lobby cleanup.
- Regression tests wait beyond the previous ten-second deadline, discover late candidates, exercise loss, selection, both participants, cancellation/restart and queued old callbacks. Removing the discovery-phase guard must fail the connected-candidate test. Physical two-Mac discovery remains a separate hardware check.

## Original GPU effects require original rendering proof

- **A native adaptation is not the original Showmotion effect.** Move-ID coverage and native
  pixel tests proved all moves had effects, but did not establish original effect playback.
  The new path bundles pinned original assets/runtime/shaders, verifies their hashes, and
  requires positive particle and draw counters before announcing `Showmotion`. Unsupported
  moves retain native effects; the registry explicitly contains only nine original handlers.
- **A hidden WebView cannot prove GPU playback.** Foreground original-asset runs produced
  positive counts for all nine effects; background command-line runs timed out or skipped
  playback. The visible NSApplication validation and interactive battle preview are distinct
  from native XCTest snapshots. Original scene code invalidates its loading epoch when page
  visibility changes. Wait for resume suppression and retry the cached effect once; stop on
  disappearance, and disable repeated attempts after a timeout. Rendering pauses while idle.
- **Reconnect tests must not assume which equal-speed Pokémon takes damage.** Thunderbolt can
  paralyze and stop the second mover. Preserve both HP snapshots and require actual damage on
  either side, rather than arbitrarily requiring the host to have lost HP before reconnect.

## Complete move timelines and source validation

- **A matching name is not a visible effect.** Full move import now records effect operations
  independently of Pokémon animation and uses native fallback effects for sprite-only routines.
  Test every current canonical move's rendered pixels, sampling actual operation windows: some
  flying strikes start at 700 ms, so samples only at 25/50/75% falsely report blank animations.
  Keep ordered playback tests and target/miss/reverse-perspective/Reduced Motion pixel checks.
- **External animation math can contain non-finite coordinates.** Upstream Spin Out and Matcha
  Gotcha divide by the loop index at zero. JSON stringification turned Infinity into null,
  causing the first complete catalog decode to fail even though the current BW2 moves were
  valid. The exporter discards and reports those two individual particles; Node and Swift tests
  validate every exported recipe, not only the current preview's four moves, plus texture hashes.
- **A move's debut is not its animation's generation.** Never label a shared Showdown timeline
  as generation V/IX based on the move number. Preserve nullable source generation and apply
  the explicitly requested 5/9/8/7/6/4/3/2/1 priority to tagged variants, then shared data.
  Reversing the V/IX priority fails the selector test; removing `-fail` suppression fails the
  full-HP Rest engine test (both verified by mutation and restored).

## Battle stance alignment and persistent audio

- **An alpha bounding box does not locate a Pokémon's stance.** Pikachu's asymmetric tail
  pushed its back-facing body right of the ellipse and its front-facing body left. Earlier
  native tests used solid rectangles and verified only the vertical five-point foot gap.
  Battle sprites now align the opacity-weighted lower-quarter stance to the ellipse center,
  using one duration-weighted anchor across all GIF poses to preserve their original motion.
  The shared stage is the sole alignment path for both facings and battle modes. Native
  regression fixtures add opposite thin tails and check horizontal stance centering as well
  as the existing vertical gap; animation tests retain distinct poses and frame delays.
  Removing the production horizontal offset fails all four native stance fixtures (verified).
- **Battle volume belongs to durable preferences, not a player instance.** The header's
  localized volume popover updates the active mixer immediately. New players read the same
  injected preference store, including an explicitly saved zero; missing settings default
  to 35%. Tests use isolated defaults and recreate settings and players at several volumes.
  The standalone preview uses its own persistent audio domain, separate from user saves.

## Stable move selection and complete move effects

- **Selection decorations must not add a new layout row.** A conditional “Selected” label
  increased one move button's height and reflowed the grid. The production label now reserves
  a 14-point icon slot, uses a constant 64-point height, and changes only background/border
  color and check visibility. Render tests compare both states in every supported language
  at 140/220-point widths. Injecting an 80-point selected height fails those comparisons.
- **The last log entry is not a turn's entire animation sequence.** The former centered
  sparkle used only the most recent move and was keyed by turn, so it skipped other actions
  and could repeat a stale move. Frames now carry ordered public visual events with stable
  log IDs and recipient-relative source/target slots, BW2 display type/category and blocked
  target flags. A cursor queues all new moves once and seeds from the current frame on reopen.
  Restricting the cursor to the last event fails its two-action regression test. Engine tests
  exercise immunity, opposite perspectives and all three Surf targets in doubles; generic
  Hidden Power visuals do not disclose private IV-derived types. Sprite anchors place beams,
  particles, impact rings/slashes and status auras at the actual stage positions. The Canvas
  timeline exists only for active events; Reduce Motion uses a short static outline instead.
  The first new layer attached `.task` to an initially empty `Group`, so it never mounted its
  playback task. Cursor/static-image tests passed but a live native click showed no particles.
  Keep a clear surface mounted inside the overlay `ZStack`. A hosting-window regression starts
  with zero events, injects two moves, checks busy transitions for both durations and samples
  live nonblack pixels. It failed all three checks before the fix.

## Engine tests must isolate the requested mechanic

- **A type-immunity assertion can be preempted by unrelated random paralysis.** Both sides of
  the immunity fixture used Thunderbolt at the same imported speed. If the defender moved first,
  inflicted paralysis, then fully paralyzed the attacker, no immunity event occurred. An app
  build caught this after earlier successful runs. Use Growl for the defender in this specific
  fixture, retaining the opposing command and switch checks while removing the unrelated status
  gate. Other battle fixtures retain their damaging moves and generation-V random mechanics.
  A generation-V capped stat increase logs `-boost` with zero, rather than `-fail`. Test failed
  status visuals with full-HP Rest and an opposing Splash, which actually reaches `-fail`.
  Inspect the simulator log before assuming modern-generation failure semantics.

## Interactive battle previews and visible confirmation

- **A rendered XCTest window does not prove native user input works.** The original live
  harness awaited Swift tasks but never ran NSApplication's native event loop. Existing render
  tests called `window.sendEvent` directly, bypassing the missing event dispatch. The opponent
  submitted a command; the human could not submit one and lost when the normal 60-second timer
  elapsed. `scripts/preview-battle.sh` now launches a standalone AppKit application, linking the
  production battle objects, with an automatic in-memory opponent and isolated temporary saves.
  It runs `NSApplication.run`, starts the real audio player and uses a 30-minute test turn limit.
  Normal battles retain 60 seconds. A regression test submits only the guest action, expires an
  injected short deadline and checks the timeout loss independently of unchanged HP. Live native
  clicks verified selected metadata, enabled confirmation, turn 2, HP 143→120 and PP 15→14.
- **Confirmation must remain outside the scrolling commands.** The battle stage and inspector
  pushed the submit button below the initial viewport. Keep confirmation in the fixed footer,
  so a selected move can be committed without scrolling past its details.
- **A score render is not the requested original game recording.** The former renderer removed
  the first 12.808 seconds and synthesized the Trainer Battle loop. It has been replaced with
  the archived Johto Wild Pokémon (Day) recording, preserving the source's tagged intro and loop
  sample counts and recording source/asset hashes. One audio node queues intro once and loop
  forever; an offline audio-engine test compares output PCM at both joins and throughout the
  second loop. Playing any sound or merely checking file duration cannot validate track identity,
  a seamless join, or whether an encounter intro repeats. Repeating the intro buffer must fail
  the offline sample test (verified by mutation); pinned file hashes reject substituted assets.

## Battle team species clause

- **Individual identity and species identity are separate constraints.** Earlier validation
  rejected repeated individual IDs but intentionally allowed several captures of one species.
  The rule now allows one member per National Pokédex number in each team, including forms.
  The picker disables other captures of a selected species while keeping the selected row
  removable. Native preparation checks the roster before API requests; readiness rejects
  duplicate species snapshots; the engine independently resolves canonical species numbers
  rather than trusting peer-supplied metadata. Singles/doubles tests cover distinct IDs,
  different forms, and the same species appearing once on each opposing team. Legal battle
  fixtures now use unique species so the normal battle paths still exercise the real guard.

## 스프라이트 전환

- **Battle sprites need the same GIF playback path as the floating pet.** The new battle
  stage loaded only PNGs, so idle poses remained frozen; geometry snapshots could not detect
  missing temporal behavior. Front/back variants now share the existing cached decoder and
  cancellable recovery loader, with facing included in every cache/request key. Crop all GIF
  poses to their combined alpha bounds rather than independently normalizing each pose, which
  would erase movement and change scale. Native stage tests sample rendered pixels across
  multiple frame delays for both facings and battle sizes; static/fainted cases remain still.
  A cold-cache native test serves isolated GIF responses through URLProtocol and verifies both
  requested facing paths and visible frame advancement through the production download branch.
  The shared-crop fixture checks distinct pose origins, equal canvas sizes and original delays.
  Freezing the production frame index at zero must fail the native playback test (verified by mutation).


- **A sprite canvas bottom is not a Pokémon's feet.** Adding five pixels of padding to an
  uncropped 96×96 sprite preserved its transparent bottom rows, so Pokémon floated above the
  stage. Both facing directions now crop alpha bounds, preserve aspect ratio and align the
  visible bottom at `shadowHeight / 2 + 5` above the stage bottom. Geometry tests and native
  pixel tests use both tall/wide shapes and different transparent margins. Removing the crop
  from the production loader or changing the five-pixel offset must fail these trigger tests.
- **Selected app language must not silently become English for battle metadata.** API-only
  BW2 flavor text lacked several translations; UI fallbacks then showed English descriptions,
  while raw simulator names/types/targets/statuses/logs were also displayed directly. Existing
  tests only checked that a panel appeared. The bundled catalog covers every supported locale,
  move and species, and the battle formatter localizes the remaining protocol tokens. Tests
  check locale-specific lookup results across the entire catalog, render all eight languages,
  and deliberately replace description lookup with English to prove the regression is caught.

- **Move inspectors must use the battle generation's data, not current metadata values.**
  Gen-V Thunderbolt has power 95 while the default modern dex gives 90. Type previews now
  come from the host's gen-V dex/current opponent types, with power/category/description carried
  in the recipient frame. A test covers all six multipliers, Status moves, unchanged HP/log,
  both modes, and the Gen-V power. Replacing the chart with a constant or using the modern
  dex's power makes it fail. Opposing teams may share a species, so target labels include
  side and slot numbers; tests assert their uniqueness with opposing Pikachu. Native tests send an actual
  mouse click to the fixed-size sample window, assert that the inspector pixels change while
  no command is submitted, and capture both the selected state and minimum window size.

- **Render new windows at their minimum size as well as the default size.** Four-move doubles
  controls fit the default battle window but clipped the header and confirmation at its minimum
  height. The first render fixture also imposed a fixed root frame, masking resize behavior.
  The battle pane now scrolls independently of its fixed header and log. Native fixtures render
  the production flexible root at both default and compact sizes, and CI retains both images.

- **Battle sprites must use the simulator's current form.** The initial frame adapter copied the
  saved collection form for every turn. A legal Forecast weather change therefore changed the
  engine's typing but left Castform's sprite unchanged; tests only inspected starting forms.
  Frames now derive non-cosmetic forms from the current simulator species, retaining saved
  cosmetic variants only for Unown, Shellos/Gastrodon and seasonal Deerling/Sawsbuck. The engine
  test changes weather to sun and rain and checks both recipients' forms. Replacing this mapping
  with the saved form makes that test fail. Item-dependent Arceus is excluded at the picker,
  native preflight and engine boundary under the item-free battle policy; removing the engine
  restriction fails its all-forms/singles/doubles test.

- **A transient GIF request failure must not become a permanent static state.** `SpriteView` used
  one `.task(id:)` request, showed its PNG fallback, then returned; neither a later cache fill nor
  network recovery changed the task ID. The menu had the same class of defect: nonempty bob
  frames satisfied its loaded-key gate after a failed GIF request. This is a confirmed recovery
  gap, not proof of the cause of the reported floating-pet freeze. Both surfaces now await the
  same cancellable recovery loader, apply a static fallback once, and retry at 2/4/8/16/30-second
  intervals. The 30-second ceiling limits request frequency during long outages, not the number
  of attempts; unsupported species remain static without retrying. The menu owns one load task
  so a late PNG cannot replace a successful GIF, cancels it on subject change/display sleep, and
  retries unfinished loads on wake. Sleep clears unfinished fallback frames rather than resetting
  only the key: graduation can select the nil-key egg while asleep, which would otherwise match
  the invalidated key and reuse the previous Pokémon's nonempty fallback. Successful GIFs stay cached.
  Existing preview tests sampled only the cached first frame
  and helper tests checked identities, so neither exercised a failed first request. Permanent
  guards: `SpriteAnimationRecoveryTests` drive the production recovery/URLSession/cache/decoder
  path with isolated fixtures, including fail-once recovery, another surface's later cache fill,
  bounded backoff, cancellation during sleep/shiny download, unsupported species, and warm form
  caches. These tests are headless; they do not establish ongoing on-screen SwiftUI rendering.

- **움직이는 상세 화면은 첫 렌더부터 캐시된 GIF 프레임을 사용한다.** 정적 PNG는 96px 투명
  캔버스이고 GIF는 본체에 맞춘 작은 캔버스라, PNG를 먼저 보여준 뒤 같은 슬롯에 GIF를 맞추면
  정지한 작은 포켓몬이 뒤늦게 커진다. 디코드 프레임을 캐시해 시드와 재생에서 공유하고 GIF 요청을
  정적 PNG 다운로드 뒤에 직렬화하지 않는다. 미캐시 정적 폴백만 콘텐츠 크롭하고 원본 PNG 상태는
  보존해 정적 보기로 전환할 때 복원한다. `SpriteAnimationPreviewTests`는 실제 SwiftUI 첫 렌더의
  GIF 픽셀·크기, 캐시 재사용, 프레임 지연, 정적 원본 보존을 검사한다.

## 판정·데이터

- **Provider opt-out must also cover independently added official limits.** The provider toggle
  and the OpenCode Go/Grok limit integrations passed separately, but their combined refresh
  pipeline still fetched both disabled providers and retained their previous limits and expired-login
  notices. The toggle tests covered only the previously existing limit providers, while the new
  limit tests exercised enabled providers only. Guard every provider-specific limit refresh with
  `isProviderEnabled` and clear its status and auth notice, matching Cursor and Antigravity.
  The class sweep covered Claude (primary/additional), Codex, Cursor, Antigravity, OpenCode Go and
  Grok. Four regression cases cover disabled-at-start with zero fetches and disabling after a
  loaded status followed by HTTP 401. All four fail without the new guards (10 assertions), so the
  tests detect both unwanted external fetches and state left behind by a disabled provider.

- **Legacy save imports must initialize completion history before tracking new catches.**
  Generation-dex completion seeding originally ran only after `load()` in the initializer.
  `applySave` replaced that seeded state with an older save whose missing tracking fields
  decoded to `dexCompletionsSeeded = false`; every later completion check then returned early.
  Restarting silently seeded completions earned in that session, so their notifications were
  lost permanently. Seed immediately after importing and migrating profiles, before saving:
  existing badges become history without notifications and later catches can announce new
  badges. The class sweep covered all state replacements: startup loads already seed, while
  snapshot restoration delegates to `applySave` and needs the same repair. Earlier tests only
  loaded legacy files at startup and missed the import boundary. Permanent guards
  `testLegacyImportSeedsExistingCompletionsBeforeANewHatch` and
  `testLegacyImportWithoutEarnedBadgesStillEnablesFutureCompletions` decode actual old-format
  save envelopes, import them, verify persisted seeding (including no earned badges), then
  hatch the final Johto species and require the new notification key in the same session.
  Both tests failed before the fix with seven assertions and pass after adding import seeding.

- **Cursor usage and limits must share the refreshed login, with cookie and Bearer forms kept
  distinct.** Usage reread the expired SQLite access token on every poll while limits refreshed
  only its private local variable. This left limits working beside frozen/cached usage. A browser
  `CURSOR_SESSION_TOKEN` cookie also became an invalid `Bearer user::jwt` in the limits request.
  The old HTTP test copied the request into `TestCursorLimitsProvider`, bypassing the production
  credential selection and refresh branches. `CursorAuthentication` now pairs access/refresh from
  one selected database root, shares refreshed credentials in memory, and normalizes raw or
  percent-encoded browser cookies for Bearer requests. Explicit overrides never refresh a local
  account. Root/access/refresh/override/logout changes discard refreshed state; a rotated refresh
  token survives transient grants in memory without rewriting Cursor's database. Both fetchers
  retry only 401/403 once, retaining existing non-auth failure/cache semantics. The class sweep
  covered both Cursor callers, Stable/Nightly/custom roots, grant ownership and the live-network
  gate. Two production-path synthetic reproducers failed before the fix (usage remained on the
  old token after a successful limits refresh; limits sent the entire cookie as Bearer).
  The initial 13 production regression tests passed; the final 15 `CursorAuthenticationTests`
  cover recovery in both call orders, cookie encodings, account/root
  invalidation, local-root pairing, override isolation, grant failure/retry/rotation, bounded
  retries and the live grant gate. `CursorLimitsTests` now calls the real provider.

- **A model-price test needs an independent bucket-level oracle.** Sonnet 5.5 copied Sonnet 5's
  cache-read rate ($0.20/MTok) although its official rate is $0.10; source-unpriced Claude logs
  therefore doubled that bucket's estimate. The standard-row test repeated the wrong literal,
  and model coverage only required a positive estimate. Check each newly introduced model row
  and long-context rule against primary pricing, then exercise real-format JSONL through
  `LocalUsageCache` and aggregation. `testSonnet55ClaudeLogPricesColdWarmAndPersistedTokenCaches`
  independently prices input/output/cache-write/cache-read = 100/10/40/1000 as 1,150 tokens and
  $0.0005; old code returns $0.0006000000000000001 and fails all five cold aggregation assertions.
  Fixed cold, warm and persisted-cache paths pass; `ModelPricingTests` has 12 tests and
  `UsageCostTests` 13 (one skipped), zero failures. The class sweep confirmed Claude disk blobs
  persist raw token/model entries, not estimated money: do not bump the parser version or discard
  caches for this price-only change. Keep explicit source cost, including zero, authoritative.

- **Snapshot summaries must carry the current individual's species-resolved form.** Saved Sky
  Shaymin restored correctly but Settings listed its thumbnail as Land: `SaveSnapshot` retained
  species/shiny metadata without a form, and the row omitted `SpriteView.form`. Correct payload
  and restore checks did not cover this derived-summary-to-view boundary. Derive `currentForm`
  for the active current species in create, envelope listing and raw legacy listing, then forward
  it to the sprite; do not copy a future evolution's carried form. The list model is non-Codable,
  so no schema bump, payload rewrite or restore change is needed. Sweep all three constructors
  and preserve `displaysShiny` for disguised Ditto. Guards:
  `testSnapshotKeepsNonDefaultFormInSummaryAndRestoredState` and
  `testSnapshotSummariesResolveCurrentAppearanceAcrossLegacyAndEnvelopeFiles`, including missing/
  invalid forms, legacy Unown, precursor/single-appearance species and eggs. Restoring old summary
  behavior fails both tests with 16 assertions; the fixed `SaveSnapshotTests` passes all 11 tests.
  Non-A Unown already had this display gap; generic forms widened it, without corrupting saves.

- **Temporary refresh failure must retain the credential needed for the next automatic retry.**
  An expired Keychain-only Antigravity credential fell back to its expired access token after a
  grant timeout/429/5xx. Quota401 invalidation then deleted the only cached refresh token, and
  automatic polls could not reopen Keychain. This recovery gap already existed in v2.5.5; it is
  not a newly broken working path. Tests covered successful grants and permanent invalid_grant,
  not transient failure followed by another automatic poll. Cache the acquired credential before
  awaiting the grant; throw temporary errors before sending expired access, classify 429/5xx,
  and preserve valid-token fallback and permanent-error behavior. Sweep provider-specific grant
  ownership rather than copying this policy to Claude/Cursor. Four new recovery tests (timeout,
  503, 429 and initial manual timeout) all fail against old behavior; all 21 fixed
  `CredentialSwitchCacheTests` pass, including valid-token manual fallback, with no automatic
  Keychain reread. These use production token/cache transport with synthetic credentials; the
  quota401-to-invalidate transition is modeled, not a live provider or Keychain verification.

- **Appearance-only forms need an explicit default-data note at both metadata presentations.**
  Home and Pokédex showed an alternate-form name/sprite beside default-form metadata without
  explaining the difference. Existing appearance/collection checks did not test that disclosure;
  the intended species-based API/cache/profile contract itself was not a failed form lookup.
  Keep that contract: do not expand this fix into per-form API data or profile regeneration.
  Show `L.defaultFormDataNote` only for loaded details and a non-default displayed form, using
  Home's current species and the Pokédex's displayed selection/representative, not its aggregate
  input. Sweep both call sites, normalized nil/invalid/foreign forms, eggs, unavailable details
  and all eight localization columns. The two production-view native tests
  `testHomeExplainsLoadedAlternateMetadataOnly` and
  `testDexExplainsTheDisplayedFormRatherThanTheOriginalSelection` pass and cover initial Home
  and Pokédex presentations. Keep mounted picker transitions and localized layout checks
  separate from these initial-render guards.

- **An idle day must not erase historical usage.** The store admitted enrichment-only snapshots
  only for a positive active block, so providers with no usage today lost their week/month totals
  and chart. Earlier tests deliberately rejected even positive historical totals to hide unused
  provider tabs; that conflated "unused today" with "no recorded usage". Keep snapshots when a
  block, period, or daily series has positive tokens, while excluding non-nil all-zero summaries.
  `UsageStoreTests` covers each history source independently, nil today/nil block, repeated
  refresh, enrichment failure, successful empty replacement, and ledger recording. The source
  sweep found this carrier gate was the shared loss point; today-based burn/limit eligibility
  remains intentionally scoped to current activity. Preserve carriers during phase 1 to avoid
  hiding the chart between refresh phases. Removing the history predicates makes the historical
  carrier regression fail; restoring them passes all three history regression tests.
- **Calendar totals are not a "recently used" signal.** Week and month totals reset at their
  boundaries, so a provider used Friday had week = month = 0 on Monday (or after the 1st) and lost
  its tab — and with it the official limits, which the popover can only reach through a snapshot,
  although the limits had been fetched successfully (#336). Why it was missed: every carrier test
  used positive week/month fixtures, so none crossed a boundary. Snapshots now also stay when the
  newest positive-token entry (`lastUsage`, from the shared `ProviderEnrichment.local`) is within
  `LocalUsageReader.recentUseWindow` (7 days, the weekly quota window); zero-token synthetic
  records do not count (#56 boundary). `enrichmentScanStart` covers that window, and snapshots
  keep provider registration order because carriers arrive in task-completion order. Guards:
  `testCarrierForProviderUsedWithinRecentWindowAcrossCalendarBoundaries`,
  `testNoCarrierForProviderIdleBeyondRecentWindow`, `testSnapshotOrderFollowsProviderRegistrationOrder`,
  `testEnrichmentLastUsageIgnoresZeroTokenEntries`, extended `testEnrichmentScanStartCoversAllWindows`.

- **Species ownership is not an individual's appearance.** A species-level shiny flag means
  at least one shiny was collected; using it for the selected individual's badge mislabeled
  normal catches, and earlier evolution pages offered no way to choose their normal appearance.
  Track normal and shiny ownership separately, let detail pages select an owned appearance,
  and keep the selected profile, sprite, and badge consistent. Catch-log rows must always use
  their own persisted color. Existing tests checked aggregate ownership and reload predicates,
  while the catch-log rendering fixture contained only normal individuals; they did not exercise
  mixed-color records together. Cover both acquisition orders and native rendering with distinct
  synthetic sprite colors, without modifying user saves or bundling third-party artwork.
  Native appearance tests must wait for the expected rendered sprite with a bounded deadline,
  then assert both expected pixels and absence of the previous color. A fixed 100ms sleep passed
  locally but sampled the previous sprite in macOS 15 CI: the header had updated while the
  sprite's independent SwiftUI `.task(id:)` had not finished rendering. Keep transition-index
  diagnostics and prove a permanently stale sprite still fails after the readiness deadline.
  Similarly, Pokédex grid cells previously gated shiny sprite rendering on `isSelected` (from
  an older design where tapping toggled selection in place); once tapping opened the detail
  sheet, cells were never selected in place and shiny species always rendered with normal sprites.
  `DexSpeciesCell` must render shiny sprites directly for collected shiny species, verified
  by `DexColorRenderingTests.testPokedexGridRendersShinySpeciesColor`.

- **Bundled CLI discovery must cover the shipped app layout.** ChatGPT moved Codex from
  `Contents/Resources/codex` into `Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex`.
  After an update removed the cached executable, GUI discovery returned nil and hid the limits.
  Fake-response tests bypassed the production candidate list. `CodexRateLimitsProviderTests`
  now checks both bundle layouts in the default candidates and preserves dedicated-install
  precedence; removing the new candidate must fail the regression. The source sweep found
  this provider is the only owner of ChatGPT CLI bundle paths.

- **Localized metadata names must not replace persistent API identifiers.** The dex rendered
  ability, move, and type slugs directly, while existing tests covered species names and profile
  metadata rather than these visible labels. All five detail-view name sites now use a shared
  selected-language → English resolver, with a formatted identifier only after a completed response or failed request.
  Pending metadata must show a neutral placeholder, not an English identifier that flashes before
  translation. Keep a synchronous presentation snapshot for the first frame on detail reentry;
  the API client remains responsible for freshness. Test pending, loaded, partial, and failed
  states separately—the old test incorrectly asserted English during loading.
  Preserve every API language in the cache, normalize legacy language-code casing, and derive
  supported API codes from `AppLanguage` so future languages need no second allowlist.
  Fetch names from mounted detail rows rather than profile preparation. `PokemonNameLocalizationTests`
  covers locale selection, missing translations, future languages, native text rendering, request
  reuse, disk restoration, and offline retry without changing profile identifiers.
  Existing saves need a name-cache version as well: nonempty dictionaries from the old allowlist
  are not complete multilingual responses. `DexNameMigrationTests` covers legacy JSON, duplicate
  catches, offline/partial recovery, progress preservation, and an unavailable language that must
  not trigger repeated fetches. Restoring the old nil-only backfill filter makes the regression fail.
  Catch-log rows must resolve legacy entries even when old names exist, and prefer persisted
  multilingual names over previously rendered strings after a language change.

- **Translate at display time, including errors and accessibility labels.** Storing translated
  error strings left session-key and quota-refresh failures in the previous language. Store the
  failure and resolve it through the shared language selector. `LocalizationErrorsTests` switches
  languages while a real store error remains visible and checks diagnostic preservation.
  English UI literals bypassed the Hangul-only source guard; `LanguageSurfaceRegressionTests`
  now covers usage labels, hidden control labels, selected-language backup dates, and Gen-V
  `light-ball-egg`/`form-change` methods alongside native rendering in all supported languages.

- **Balance numbers in copy come from the runtime value, never a literal.** The shiny hatch
  notification said "(1/64)" in every language after the Shiny Charm made the real odds 1/48, and
  the first-run egg hint kept "~5M tokens" after the growth slider could move the hatch point
  (fixed separately).
  The copy was written before the modifiers existed, and `LocalizationInterpolationTests` only
  checks that placeholders survive, so a number with no placeholder was never compared with the
  value the game uses. Pass the value the logic uses (`CompanionStore.shinyDenominator`, the
  difficulty-scaled threshold) into the string. When a message describes an earlier roll whose
  inputs are not saved, such as a Ditto reveal after hatch, leave the number out rather than guess.
  When adding a modifier (charm, difficulty, boost), grep `Localization.swift` for the constants
  it changes. `ShinyCharmTests` checks the notification odds with and without the charm.

- **Cost availability is not a numeric zero.** Codex providers overwrote priced totals with zero
  while leaving cost UI enabled; earlier tests asserted that subscription policy instead of
  comparing the public provider result with priced log entries. Preserve explicit source zero,
  unknown model/token breakdown, and source/estimate provenance separately through daily, period,
  block, and merged chart totals. An unknown portion must mark a total partial, never complete.
  `UsageCostTests` exercises Codex JSONL through cold/warm cache and the provider, source-zero vs
  missing, mixed totals, menu/chart projections, legacy decoding, and native localized rendering.
  The Codex regression must fail if its provider again overwrites the returned cost with zero.
  Session/turn aggregates (Hermes/Aside), Cursor bubbles without cache buckets, and Kiro text
  estimates cannot be passed to request-size-dependent pricing as if they were single requests.
  Parser semantic changes require the corresponding disk-cache version bump.

- **Incremental transcript parsing must retain cumulative ledgers, not add their totals.** Claude's
  latest `cost-state` reprices the entire session, including entries cached before the appended tail.
  Keep raw entries and the latest ledger together in the blob, then attribute costs after merging.
  Retain that ledger when the next tail has none; discard it on a full reparse. Assistant-only append
  tests miss this semantic conflict with source-cost attribution. `ClaudeReportedCostTests` covers
  changed totals, unchanged cache hits, disk reload without a new ledger, truncation, and partial ledgers.

- **프로필 레벨은 난이도와 반복 부화 보정을 반영한 단계 진행에서 계산한다.** #244/#254의 임계값을
  낮춰도 #264가 원시 토큰을 기본 졸업 비용으로 나누면 졸업한 개체가 레벨 5 또는 52에 남는다.
  완료 단계의 기본 비용과 현재 단계의 실제 임계 대비 진행률을 합산해 표준 성장량을 영속한다.
  난이도 증가·가져오기는 이미 얻은 성장량과 레벨을 낮추지 않으며, 졸업 기록을 만들기 전에 100을
  확정한다. 메타몽 공개는 희귀도 간 성장 단위를 환산하고 개체 정보만 재설정한다.
  `ProfileGrowthIntegrationTests`는 난이도 양 끝·반복 부화·설정 변경·재시작·가져오기·사탕·오프라인을 검증한다.

- **옵셔널 tautology.** 옵셔널 필드라도 *생산자가 항상 채우면* `x != nil` 은 항상 참이다. "값이 있나"는
  의미값으로 검사한다(예: `totalTokens > 0`, 또는 진짜 nil 가능한 필드 `activeBlock`). — weekTotal 회귀(#56).
- **사용량 엔트리의 존재는 실제 사용의 증거가 아니다.** Claude 는 로컬 세션 시작 과정에서 토큰 필드가
  전부 0인 `<synthetic>` assistant 엔트리를 기록할 수 있다. `activeBlock` 이 최근 엔트리 존재만 검사하고,
  store 가 non-nil 블록만 검사하면 오늘 사용량 0인 Claude Code 탭이 생긴다. 블록 집계와 캐리어 스냅샷
  경계 모두 `totalTokens > 0`을 요구한다. 회귀는 비어 있는 배열이 아니라 **non-empty zero-token 입력**으로
  `LocalUsageReaderTests.testActiveBlockIgnoresZeroTokenSyntheticEntries`와
  `UsageStoreTests.testNoCarrierForZeroTokenActiveBlock`에서 고정한다.
- **JSON `null` 은 "값 있음"이 아니다.** `obj["x"] != nil` 은 `NSNull` 에도 참이라 `intValue` 가 0 을 돌려주고,
  그 0 으로 캐시분을 빼면 토큰이 통째로 사라진다. 숫자 필드는 `NSNull`·문자열·부재를 모두 nil 로 만드는
  추출기(`intOrNil`/`doubleOrNil`)로 읽고, 대체 스펠링 폴백은 그 nil 로 판단한다.
  **숫자만의 문제가 아니다** — 존재 판정에도 같은 함정이 있다. `json["claudeAiOauth"] == nil` 로 계정 OAuth
  유무를 보면 `"claudeAiOauth": null`(로그아웃 상태)이 "있음"으로 판정돼 재로그인 안내 대신 엉뚱한 메시지가
  나간다. 기대 타입으로 캐스팅되는지로 판단한다(`(json["x"] as? [String: Any]) == nil`). 회귀 가드는
  부재·`null`·정상 셋을 모두 넣어야 한다 — 부재와 정상만 넣으면 통과하면서 `null` 을 못 잡는다.
- **관대 디코딩(`lenient`/`Lossy`)을 유지하려면 신뢰경계의 값 범위 검증이 짝으로 와야 한다.** 관대 디코딩은
  "한 필드가 깨져도 도감을 안 날린다"를 얻는 대신 "말이 안 되는 값도 통과시킨다"를 떠안는다. 자기 앱이 쓴
  파일만 읽을 땐 무해하지만, **외부 파일을 읽는 경로가 생기는 순간 그 트레이드오프가 라이브가 된다** —
  `Int.max` 같은 값이 그대로 저장되면 이후 산술이 Swift 오버플로 트랩으로 프로세스를 죽이고, 재기동해도
  같은 파일을 읽어 다시 죽는다(`load()` 의 `.corrupt` 복구는 디코드가 *성공*하므로 발동 안 함 → 파일을
  손으로 지우기 전까지 앱 사용 불가). 방어는 다운스트림 산술 지점마다가 아니라 **값이 들어오는 경계 한
  곳**에서(`SaveTransfer.sanitized`). 자르는 대상은 산술에 쓰이는 수치뿐 — 도감·인벤토리 *항목*은 잘라내면
  데이터 손실이다. (딥리뷰 2026-08-03: SIGTRAP 재현.)
- **부화 시 확정되는 개체별 성장 보정은 활성 개체에 영속하고 임계값 소비 경로를 하나로 모은다.** 반복 base의
  가중치는 `chooseBase` 에서만 낮췄고 성장 비용은 희귀도·형태·단계만 읽어서, 이미 졸업한 선형 라인을 다시
  부화해도 새 라인과 같은 총비용을 냈다(#253). 기존 테스트도 전역 밸런스 합계와 첫 부화만 검증해
  `졸업 → 같은 base 재부화` 트리거를 밟지 않았다. 할인 자격은 planned final이 아니라
  `collectedFinals` 의 **base predicate**로 hatch 순간 결정한다 — final 기준이면 아직 공개하지 않은 분기 선택이
  남은 토큰으로 샌다. 결과는 `MonState.hasGrowthBoost` 에 저장하고 Home 표시·일반 성장·메타몽 리빌이 모두
  `stageThreshold(for:)` 에서 `MonState.phaseThreshold` 에 난이도를 곱한 값을 읽는다.
  #244/#254 통합 시 한쪽 임계값만 선택하면 다른 배율이 사라진다. 기존 테스트는 두 기능을 따로 검증했다.
  `testRepeatBoostComposesWithDifficultyAndLiveChanges` 는 실제 졸업·재부화 후 두 배율을 합성하고,
  표시 임계 직전/도달·설정 즉시 변경·최종 졸업까지 검증한다.
  가드: `testRepeatGrowthIsDecidedFromTheCollectedBaseNotThePlannedFinal`·
  `testRepeatGrowthPersistsAcrossRestartWhileLegacyActiveDefaultsToStandardGrowth`·
  `testRoundTripPreservesActiveRepeatGrowthBoost`·`testBoostedDisguiseRevealsAtTheHalvedThresholdAndANewDittoDropsTheBoost`.
  메타몽 리빌은 hatch 뒤에 개체의 base 가 바뀌는 유일한 지점이라 base predicate 를 **리빌 때 메타몽 base 로
  다시 판정**한다. 위장체의 할인은 위장 라인 기준(정체를 숨긴다)이고, 리빌이 그 값을 그대로 넘겨서 이미
  졸업한 메타몽을 다시 얻어도 x2 가 없고 새 메타몽이 위장 라인의 x2 를 가져갔다. 리빌 테스트가 모두
  `collectedFinals: []` 로 시드해 `메타몽 졸업 → 위장 메타몽 재부화` 트리거를 밟지 않았다.
  가드: `testRevealingAnAlreadyGraduatedDittoGrantsTheRepeatBoost`.
- **같은 규칙이 세이브 파일이 아니라 *외부에서 오는 모든 수치*에 적용된다 — 파싱 경계도 포함.** 위 규칙을
  "세이브 파일"로 좁게 읽은 탓에 사용량 로그 파서(`LocalUsageReader`)의 `intValue` 가 무방비로 남았고,
  같은 SIGTRAP 이 Codex·Claude·Gemini 세 경로에서 재현됐다(딥리뷰 2026-08-04). 사용량 로그도 앱이 쓴 게
  아니라 **CLI 가 쓴 외부 파일**이다 — 손편집·전송 손상·업스트림 버그가 그대로 들어온다.
  방어 지점은 추출기 하나(`LocalUsageReader.intValue`/`intOrNil`)이고, **상한을 `Int.max` 로 잡으면 안 된다**:
  클램프 자체는 통과해도 `output + thoughts` 처럼 파싱 직후 더하는 곳에서 다시 트랩난다. 합산 여유가 있는
  상한(`maxParsedTokenValue`)을 쓴다. 회귀 가드는 프로바이더별로 **테스트를 쪼개라** — 트랩은 프로세스를
  끝내므로 한 테스트에 몰면 뒤 케이스가 아예 실행되지 않는다.
  **추출기가 `LocalUsageReader` 밖에 있으면 같은 함정이 그대로 남는다.** OpenCode·Cursor의
  `LocalAdditionalUsageProvider.intValue` 와 Hermes의 `columnInt` 는 `Int.max` 로 포화시킨 뒤
  `input + output` 에서 다시 SIGTRAP 했다(`testCursorHugeTokenCountsDoNotTrapOnTheAdd`·
  `testHermesHugeSessionTokensDoNotTrapOnTheReasoningAdd`). 대시보드 JSON 을 읽는
  `CursorUsageAPI.intValue` 도 같은 포화 후 `makeEntry` 합에서 트랩한다
  (`testParseCursorUsageEventClampsHugeTokenCounts`). Kiro 타임스탬프의 `Int64(Double)` 도
  `Int64.max` 를 넘는 유한값에서 트랩한다. 상한은 더하는 추출기마다 같이 건다.

- **기간 비교의 "데이터가 있는가"는 그 구간의 *가장 오래된* 날로 판정한다.** 사용량 요약이 지난주
  대비를 낼지 말지를 지난 구간의 **첫 날(=가장 최근 날)** 로 판정했더니, 원장이 구간 중간부터 시작해도
  비교가 성립했다 — 빠진 날들은 0 으로 합산돼 실측 delta 가 +200% 로 부풀었다(가드의 목적이던 "신규
  설치가 없던 주 대비 급등을 주장하는" 바로 그 증상). 누락분을 0 으로 세는 합계 위에 커버리지 게이트를
  올릴 땐, 게이트 기준점이 **합계의 모든 날을 덮는지** 확인한다(`testAHalfCoveredPreviousPeriodIsNotAComparison`).
  같은 맥락에서 손편집 가능한 `UserDefaults` 를 원장으로 쓰면 키 검증도 **길이가 아니라 파싱**으로
  한다 — `"0000-00-00"` 처럼 날짜가 아니면서 모든 실제 날짜보다 작게 정렬되는 키는 커버리지를 위조한다.
  그리고 "0 인가, 모르는가"는 행의 유무로 추론하지 말고 **커버리지 시작일을 따로 저장**한다
  (`UsageLedger.coveredSince`) — 행은 사용량이 있는 날에만 생기므로, 첫 행 날짜로 커버리지를 추정하면
  조용했던 기간과 기록 이전 기간이 구별되지 않는다. 오래된 행을 잘라낼 땐 커버리지도 함께 올린다
  (`testPruningForgetsTheCoverageItDrops`).
- **본가 공식의 종 예외 — 껍질몬(#292) HP 는 항상 1.** `PokemonStatCalculator` 는 HP 를 일반 공식
  `((2·base + iv)·level)/100 + level + 10` 으로만 계산해 껍질몬이 Lv50 에 67 HP 로 표시됐다. 토쿠닌
  (#290) 분기에서 선택될 수 있고 Gen V 상한 안이라 실제로 부화 경로에 있다.
  **왜 못 걸렀나:** 스탯 테스트는 일반 종(야돈) 하나로 공식만 확인했다. 공식의 종 예외는 그 종을 넣어야만 보인다.
  **수정:** 종 id 로 HP 1 고정(`shedinjaSpeciesID`). base HP 1 이라는 이유로 판정하지 않는다 — 공식 데이터에
  base HP 1 인 종은 껍질몬뿐이지만 규칙은 "종" 에 걸린 것이다.
  **회귀 가드:** `PokemonProfileLogicTests.testShedinjaAlwaysHasOneHP` — Lv1/50/100 모두 1, 다른 스탯은 일반 공식,
  base HP 1 인 다른 종은 일반 공식. 수정 전 3건 실패 확인.

## 외부 로그·사용량 소스

- **토큰 파일 파서는 외부 도구의 실제 직렬화 구조체(중첩 객체)를 반영해야 한다.** `jetski-standalone-oauth-token`
  파일에서 `json["token"]`은 단순 문자열이 아니라 `{"access_token": "...", "refresh_token": "...", "expiry": "..."}`
  형태의 중첩 객체다. 기존 `readTokenFile`이 `json["token"] as? String`만 처리하여 유효한 토큰 파일이 있어도
  항상 파싱에 실패했다. 백그라운드 자동 폴은 키체인 상호작용을 차단(`allowKeychainPrompt: false`)하므로
  파일 파싱이 실패하면 갱신이 중단되었고, 수동 갱신 시에는 키체인 암호 프롬프트가 발생했다(macOS 키체인은
  Antigravity CLI가 새 토큰을 쓸 때 `security add-generic-password -U`로 ACL을 초기화해 "항상 허용"이 지워짐).
  해결: `readTokenFileCredential`에서 `parseCredential`을 재활용하여 중첩 객체(`access_token`),
  문자열 토큰(`token`), 최상위 `access_token`을 모두 수용하고 `refresh_token`을 통한 자동 갱신을 지원한다.
  Google의 네이티브 앱 OAuth 가이드에서는 `client_secret`이 선택 사항으로 기술되어 있으나, Antigravity
  클라이언트는 갱신 시 `client_secret`을 요구하는 클라이언트 고유 제약(`client-specific requirement`)이 있어
  함께 전송한다. 또한 만료 직전(near-expiry) 계정 전환 시 이전 계정 캐시로 잘못 폴백하지 않도록 동일 출처
  검증(`isSameSourceCredential`)을 통해 같은 계정의 갱신 캐시만 디스크의 만료 토큰보다 우선 유지한다.
  가드: `testAntigravityAutoPollReadsNestedTokenObject`·`testAntigravityAutoPollPicksUpNestedTokenSwitch`·`testNearExpiryAccountSwitchDoesNotFallBackToPreviousCachedAccount`·`testExpiredFileRefreshesAndSubsequentPollRetainsRefreshedToken`.

- **토큰 파일 검색 경로는 지원하는 외부 에디션의 실제 저장 위치를 전수 포함해야 한다.** `LocalAntigravityUsageReader`는
  `antigravity`, `antigravity-cli`, `antigravity-ide` 세 경로를 모두 지원하지만, `AntigravityTokenCache.defaultTokenFileURLs`는
  `jetski-standalone-oauth-token`과 `antigravity/` 하위 경로만 탐색하여 공식 CLI(`agy`)가 기본 저장하는
  `~/.gemini/antigravity-cli/antigravity-oauth-token`을 누락했다. 유효한 토큰 파일이 디스크에 있어도 탐색되지 않아
  백그라운드 자동 폴이 `keychainInteractionNotAllowed`로 매 분 실패했고, 한도가 stale 상태가 되어 사용자가
  "Actualiser(갱신)"를 누를 때마다 macOS 키체인 암호 프롬프트가 강제되었다. 또한 `disableKeychainAccess` 토글 시
  토큰 파일 존재 여부와 무관하게 한도 조회를 중단하던 문제가 있었다.
  해결: `defaultTokenFileURLs`에 `antigravity-cli`, `antigravity-ide`, `antigravity-oauth-token`,
  `ANTIGRAVITY_TOKEN_FILE` 환경변수 및 앱 상태 경로를 전수 등록하고, `hasTokenFile`을 제공하여 키체인이
  비활성화된 상태에서도 토큰 파일 기반 무프롬프트 자동 갱신을 보장한다.
  가드: `testDefaultTokenFileURLsIncludeCLIAndIDEPaths`·`testHasTokenFileReflectsDiskPresence`·`testRegisteredNamesCoverEveryProviderOverride`.

- **append-only SQLite watermark 루프를 프로바이더마다 복사하지 마라.** Cursor 와 Copilot 이
  같은 `didReset` / `highWater == 0` 규칙을 두 벌로 들고 있으면 한쪽만 고친 수정이 다른 쪽에 남는다
  (#157). 루프는 `scanIncrementalStores` 한 곳, 포맷만 콜백. 회귀는 공유 헬퍼 테스트 **그리고**
  Copilot-only / Cursor-only 각 경로(A\|\|B 의 B 단독)를 모두 밟아야 한다.
- **리뷰 라운드가 끝나지 않는 건 리뷰어 탓이 아니라 형제 인프라를 우회한 탓이다.** Aside 프로바이더는
  `LocalAdditionalUsageCache` 를 안 타고 리더를 직접 완결해서 독립 리뷰가 3라운드 이어졌다(2026-09-10):
  1라운드 파서·루트 스냅샷, 2라운드 0토큰 턴·실패를 `[]` 로 접기, 3라운드 세션 삭제 감소·영구 실패
  throw. 뒤의 두 라운드 지적은 앞 라운드 *수정*이 만든 것이고(아래 항목), 캐시를 탔으면 부류 자체가
  없었다. 규칙: 새 소스는 캐시 위에서 시작(`provider-extension.md`), 리뷰가 두 번째 라운드에서도
  medium 을 내면 개별 fix 를 멈추고 "형제와 다른 경로가 어디냐"를 먼저 묻는다.
- **실패 처리를 고칠 때는 소비자(`UsageStore.refresh`)의 세 가지 결과 처리를 먼저 읽는다.** throw →
  `failedIDs`/`lastErrorDescription` + `lastUpdated` 정지(앱 전체), nil → 스냅샷 제거("안 썼음"),
  enrichment OK=false → 이전 값 유지. Aside 에서 스킵을 `[]` 로 접어 BUSY 한 번에 탭이 사라지고
  주/월이 0 으로 덮였고(2라운드), "전부 실패면 throw" 로 고치자 `no such table` 같은 영구 조건이
  매 리프레시 throw 해서 다른 프로바이더 숫자는 갱신되는데 "Updated 5 hours ago" 가 굳었다(3라운드).
  최종 결정: 캐시 위의 로컬 소스 리더는 **throw 하지 않는다** — 못 여는/못 읽는 DB 는 스킵하고,
  전부 실패면 `[]` 를 돌려 `dedupKeepMax(existing + loaded)` 가 이전 값을 유지한다(캐시가 무효화될
  때까지 — Settings 저장·월 경계·재시작). 회귀 테스트는 **소스 텍스트가 아니라 캐시를 실제로
  통과**시킨다: `LocalAdditionalUsageCache(asideRootsOverride:clock:)` + `LocalAsideProvider(cache:)` 로
  30초 엔트리를 clock 으로 넘겨 두 번째 스캔이 정말 `existing` 과 병합하는지 본다(`AsideUsageTests`).
  소스 텍스트 검사로 병합을 "고정"했던 첫 버전은 리뷰에서 걸렸고, 행동 테스트로 바꾸자마자
  세션 삭제를 "DB 재생성"으로 오판하는 `MAX(id)` 리셋 감지 버그를 첫 실행에서 잡았다(2026-09-10).
- **이전 코드의 opt-in 플래그를 옮길 때 형제가 왜 안 켰는지 먼저 본다.** Aside 를 캐시로 옮기며
  원본의 `includeModels: true` 를 그대로 가져갔는데, `sessions.model` 은 세션의 *현재* 모델이라
  캐시가 다시 채워질 때마다(무효화·월 경계·재시작) 이전 턴 전부가 새 모델로 재분류된다. 이 옵션은
  per-turn 모델이 기록되는 Pi 만 켠다. 회귀: provider 경유 `fetchDaily()?.models == nil`.
- **파싱 뒤에 걸린 필터는 출력을 줄이지 일을 줄이지 않는다.** `modifiedSince` 가 호출부에선
  스캔 창처럼 보이지만, 행 watermark 가 있는 리더에서만 창이다. 통문서 저장(Kiro 가 대화 JSON 을
  제자리 재기록)은 창을 파싱 *뒤에* 적용해서 읽기·`jsonObject` 비용이 그대로다(실측 30×80턴:
  리턴 0건도 37ms). watermark 를 못 쓰면 싼 게이트는 파일 자신의 signature 다 — 이미 있는
  `LocalAntigravityUsageReader.signature` 를 재사용한다(`.db`/`.sqlite3` + `-wal`, `-shm` 제외).
  첫 스캔은 기록된 signature 가 없어 건너뛰지 않고, 실패한 open 은 슬롯을 차지하지 않는다.
  `.kiro` 캐시는 `existing + loaded` 를 병합하므로 빈 스캔은 캐시를 지우지 않는다.
  signature 는 process-lifetime 맵이 아니라 `Cached` 의 `kiroSignatures` 로 entries 옆에 둔다 —
  month-key 가 바뀌면 `previous` 가 nil 이라 skip 도 같이 죽는다. skip 이 `existing` 없이
  남으면 `[] + []` 로 주/블록 합계가 0 이 된다(#179). (#178)
- **외부 로그 포맷은 *상위 소스의 writer* 로 검증한다 — 내 픽스처는 증거가 아니다.** 새 프로바이더 파서를
  쓸 때 "이렇게 생겼을 것"으로 픽스처를 만들면 파서와 픽스처가 같은 오해를 공유해 테스트가 전부 통과하면서
  실사용은 0 을 표시한다(#133: 봉투 래퍼 키를 `update` 로 봤으나 실제는 `params`, `timestamp` 는 ISO 문자열이
  아니라 Unix `u64` 초 — 실제 라인은 한 건도 안 잡혔다). 순서: ① 업스트림에서 *쓰는* 코드(직렬화 구조체·serde
  계약 테스트)를 열어 키·타입·의미를 확정 ② 그 계약으로 픽스처 작성 ③ 가능하면 실파일 1건 캡처. 특히
   **같은 스펠링이 표면마다 의미가 다를 수 있다**(Grok `inputTokens`=캐시 포함 durable wire vs `input_tokens`=캐시
   제외 헤드리스 투영) — 별칭으로 합치면 캐시분을 두 번 빼거나 두 번 더한다.
- **외부 도구의 새 저장 테이블은 기존 테이블과 공존할 수 있다 — V2 writer 를 확인한다.** OpenCode V2 는
  assistant 사용량을 `session_message` 에 쓰고, 이전 `message` projection 만 읽던 PokeTokenBar 는 업데이트 뒤
  새 세션 사용량을 놓쳤다. 예전 테스트는 `message` 만 만든 fixture 였기 때문에 파서 회귀로 보이지 않았다.
  V2 에선 indexed `time_created` 로 최근 assistant 행을 읽고, nested `model` 과 분리된 `reasoning` 을 매핑하며,
  두 세대 테이블을 합쳐도 message ID 로 dedup 한다. 외부 도구의 저장 형식이 바뀌면 예전 projection 이 남아
  있다는 이유로 새 writer 도 계속 그 테이블을 채운다고 가정하지 않는다. 가드:
  `testOpenCodeReadsV2SessionMessagesAndMergesLegacyUsage` — 두 테이블 동시 존재, 새 V2 assistant 형식,
  비사용자 데이터 행 제외, reasoning 합산, V1 이력 병합을 함께 고정한다.
- **스토리지 컷오버는 옛 파일명만 보면 커스텀 루트도 0이다.** 업스트림이 `data.sqlite3` 에 쓰기를
  멈추고 `~/.kiro/sessions` JSONL 로 옮겼는데, 리더가 루트마다 sqlite 만 열면 Settings 의
  `~/.kiro` 추가 폴더가 no-op 가 되고 최근 사용량이 0 으로 보인다(#236). 규칙: ① 기본 루트 목록에
  *새* 레이아웃 경로를 넣는다 ② 커스텀 루트는 레이아웃으로 분류해 스캔한다(`data.sqlite3` 존재 여부로
  폴더를 버리지 마라) ③ 옛 스토어는 폴백으로 남긴다 ④ 픽스처는 writer 계약(실파일에서 뽑은
  envelope — tokscale/codeburn 의 Kiro 파서 테스트). 같은 파일에 크레딧 필드가 있어도 달러가 아니면
  `reportsCost` 를 켜지 마라. 가드: `testExtraRootFindsJsonlSessionsWithoutSqlite`·
  `testCliJsonlSessionIsReadFromWriterShapedEvents`·`testV3MessagesJsonlSessionIsRead` —
  JSONL 스캔을 끄면 이 셋이 빨개져야 한다(헬퍼 복사본이 아니라 프로덕션 `kiroEntries`).
- **A valid event envelope does not guarantee complete content-block coverage.** Kiro CLI
  2.25.0 JSONL contains `toolUse.data.input`, `toolResult.data.content` (nested `text`/`json`),
  and `thinking.data.text`, but the reader accepted only `kind=text`. Tool-heavy sessions
  therefore lost both current content and the history resent in later turns. Existing CLI
  fixtures contained only text; the separate v3 tool-call test did not exercise this path.
  Dispatch known block kinds, reusing the existing JSON-value byte estimate for arguments
  and JSON results. Do not traverse the entire event: IDs, thinking signatures/redacted data,
  images, and the duplicate `ToolResults.data.results` bookkeeping are not additional text.
  `KiroContentBlockTests` uses synthetic writer-shaped blocks to cover input/output routing,
  tool-only responses, UTF-8/nested JSON, cross-day history, Clear, late-result rescans and
  keep-max deduplication. Kiro's entries/signatures are memory-only, so no disk-cache version
  changes are needed. This fixes missing content, not the estimator's existing limitations:
  bytes/4 and per-prompt history are not authoritative per-request/billed token counts.

- **Antigravity의 생성 시각은 `gen_metadata` 한 곳에 고정돼 있지 않다.** 구 포맷은
  `chat_start_metadata.created_at`에 시각을 넣지만, 현재 포맷은 그 필드를 비우고 `steps.metadata`에
  타임스탬프를 둔다(`8 finished_at`, 없으면 `1 created_at`). 토큰 필드는 유지되므로 `gen_metadata`만
  읽으면 오늘 사용량이 통째로 `nil`이 된다. 연결은 네 단계다: 구 포맷의 직접 시각 → `response_id`
  1:1(`steps.metadata` 의 `9.11`) → 같은 `execution_id`(`12`) 안에서의 등장 순서 → 스토어 mtime.
  **행 순서(`idx`)로 잇지 마라** — `gen_metadata.idx` 는 자기만의 조밀한 수열이라 같은 대화 안에서도
  `steps.idx` 와 분 단위로 어긋난다. mtime 이 최후수단인 이유는 스토어 하나에 값이 하나뿐이라
  대화의 앞선 날들을 마지막 기록일로 끌어오기 때문이다(실측: 신포맷 스토어 10개에서 11,523,909 토큰이
  하루 뒤로 이동하고 원래 날짜는 0이 됐다).
  **`steps` 는 종류를 가리지 않고 전부 읽는다** — 쿼리에 `step_type` 조건이 없다. `execution_id` 를 가진
  행은 generation 이 아니어도 순서 대응 후보 목록에 들어가므로, 3단계는 그 실행의 다른 step 시각을
  집어갈 수 있다(합성 스토어로 확인). 실제 스토어에서 이 혼입이 얼마나 되는지는 **아직 측정되지 않았다** —
  근거는 `created_at` 이 남아 있는 스토어와 대조해 ~2분 이내라는 것뿐이다. 좁히려면 `step_type` 값을
  실데이터로 먼저 확정하라: 테스트 픽스처의 `steps` 에는 그 컬럼 자체가 없어, 실측 없이 조건만 넣으면
  스토어를 통째로 못 읽는 쪽으로 무너진다. 회귀 가드는
  `testCurrentGenerationFormatUsesStepMetadataTimestamp`·`testTheJoinIsTheExecutionIdAndNotTheRowIndex`·
  `testStepTimesAreHandedOutInOrderWithinAnExecution`·`testStoreMtimeRemainsTheLastResort`.
- **usage 필드 이름만 보고 버킷을 합치지 마라 — 상위 writer/type 계약의 포함 관계를 확인한다.** Pi의
  `reasoning` 은 별도 output이 아니라 `output`의 부분집합인데 Gemini 원본의 별도 `thoughts` 처리와 같은
  방식으로 더하면 실사용량이 두 번 집계된다. 반대로 provider가 `thoughts`를 아직 output에 접지 않았다면
  빼면 안 된다. 회귀 픽스처는 `input + output + cacheRead + cacheWrite == totalTokens` 같은 **writer의
  불변식**을 함께 고정하고, 매핑을 고치면 해당 provider cache parser version을 올려 기존 blob도 재파싱한다.
- **breakdown 이 비고 `total` 만 남은 이벤트는 "무조건 total 신뢰"도 "무조건 0"도 틀리다.** Codex
  `last_token_usage` 가 성분 전부 0 이면서 `total_tokens` 만 채운 턴이 있다(#278, ~2.5%). 그 total 이
  세션 전체와 같거나 cumulative 도 total-only 이거나(또는 직전 대비 cumulative.total 이 증가)하면
  실사용이라 Entry 에 넣어야 하고, fork post-replay 의 zero-context 턴
  (`Fixtures/CodexFork/child.jsonl` L11: cumulative 성분은 채워져 있고 last.total 만 고아)은
  cumulative 성장에 안 들어가므로 0 으로 남겨야 한다. 가드:
  `testCodexTotalOnlyLastUsageCountsWhenItMatchesSessionTotal`·
  `…WhenCumulativeIsAbsent`·`…WhenCumulativeGrew`·
  `testCodexUnchangedCumulativeWithDifferentLastVectorIsPreserved`·
  `testCodexManualForkFixtureKeepsOnlyPostReplayUsage`. 매핑 변경 시 `codexParserVersion` 을 올린다.
- **패밀리 단가 폴백은 "같은 패밀리 = 같은 네 단가"가 깨지는 순간 틀린다.** Fable 5.1 은
  input/output/cache-write 는 Fable 5 와 같고 cache-read 만 $1.00 → $0.25 로 바뀌었는데,
  `contains("fable")` 폴백이 Fable 5 단가를 적용해 캐시 위주 세션 비용을 4× 로 부풀렸다(#277).
  패치·마이너가 단가 한 칸만 바꿀 수 있으면 **정확 매칭 행을 표에 추가**하고, 폴백이 우연히 맞는
  모델(예: `claude-opus-5` → opus 폴백)은 건드리지 않는다. 가드: `testPricingExactAndFallbackAndZero`
  의 `claude-fable-5-1` cache-read $0.25 단언.
  Fable 5.2 (2026-11-10): a new exact model ID had no row, so costs were unavailable.
  Existing tests only enumerated earlier releases. `testFable52StandardRatesAndUsageCost`
  fails without the row and checks all four official rates, normalized IDs, and the daily
  cost text with mixed cache usage. The known-model list now includes `claude-fable-5-2`;
  unknown future Fable IDs still remain unpriced. No family fallback is introduced.
- **폴백을 제거하는 것은 그 폴백이 덮던 *모든 입력*에 대한 동작 변경이다 — 지우기 전에 그 입력을 열거하라.**
  #289 가 `contains("opus")` 류 패밀리 폴백을 없앨 때(그 자체는 #277 때문에 옳다) 폴백으로만
  가격이 매겨지던 `claude-opus-5`·`claude-sonnet-5` 의 정확 매칭 행을 넣지 않아, 현행 세대 Claude
  사용량 전체가 `estimatedCost == nil` → `CostCoverage.unavailable` → 비용란이 "계산 불가" 로
  비었다(#303, v2.5.4 로 출시됨). 바로 위 항목이 "폴백이 우연히 맞는 모델은 건드리지 말라" 고
  경고해 뒀는데도 폴백만 지워졌다. 규칙: 폴백 삭제 PR 은 **삭제 전 그 폴백에 걸리던 모델 식별자를
  실제 로그에서 grep 해 열거하고**, 각각에 정확 매칭 행을 같은 커밋에 추가한다.
- **"미지 입력 → nil" 을 단언하는 테스트는 신규 현행 모델이 미지로 떨어지는 순간 결함을 *정답으로
  고정한다*.** #289 는 `XCTAssertEqual(ModelPricing.rate(for: "claude-opus-5"), .zero)` 를 남겼고
  (`testPricingExactAndFallbackAndZero`), 그래서 스위트는 #303 을 잡기는커녕 초록으로 보증했다.
  line coverage 도 무력하다 — `.unavailable` 분기는 기존 테스트가 이미 실행하므로 게이트를 통과한다.
  대칭 가드가 필요하다: 미지 이름이 값을 빌리지 않는지(`testUnknownNamesNeverBorrowFamilyPrices`)
  **와** 실제로 로그에서 읽히는 현행 식별자가 전부 가격을 갖는지
  (`testModelsReadFromProviderLogsAreAllPriced`) 를 둘 다 단언한다. 미지로 남겨 두는 단언에는
  **아직 출시되지 않은** 이름만 쓴다(`claude-opus-6`), 현행 세대 이름은 절대 쓰지 않는다.
- **새 provider를 추가할 때 reader/cache만 연결하면 Settings의 custom-root contract가 조용히 빠진다.** `CustomScanRoots`는
  provider별 `curatedRoots(for:)`와 실제 reader의 `CustomScanRoots.storedValue(for:)` 조회를 모두 registry로
  취급한다. Pi 추가 때 reader/cache/provider는 등록했지만 이 두 지점을 빠뜨려 CI의
  `testEveryRegisteredProviderConsultsItsOwnCustomScanRootsKey`가 `pi`만 잡았다. 회귀는 provider id 전체를
  소스 스캔하는 테스트를 유지하고, 새 provider마다 curated default와 runtime union을 함께 추가한다.
- **사용량 소스의 "복사·재기록" 경로를 먼저 찾아라 (이중집계·재날짜화).** 세션 fork·재생·서브에이전트는 같은
  지출을 여러 파일에 남기거나 시각을 다시 찍는다. 규칙: ① dedup 키는 *턴 자체* 의 전역 유일 id(파일·세션 경로를
  섞지 마라 — 복사본이 별건이 된다) ② 시각은 *기록* 시각이 아니라 *턴* 시각(fork 는 봉투 timestamp 를 새로
  찍는다 → 주/월 합계가 포크 시점으로 몰린다) ③ 부모에 접혀 들어오는 자식(서브에이전트) 세션은 제외.
  다중 계정 귀속에서는 dedup 된 턴이 발견된 **모든 세션 id를 보존**하고, 턴 시각 이전의 프롬프트가 있는
  원본 세션을 우선한다. 분기 세션의 미래 프롬프트로 과거 턴을 귀속하지 않는다. 회귀 가드는 같은 턴의
  원본·분기 복사본을 양쪽 입력 순서로 넣어 합계 1회와 동일한 원본 계정 귀속을 함께 단언한다.
- **로그 루트는 한 곳이 아니다.** Claude 사용 로그는 CLI 기본 위치 말고도 `CLAUDE_CONFIG_DIR`(콤마 다중),
  XDG 스타일 `~/.config/claude/projects`, 그리고 Claude Desktop 임베디드 세션(`local-agent-mode-sessions`/
  `claude-code-sessions` 아래 세션마다 자체 `.claude/projects`)에 남는다. 루트 추가는
  `LocalUsageReader.claudeProjectRoots` 한 곳에서만 한다. 임베디드 루트 탐색은 `.claude` 가 **hidden** 이라
  `skipsHiddenFiles` 를 켜면 조용히 0건이 된다 — 회귀 가드
  `testEmbeddedRootsFindHiddenClaudeProjectsDirs` 가 그 브랜치를 밟는다.
- **커스텀 스캔 루트는 기본 루트에 더하기만 한다.** 사용자가 지정한 조상 경로(`~`, 홈 폴더)를
  `normalizedRoots` 에 넣으면 짧은 쪽이 이기고 기본 `~/.claude/projects` 가 접혀 사라진다.
  `jsonlFiles` 는 `skipsHiddenFiles` 를 쓰므로 살아남은 `~` 은 `.claude` 아래로 내려가지 않고
  합계가 조용히 0 이 된다(#162-B). 가드: `testAncestorCustomRootDoesNotEvictCuratedDefault`.
  `skipsHiddenFiles` 자체는 건드리지 않는다. 저장 키는 `customScanRoots.<providerID>` —
  공용 키에 Claude 전용 값을 넣으면 일반화할 때 마이그레이션이 생긴다(#162-C, #177).
  조상 판정은 `extra + "/"` 접두사만으로 부족하다 — 커스텀이 `/` 이면 접두사가 `"//"` 가 되어
  기본 루트를 안 접는 대신 **디스크 전체를 스캔**한다. `/` 는 모든 경로의 조상으로 취급하고 버린다.
  Codex 세션-id 인덱스는 **모든 루트를 모은 뒤에** 한 번만 prune 하고, parent-closure 도
  루트 합집합 위에서 한 번만 확장한다. 루트마다 확장하면 커스텀 폴더의 fork 가
  `~/.codex/sessions` 의 부모를 못 보고 replay 를 이중 집계한다.
  OpenCode/Hermes/Cursor/Copilot/Kiro 의 30초 엔트리 캐시는 저장 시 `invalidateScanCache` 로
  비운다 — Claude 의 300초 루트 캐시만 비우면 추가 폴더가 TTL 동안 안 보인다.
- **GUI 앱은 셸 환경을 상속하지 않는다 — 환경변수로 설정되는 경로는 셸에 물어봐야 한다.** Finder/launchd 로
  뜬 `.app` 의 `ProcessInfo.processInfo.environment` 에는 `~/.zshrc` 의 export 가 없다. 그래서
  `CLAUDE_CONFIG_DIR` 같은 값을 프로세스 환경에서만 읽으면 **CLI·`swift test` 에서는 통과하고 배포된 앱에서만
  0 을 표시**해 재현이 안 된다. 레포에 이미 같은 부류의 해법이 있다(`BinaryLocator.shellResolve` 가 PATH 때문에
  `zsh -ilc` 를 띄운다) — 새 환경변수도 `BinaryLocator.shellEnvironmentValue` 로 조회한다. 단 셸 spawn 은
  실측 ~0.44s 라 **프로세스 생애 1회만**(`static let` lazy) 캐시하고, 주기적으로 갱신되는 캐시(TTL)에 묶지 마라 —
  그 값을 안 쓰는 대다수 사용자까지 갱신마다 비용을 문다.
- **위 규칙이 문서에만 있으면 다음 프로바이더가 그대로 어긴다 — 조회 지점을 하나로 모으고 테스트로 막아라.**
  실제로 그렇게 됐다: 규칙을 적어 둔 뒤 추가된 `OPENCODE_DATA_DIR`·`HERMES_HOME`·`COPILOT_HOME`·`GROK_HOME`
  네 개가 전부 `ProcessInfo.processInfo.environment` 직독으로 들어왔고, 해당 사용자는 배포된 앱에서만 조용히
  적은 숫자를 봤다. 원인은 구현이 아니라 **강제 수단의 부재**다 — 산문 규칙은 새 파일을 리뷰할 때만 작동한다.
  이제 조회는 `UsageEnvironment` 한 곳이고(이름은 `UsageEnvironment.names` 에 추가),
  `testNoProviderReadsUsageLocationEnvDirectly` 가 `Sources/` 를 스캔해 직독 지점을 실패시킨다(허용 목록은
  사용자 override 가 아닌 것만 — `SHELL`·`PTB_STATE_DIR` 등). 조회는 **이름 수와 무관하게 spawn 1회**로 묶는다
  (`shellEnvironmentValues`) — 이름마다 띄우면 프로바이더가 늘수록 기동이 그만큼 느려진다.
  프로세스 환경에 전부 있으면 셸을 아예 안 띄우는 분기도 함께 가드한다(`…SkipsShellLookup`).
  `export FOO=` 처럼 **빈 값은 미설정으로** 취급한다 — 값으로 받으면 없는 경로를 스캔하고 조용히 0 이 된다.
  **`UsageEnvironment.value("X")` 만 있고 `names` 에 `X` 가 없으면 영원히 nil 이다.** Kiro 는
  `environmentPaths("KIRO_CLI_HOME")` 로 읽고 있었는데 이름이 레지스트리에 없어, 셸에 export 해 둔
  값이 GUI 앱은 물론 프로세스 환경에서도 안 보였다. 같은 스윕에서 `CURSOR_DATA_DIR` 도 같은 구멍.
  가드: `testSourceLiteralEnvKeysAreAllRegistered` 가 Sources 의 `environmentPaths("X")` /
  `UsageEnvironment.value("X")` 리터럴을 `names` 와 대조한다(#236).
- **디렉터리 탐색은 깊이만 막으면 폭이 안 막히지만, 이름 기반 가지치기는 더 위험하다.** 깊이 가지치기는
  `> maxDepth` 가 아니라 `>= maxDepth` 에서 걸어야 한 단계 더 내려가지 않는다(전자는 상한+1 까지 방문).
  깊이 상한은 **실제 레이아웃 깊이를 테스트로 고정**하고 여유를 둔다 — 경계에 붙여 두면 상위 소스가 한 단계
  중첩하는 순간 조용히 0건이 된다(`testEmbeddedRootsDepthBoundaryMatchesRealLayoutWithHeadroom`).
  **이름으로 가지치는 목록에는 사용자 작업 트리가 될 수 있는 이름을 절대 넣지 마라** — 이름 하나가 *조상*
  으로 걸리면 그 아래 전부가 사라진다. 실측 회귀: 폭을 줄이려고 `uploads`·`outputs`·`build`·`target` 을
  넣었는데, `uploads`·`outputs` 는 실제 세션 레이아웃에 존재하는 디렉터리고 그 안에서 돌린 Claude 세션은
  정당한 루트다 → 원래 고치려던 "조용한 0건"을 그대로 재생산했다. 목록은 패키지·VCS 내부처럼 사용자 코드가
  아닌 것만(`node_modules`·`.git`·`venv`·`.venv`) 두고, 폭 제어의 주 수단은 깊이 상한으로 둔다.
- **가지치기·필터 테스트는 양방향으로 단언하라.** "제외돼야 할 것이 제외됐나"만 보면 "포함돼야 할 것이 함께
  잘렸나"를 못 잡는다. 위 회귀가 정확히 그렇게 통과했다 — `testEmbeddedRootsDoNotDescendIntoBulkDirectories`
  는 `node_modules` 가 잘리는 것만 확인했고, 같은 목록이 정당한 루트를 자르는 건 아무도 안 봤다. 짝이 되는
  가드가 `testEmbeddedRootsFindRootsUnderWorkDirectoryNames` 다.
- **락을 쥔 채 외부 프로세스를 기다리지 마라.** 캐시 갱신 락 안에서 로그인 셸 spawn(최대 8초 대기)이나
  파일시스템 전체 탐색을 하면, `UsageStore` 가 taskGroup 으로 병렬 fetch 하는 다른 프로바이더까지 그 뒤에
  줄 선다. 결과가 idempotent 하면 **계산은 락 밖에서** 하고 락은 필드 대입에만 쥔다(경합 시 중복 계산이
  블로킹보다 낫다).
- **자식 프로세스 출력은 드레인하되, 드레인에 별도의 짧은 상한을 두지 마라.** 파이프 버퍼(64KB) 데드락을
  막으려 백그라운드 드레인으로 바꾸면서 세마포어에 2초 상한을 걸었더니, **종료를 무한정 기다리던 이전 동작에서
  값을 얻던 경우가 nil 이 됐다**(실측 회귀). 셸이 exit 해도 rc 가 띄운 백그라운드 잡(zsh-async·zinit turbo 등)이
  stdout write end 를 쥐고 있으면 EOF 가 늦게 온다 — 드레인은 **전체 타임아웃의 남은 예산**을 줘야 한다
  (실측: 고정 2초 → nil / 남은 예산 → 4.03초에 값). 그리고 포기할 땐 `handle.close()` 로 리더를 깨워라 —
  안 닫으면 `readDataToEndOfFile` 에 박힌 워커 스레드가 호출마다 하나씩 영구히 쌓인다(재시도가 타이머로
  반복되는 상주 앱에서는 하루 수백 개).
- **두 개의 완화책을 동시에 바꾸면 각각은 옳아도 조합이 회귀가 된다.** 이름 가지치기 목록을 줄이면서(정확성)
  깊이 상한을 함께 올렸더니(여유) 열거량이 수백 배로 뛰었다 — 각 변경은 단독으로는 무해했고, 폭을 잡던 것이
  이름 목록이었는데 그걸 줄이는 순간 깊이가 유일한 제어가 됐기 때문이다. 완화책을 조정할 땐 **어느 쪽이 실제로
  비용을 잡고 있었는지 측정**하고 한 번에 하나씩 바꾼다. 최종값은 측정으로 정한다(실측: 깊이 6=놓침,
  7=전부 찾음·방문 100, 8·9=방문 그대로 → 7 이 "놓치지 않는 최소값이면서 비용이 안 느는 지점").
- **`precondition` 은 릴리스 빌드에서도 앱을 죽인다 — 테스트 전용 시임을 지키는 데 쓰지 마라.** 잘못 써도
  결과가 "테스트가 엉뚱한 대상을 본다"에 그치는 실수를 SIGTRAP 으로 키운다(`-Ounchecked` 아니면 안 사라짐).
  도달 불가한 곳이면 더더욱 값이 없다. 우선순위를 주석으로 적거나, 애초에 잘못 쓸 수 없는 시그니처로 바꿔라.
- **하위 레이어 호출이 비싼 초기화를 트리거하지 않는지 보라.** 안내 문구 하나를 고르려고 부른 함수가
  `static let` 첫 접근 → 로그인 셸 spawn 을 유발해, 자동 폴링 경로의 actor 를 수백 ms~수 초 막을 수 있다.
  값이 필요한 쪽(그 값을 실제로 쓰는 경로)에서 초기화를 트리거하고, 부수적 분기에서는 싼 소스
  (`ProcessInfo.environment`)만 본다.
- **유닛 테스트가 로그인 셸을 띄우면 hermetic 하지 않다.** 프로덕션 진입점(`claudeProjectRoots`)을 테스트에서
  직접 부르면 개발자의 `.zshrc` 가 실행되고, 그 기기에 `CLAUDE_CONFIG_DIR` 이 export 돼 있으면 결과가 달라진다.
  주입 시임(`computeClaudeProjectRoots(configDirValue:home:)`)으로 판정하고, 실환경 확인은 일회성 프로브로
  분리한다.
- **경로 dedup 은 심볼릭 링크를 풀고 대소문자를 무시해야 한다.** `standardizedFileURL` 은 `..`·`.` 만 정리하고
  링크는 그대로 둔다. `~/.config/claude` → `~/.claude` 링크 같은 구성에서 같은 트리를 두 번 열거·파싱하게 된다
  (합계는 전역 dedup 이 지키지만 스캔 비용과 캐시 blob 은 두 배). `resolvingSymlinksInPath()` 로 풀고
  비교 키는 소문자로 — macOS 기본 APFS 는 대소문자를 구분하지 않는다.
- **테스트 시임이 프로덕션 브랜치를 단락시키지 않는지 확인하라.** 다중 루트 순회를 넣고 시임은 단일 루트만
  받게 두면(`claudeRoot.map { [$0] }`) 기존 테스트 전부가 루프를 1회로 단락시켜, 실제로 도는 코드는 무테스트로
  남는다. 새 브랜치를 만들면 **그 브랜치를 밟는 시임**을 같이 만든다(`LocalUsageCache(claudeRoots:)` +
  `testMultipleRootsAreScannedAndDedupedAcrossRoots`, 단일 루트 대조군 포함).
- **파일 밖 상태에 의존하는 판정을 파싱 캐시 안에서 하지 마라.** `LocalUsageCache` blob 은 그 파일의
  `(path, mtime, size)` 로만 무효화된다. 옆 파일(예: Grok `summary.json` 의 `session_kind`)로 결정되는
  포함·제외를 파서 안에서 하면, 근거가 나중에 바뀌어도 파일이 안 바뀌어 판정이 영구히 굳는다. 그런 판정은
  파일 선택 단계(`collect(include:)`)에 둬 매 새로고침 재평가되게 한다.
- **캐시를 붙이는 순간 "다음 새로고침이 다시 읽는다"가 공짜가 아니다.** 부분 읽기(SQLITE_BUSY·손상 페이지)를
  버리는 가드는 **재시도가 실제로 오는 경우에만** 가드다. TTL 시절엔 만료가 재시도를 보장했지만
  `(path, mtime, size)` 키로 바꾸는 순간 그 보장이 사라진다 — 실패 결과를 *현재* signature 아래 blob 으로
  넣으면 파일이 가만히 있는 한 그 소스는 영구히 "사용량 없음"으로 읽힌다. 규칙: ① 읽기 결과를 `[]`·`nil` 로
  접지 말고 **실패와 빈 값을 구분하는 값**으로 돌려라(`LocalAntigravityUsageReader.ConversationRead`)
  ② 일시적 실패는 캐시에 **쓰지 말고** 이전 blob 을 *옛 signature 그대로* 이어받아 다음 스캔이 다시 읽게
  하라 ③ 영구적 사실(기대 테이블이 아예 없는 파일)만 빈 값으로 캐시한다 — 안 그러면 대화가 아닌 DB 를 매
  새로고침 재오픈한다. 같은 이유로 **창(window) 필터를 캐시 단위 안에 굽지 마라**: blob 은 그 창보다 오래
  살아서 다음 날 조용히 행이 빈다. 캐시는 무필터로 담고 조립 시점에 좁힌다(`assemble(_:since:)`).
  회귀 가드: `testIncompleteScanKeepsThePreviousRowsUnderTheirOldSignature`·
  `testUnreadableStoreIsNotCachedAsAnEmptyConversation`·`testDatabaseWithoutTheExpectedTableIsCachedAsEmpty`.
- **캐시 무효화 키에 *내 읽기가 건드리는 파일*을 넣지 마라.** WAL 의 `-shm` 은 읽기 전용 커넥션도 read mark 를
  쓴다. 키에 넣으면 스캔이 방금 쓴 blob 을 그 스캔 자신이 무효화해 **히트율이 영구히 0** 이 된다 — 교체하려던
  TTL 보다 나쁘다. 커밋은 `.db`(체크포인트)나 `-wal`(append) 에 반드시 남으므로 키는 그 둘의 최신 mtime +
  크기 합이면 충분하고, 같은 이유로 창 판정에도 `-shm` 은 무의미하다(그것만 새롭다 = 누가 *읽었다*).
  그리고 **stat 은 읽기 앞에서** 한다 — 뒤에서 하면 읽는 중에 들어온 커밋이 이미 최신처럼 보이는 signature 에
  굳어 영영 안 읽힌다. 회귀 가드: `testShmChurnDoesNotInvalidateTheBlob`·`testWalCommitInvalidatesTheBlob`.
- **실패가 흔적을 안 남기면 "안 썼음"과 구분되지 않는다.** 외부 소스 리더가 실패를 `[]`/`nil` 로 접으면 사용량
  0 과 같은 값이 된다. 프로바이더별 탭이 붙은 뒤엔 숫자가 조금 낮은 정도가 아니라 **탭이 통째로 사라진다**
  (`UsageStore` 는 `today != nil` 이거나 활성 블록이 있을 때만 스냅샷을 만든다). 로그를 남기되 세 가지를 지켜라:
  ① **판정은 순수 함수로 분리** — `AppLog.write` 는 `AppEnv.isBundledApp` 가드로 xctest 에서 조기 return 하므로
  로그 파일을 보는 테스트는 아무것도 커버하지 못한다(§알림의 같은 규칙). ② **양을 묶어라** — 읽을 수 없는
  소스는 매 새로고침 다시 읽히므로(기본 2분 = 720회/일) 대상마다 한 줄이면 2MB 로그가 하루에도 여러 번
  회전해 크래시 이력을 밀어낸다. 스캔당 상위 N개만 이름을 남기고 나머지는 개수로 접는다. ③ **영구적 사실은
  로그하지 마라** — "이 파일엔 그 테이블이 없다"는 바뀌지 않으므로 영원히 반복된다.
  회귀 가드: `testIncompleteScanDropsTheConversationAndNamesTheReason`·`testLossLogNamesAFewStoresAndCountsTheRest`·
  `testDatabaseWithoutTheExpectedTableIsNotReportedAsALoss`.
- **크기 상한이 없는 사용자 파일을 통째로 읽지 마라.** `String(contentsOf:)` 가 파일 크기만큼, 뒤따르는
  `split` 이 다시 그만큼 저장소를 만든다. 라인 단위 `autoreleasepool`(#94)은 `JSONSerialization` 객체는
  배출해도 **원본 문자열과 split 저장소는 못 놓는다** — 실사용에서 21 GiB Codex rollout 하나가 앱 풋프린트를
  20 GiB 까지 밀어올렸다. 전환은 `FileHandle` 청크 스트림(`forEachCodexLine`)이고 두 가지가 핵심이다:
  ① **개행 분할은 바이트 `0x0A` 로** — UTF-8 연속 바이트는 모두 ≥`0x80` 이라 개행이 멀티바이트 시퀀스
  안에 들어갈 수 없어 청크 경계에서 문자가 깨지지 않는다. ② **청크마다 `autoreleasepool` 경계를 둔다** —
  `FileHandle` 이 bridge 한 `Data` backing 이 바깥 풀까지 살아남아, 청크가 작아도 파일 전체를 읽을 때까지
  RSS 가 누적된다. #94 에서 "스트리밍이 오히려 메모리를 악화시켰다"고 판정한 원인이 이 경계 부재였다 —
  **그 판정을 근거로 스트리밍 자체를 배제하지 마라.** 실측(실기기 rollout 59개·201MB·최대 103MB, release):
  peak RSS 416→66 MiB, 파싱 14.25→2.16s, 엔트리 출력은 바이트 동일. **prefilter 는 표현에 달렸다** —
  `String.contains` 는 grapheme 스캔이라 넣으면 느려지고, 같은 판정을 `Data.range` 바이트 탐색으로 하면
  이득이다("파싱 줄 수를 줄이면 빨라진다"가 표현에 따라 참·거짓이 갈리는 자리). 아직 통째로 읽는 곳:
  `parseClaudeFile`·`parseGrokFile`(`String(contentsOf:)`), `parseGeminiFile`(`Data(contentsOf:)`).
  **의도적 보류다** — 근거 없는 일괄 전환은 #94 를 반복하므로 프로바이더별 실측 뒤에 바꾼다. 도달 가능한
  부류이긴 하다(실기기 Claude jsonl 863개, 최대 90MB). 회귀 가드: `CodexLargeRolloutPerformanceTests` —
  **opt-in(`POKETOKENBAR_RUN_LARGE_PERF=1` / `scripts/perf-codex-large-rollout.sh`)이라 CI 는 돌리지 않는다.**
  자동으로 막히지 않으므로 이 부류를 건드리면 직접 돌린다. (#184)

- **2단계 갱신에서 파생 상태는 그 값을 *채우는* 단계 뒤에 기록한다.** 사용량 요약의 일별 원장을
  `snapshots = newSnapshots`(phase 1) 직후에 저장했더니, `monthDaily` 는 `fetchEnrichment`(phase 2)
  에서만 채워져 **설치 후 첫 갱신이 통째로 빈 요약**을 만들었다. 두 번째 갱신부터는 phase 1 이 이전
  스냅샷의 `prevMonthDaily` 를 이어받아 우연히 채워지므로, 단위 테스트도 손으로 앱을 열어보는 확인도
  통과한다 — 틀리는 건 첫 갱신 한 번뿐이라 눈에 띄지 않는다(개발 앱 defaults 에 키가 안 생긴 걸 보고
  발견). refresh 파이프라인에 새 파생 상태를 붙일 땐 그 입력이 phase 1/2 중 어디서 채워지는지 먼저
  확인하고, 회귀 가드는 **첫 refresh 한 번**으로 검증한다(`testTheFirstRefreshAlreadyFillsTheLedger`).
- **"없음"을 0 으로 접는 파서는 옵셔널 폴백을 죽인다 — Cursor 페이지네이션.** `hasNextPage(totalCount: Int?)`
  는 총계가 없으면 "꽉 찬 페이지면 계속" 으로 폴백하도록 짜였지만, 호출부가 `intValue(object["totalUsageEventsCount"])`
  를 넘겨 키가 없을 때 `nil` 이 아니라 `0` 이 들어갔다 → `page * 100 < 0` 이 거짓이라 1페이지(100건)에서
  멈추고 나머지 이벤트를 조용히 버렸다. 응답 키 자체를 세 가지(`usageEventsDisplay`/`usageEvents`/`events`)로
  받는 코드라 메타데이터 부재는 설계상 가정된 입력이다.
  **왜 못 걸렀나:** 폴백 테스트(`testHasNextPageWithoutMetadataKeepsPaginatingWhileFull`)가 `hasNextPage` 를
  직접 `totalCount` 생략으로 불러 통과했다 — 실제 루프는 그 인자를 항상 채워 넘기므로 *다른 경로*로 통과한
  false confidence.
  **수정:** `optionalIntValue` — 키 부재·NSNull·파싱 불가면 `nil`.
  **회귀 가드:** `testFetchFilteredEventsWithoutAnyPaginationMetadataKeepsPaginatingWhileFull` 가
  `fetchFilteredEventsForTesting` 으로 루프 전체를 돈다(총계 없음/있음 둘 다). 수정 전 `[1]`·100건으로 실패 확인.
  **스윕:** 이 파일의 다른 `intValue` 호출은 토큰 수라 0 이 올바른 기본값이다.

- **한도 창 구성은 플랜마다 다르다. 특정 창이 항상 온다고 가정하지 않는다.** Ultra 플랜은 5시간 세션 한도를
  없앴고, `oauth/usage` 는 `five_hour: null` 과 주간 창(`seven_day`, `limits[].weekly_all`)만 보낸다
  (2026-10-31 관측). 메뉴바는 Claude 대표 %를 `status.fiveHour` 로 고정해, 주간 66%가 있는데도 Claude 항목이
  통째로 사라졌다. Codex 는 창 길이와 무관하게 `primary` 를 써서 주간 창 하나뿐인 Pro 계정도 정상 표시됐다.
  **왜 못 걸렀나:** 메뉴바 테스트 픽스처가 전부 5h 창을 넣었고, #327 의 다중 계정 테스트는 "주간만 있으면 메뉴바에
  Claude 없음"을 오히려 기대값으로 고정했다. → 좁은 표면의 대표 창 선택은 `LimitStatus.headlineWindow`
  (5h 우선, 없으면 주간) 한 곳에서 하고 메뉴바는 그것만 읽는다. 팝오버 행·알림·캔디·경고는 이미 창별로
  nil 을 견딘다(스윕 완료). 회귀 가드: `UsageStoreTests.testMenuShowsTheWeeklyLimitWhenThePlanHasNoSessionLimit`·
  `testMenuPrefersTheSessionLimitOverTheWeeklyOne`·`testHeadlineWindowPicksTheSessionThenTheWeeklyWindow`,
  `AdditionalClaudeAccountsTests.testTheMenuToolTipOnlyNamesAnAccountBehindAShownPercentage`.

## 빌드·도구체인

- **Choice deadlines must count commitments, not only reveals.** The guest commits a choice
  before the host chooses, but reveals it only after the host requests it. Counting reveals
  classified a ready guest as absent when the host timed out. Previous turn tests always chose
  both sides and never exercised this reachable intermediate phase. The deadline now checks
  committed players; its outcome test covers each missing player, both absent, and one-sided
  forced replacement requests. Sweep protocol phase transitions before treating deferred data
  as a missing action.

- **Engine unit tests do not validate the native decoder contract.** The first battle bridge
  used `pokemon.shiny`, but the simulator stores that flag on `pokemon.set.shiny`. JavaScript
  silently omitted the undefined field from JSON, so engine-only stats tests passed while the
  Swift `BattleCombatant` decoder rejected the very first team-preview frame. Emit an explicit
  boolean from the set and run both real-subprocess Swift client tests and engine tests in the
  gate. `BattleTests.testSinglesAndDoublesAcrossTwoClientsKeepCurrentStatsAndResolveTurns`
  exercises the actual preview and battle frames in both modes, rather than decoding a manually
  fabricated fixture. Sweep optional/default fields at this boundary whenever simulator versions
  change; do not classify a missing first frame as slow network discovery.

- **A clean textual merge does not migrate APIs in branch-only callers.** Merging the generic
  `PokemonForm` migration into the network-trade branch left `TradeItem`, `TradeItemRow`, trade
  commit cleanup and a trade test referencing removed Unown-only types and properties. Those
  files did not overlap textually with the migration, so Git reported conflicts elsewhere only;
  the same merge left trade translations calling the old seven-argument `L.t` after Russian
  became a required eighth argument. Tests from either pre-merge branch could not validate the
  combined source tree. Sweep Sources
  and Tests for the removed API, retain legacy JSON decoding keys, and compile the merged tree.
  Trade payload tests now round-trip non-Unown forms through both item cases; commit tests seed
  a pending form and verify cleanup in both active-mon trade directions. Run the full test gate
  after conflict resolution rather than treating the unmerged-path list as the affected-file list.

- **새 SDK에서 통과해도 CI의 AppKit Sendable 선언을 가정하지 마라.** 동시 캐시 로드 테스트가
  `Task { await SpriteLoader.image(...) }` 로 `NSImage?` 를 반환해 로컬 Swift 6.3.3에서는 통과했지만,
  CI의 Xcode 16.4/Swift 6.1.2에서는 `NSImage: Sendable` 이 unavailable이라 테스트 컴파일이 실패했다.
  **왜 못 걸렀나:** 로컬 최신 도구체인으로 전체 테스트와 경고 검증을 해도 CI SDK 호환성을 검증한 것은 아니다.
  → 포켓몬·아이템 두 동시 로드 테스트 모두 `Task<Void, Never>` 를 사용하고 이미지 결과는 `@MainActor`
  안에 보관한다. 객체 동일성 검증과 동시 요청은 유지하며, Sendable 우회 선언을 추가하지 않는다.
  회귀 가드: `SpriteImageCacheTests` 의 두 동시 로드 테스트와 `macos-15` CI의 테스트 컴파일.
  (CI 실패: 2026-09-10.)
- **SwiftUI `View`/`App` 경계는 `@MainActor` 를 명시한다.** Swift 6.3 은 `body` 밖의 `@ViewBuilder` helper·
  동기 클로저를 nonisolated 로 검사해, `@MainActor` `@Observable` store 접근이 수십 개의 오류로 연쇄된다.
  개별 프로퍼티에 `MainActor.assumeIsolated` 를 흩뿌리지 말고 UI 타입 선언 한 곳에 격리를 둔다.
  `SwiftUIIsolationTests.testEverySwiftUIViewAndAppIsMainActorIsolated` 가 새 View/App 선언 누락을 소스 스캔으로 막는다.
- **coverage profile producer와 consumer는 같은 LLVM toolchain이어야 한다.** Homebrew Swift 6.3 이 만든
  `default.profdata` 를 구형 Xcode의 `xcrun llvm-cov` 로 읽으면 `unsupported instrumentation profile format
  version` 으로 테스트 성공 뒤 게이트만 실패한다. `test-gate.sh` 는 현재 `swift` 실경로 옆의 `llvm-cov` 를
  우선하고, sibling이 없는 Apple toolchain에서만 `xcrun --find llvm-cov` 로 폴백한다.
- **배포 바이너리는 빌드 호스트 아키텍처를 따라가지 않게 명시적으로 universal 로 만든다.** v2.5.4 는
  `build-app.sh` 의 아키텍처 미지정 `swift build -c release` 가 Apple Silicon 호스트의 arm64 만 패키징해,
  README 가 지원한다고 적은 Intel Mac 에서 `bad CPU type in executable` 로 실행조차 안 됐다(#358).
  **왜 못 걸렀나:** CI·로컬 테스트·release.sh 게이트 모두 arm64 호스트에서만 돌아 결과 바이너리의 아키텍처를
  확인하는 단계가 없었다. `swift build --arch arm64 --arch x86_64` 는 xcbuild(Xcode)가 필요해 CLT 환경에서
  실패하므로, 아키텍처별 빌드 + `lipo -create` 로 합친다. 회귀 가드: `build-app.sh` 의 `lipo -verify_arch`
  와 release.sh 4/8 의 `lipo -verify_arch arm64 x86_64` 하드 게이트(릴리스는 `PTB_NATIVE_ARCH_ONLY` 금지).

## 자격증명·Keychain

- **앱 소유 keychain 항목 금지.** 앱이 만든 keychain 항목은 코드서명(cdhash)이 바뀔 때마다(로컬 재빌드·
  실사용자 매 업그레이드) 항목 ACL 이 안 맞아 접근 허용 프롬프트를 유발한다 — **no-UI 쿼리로도 이 ACL
  프롬프트는 억제 안 됨**(#58). 토큰류는 인메모리 캐시 + 파일(`~/.claude/.credentials.json`) 재취득으로
  처리하고, 앱 전용 keychain 캐시 항목을 새로 만들지 말 것.
- **자동 폴링은 Claude 키체인을 절대 읽지 마라(키체인 읽기는 사용자 동작 전용).** no-UI 쿼리
  (`kSecUseAuthenticationUIFail`/`LAContext`)는 '인증' 프롬프트만 억제할 뿐 **잠긴·미승인 login 키체인의
  '암호 입력' 다이얼로그는 못 막는다** — 실측: 캐시 만료 폴 도중 `SecItemCopyMatching` 이 13초간 블록하며
  팝업(토큰 만료 시점마다 하루 몇 회, 아침 등). self-signed 앱은 '항상 허용' 승인도 불안정. → 타이머 경로
  `fetch(allowKeychainPrompt: false)` 는 캐시+파일만 쓰고 키체인은 건드리지 않는다(`OAuthLimitsProvider`
  의 `guard allowKeychainPrompt` 가 키체인 읽기 앞에 위치). 키체인 읽기는 명시적 사용자 버튼
  (설정 갱신·팝오버 `claudeLimitsRefreshRow`, `refreshLimitTokenFromKeychain`)에서만. 파일이 유효
  토큰을 들고 있으면 매 자동 폴이 그걸 다시 읽고, 파일이 없을 때만 캐시가 버티다가 만료 후 stale.
  회귀 가드: `testAutoRefreshUsesNoPromptPathManualUsesPromptPath`. (완전 근절은 Developer ID
  notarization 으로 '항상 허용' 승인을 안정화하는 것뿐 — 신뢰된 서명 신원이라야 ACL 승인이 지속된다.
  미도입.)
- **Claude Keychain '항상 허용'은 ACL 리셋으로 유지되지 않는다 — 비간섭 상시 `(?)` 도움말로 세션 키 등록을 유도.**
  macOS 의 `security add-generic-password -U` 동작상 Claude CLI 가 토큰을 갱신할 때마다 기존 항목의 ACL(항상 허용)이
  날아간다. 사용자가 시스템 창에서 '항상 허용'을 눌렀음에도 다음 번에 또 암호를 묻는 것은 앱 버그가 아닌 macOS+CLI 한계이므로,
  시끄러운 팝업 배너 대신 `한도 (공식)` 헤더 옆의 은은한 `(?)` 팝오버 및 설정 세션 키 입력란으로의 원클릭 바운스(#275)를 통해
  키체인 사용자에게는 0% 노이즈를 유지하면서도 세션 키 우회로를 친절히 안내한다.
- **Claude 의 `refreshToken` 은 보이지만 우리가 쓰면 안 된다 — 갱신 시 회전되어 Claude Code 를 깨뜨린다.**
  키체인 항목(`claudeAiOauth`)에는 `accessToken`(수명 ~5h) 옆에 `refreshToken`·`refreshTokenExpiresAt`
  (~15일)이 함께 들어 있다. "그걸로 갱신하면 키체인 접근이 5시간마다 → 15일마다로 줄겠다"는 발상이
  자연스럽게 나오는데, **하면 안 된다.** Claude Code 바이너리 확인: 갱신은
  `POST {baseURL}/v1/oauth/token`(`grant_type=refresh_token`, `client_id`)이고 응답 처리 함수가
  `ltu(e,t) → { refreshToken: t.refreshToken, … }` 로 **저장된 refreshToken 을 응답의 새 값으로 교체**한다.
  즉 회전한다. 외부 앱이 대신 갱신하면 Claude Code 의 키체인 사본이 죽은 토큰이 되어 **재로그인**을 요구한다.
  피하려면 남의 자격증명 저장소에 write 해야 하는데 그건 위 '앱 소유 keychain 항목 금지' 가 막는 영역이다.
  **Antigravity 와 다른 이유가 여기 있다** — Google 은 회전하지 않아서 `AntigravityTokenCache` 가
  `refreshToken: refreshToken` 으로 기존 값을 그대로 재사용한다(`refreshGoogleToken`). 두 프로바이더의
  토큰 규약이 다른 것이지 Claude 쪽 구현 누락이 아니다.
  반대로 Antigravity 는 이 갱신을 **자동 경로에서도** 써야 한다 — 토큰 파일 없이 수동 갱신으로 키체인에서
  받은 자격증명은 메모리에 refresh token 을 들고 있는데, 자동 폴이 만료만 보고 `keychainInteractionNotAllowed`
  를 던져 한도가 ~1시간 뒤부터 수동 클릭 전까지 stale 이었다(#415). 회귀:
  `testAutoPollRefreshesAnExpiredKeychainCredentialWithoutKeychain`.
  **확실도:** 회전은 "Claude Code 가 응답의 토큰으로 교체 저장한다"에서 추론한 것이고 실제로 갱신을
  걸어 확인하지는 않았다 — 틀렸을 때의 대가가 사용자의 주 도구 로그인 파손이라 시험 자체를 하지 않았다.
  판단 근거는 확률이 아니라 비대칭이다: **잘 돼야 #241 세션 키가 이미 더 완전하게 주는 것(간격 축소 vs
  프롬프트 제거)의 열화판이고, 잘못되면 Claude Code 가 깨진다.**
  같은 맥락에서 기각된 것: **사용자 경로에 무프롬프트 선시도를 덧대는 것**(Antigravity 방식). ACL 이
  승인돼 있으면 프롬프트 쿼리도 조용히 통과하고, 미승인이면 무프롬프트는 실패해 결국 프롬프트를 띄운다 —
  두 경로의 결과가 같아 얻는 게 없다. 패턴이 다른 프로바이더에 있다는 것만으로 이식하지 마라.
- **인메모리 토큰 캐시는 만료만 보면 안 된다 — 원본 파일이 다른 유효 토큰으로 바뀌었는지도 본다.**
  `/login` 으로 계정을 갈아타면 `~/.claude/.credentials.json` 이 새 토큰으로 덮이지만, 캐시가 옛
  토큰의 `expiresAt` 까지 그걸 무시하면 공식 5h/주 바가 이전 계정에 붙고 컴패니언 EXP 만 로컬
  jsonl 로 계속 오른다(#227). 자동 폴은 키체인을 안 읽으므로 **파일 peek 를 캐시 히트보다 앞에**
  둔다. 파일이 없거나 `"claudeAiOauth": null` 이면 캐시를 유지(로그아웃·`CLAUDE_CONFIG_DIR` 잔여
  파일 — 기존 `credentialsFileIsAccountOAuthMissing` 과 같은 이유). 같은 부류: Antigravity
  `jetski-standalone-oauth-token` 은 파일 로드 시 `expiresAt=nil` 이라 캐시가 만료로 풀리지 않는다.
  회귀: `testClaudeAutoPollPicksUpInPlaceAccountSwitch`·`testAntigravityAutoPollPicksUpTokenFileSwitch`.
  캐시-우선 early return 을 되돌리면 이 두 테스트가 실패해야 한다.
- **파일이 없는 Keychain-only 설치는 사용자 갱신도 만료만 보면 이전 계정에 붙는다.** #227 은
  파일이 새 유효 토큰으로 덮이는 경우를 고쳤다. 파일이 없으면 같은 메모리 캐시가 남고, 같은 Team 의
  다른 메일은 401 을 안 주므로 invalidate 경로에 안 들어간다. Refresh 를 눌러도 Keychain 을 안 읽고
  로그는 "keychain"이라고 남긴다(#300). 사용자 동작(`allowKeychainPrompt: true`)만
  `bypassCache: true`. 자동 폴은 그대로 캐시 — 키체인 다이얼로그를 되살리면 #210 이 돌아온다.
  같은 한 줄: `AntigravityRateLimitsProvider.fetch`. 회귀:
  `testManualRefreshRereadsKeychainWhenCachedTokenIsStillValid`. `bypassCache` 를 빼면
  Authorization 이 `token-account-a` 로 남고 Keychain 조회가 0 이다.
- **`kSecMatchLimitAll` 과 `kSecReturnData` 는 같이 못 쓴다 — macOS 가 errSecParam(-50) 으로 거절한다.**
  "서비스에 항목이 여럿일 수 있으니 전부 받아서 유효한 걸 고르자"는 발상 자체는 옳지만(#229), 한 번의
  `SecItemCopyMatching` 으로 *모든 항목의 데이터*를 받는 쿼리는 **파라미터 단계에서** 거절된다. 항목이
  없어서가 아니라 조합이 무효라서라, ACL 승인·항목 존재·재로그인 어느 것으로도 우회되지 않는다.
  결과는 조용한 전면 실패였다 — Keychain 에만 자격증명이 있는 사용자(파일 `~/.claude/.credentials.json`
  없음)는 수동 갱신을 눌러도 `keychainUnavailable(-50)` 만 나고 공식 한도가 **영구히** 안 떴다.
  → 두 단계로 나눈다: ① `kSecMatchLimitAll` + `kSecReturnAttributes` 로 `acct` 목록만 열거
  ② 계정마다 `kSecMatchLimitOne` + `kSecReturnData` 로 단건 조회. 계정 속성을 못 얻으면 스코프 없는
  단건 읽기로 폴백한다(항목이 하나뿐인 흔한 경우).
  **5-whys(왜 못 걸렀나):** 테스트가 `extractDataItems(from:)` 라는 순수 파서만 합성 배열로 검증했다.
  결함은 그 함수가 아니라 **그 함수에 값을 넘겨주는 쿼리**에 있었고, `SecItemCopyMatching` 은 테스트
  경로에 아예 없었다 — 결함 트리거와 다른 경로로 통과하는 전형이다. 딕셔너리 모양만 단정하는 테스트도
  같은 이유로 부족하다: 어떤 키 조합이 무효인지는 **Security 프레임워크만 안다.**
  가드: `testKeychainQueriesAreAcceptedBySecurityFramework` — 존재하지 않는 서비스명(매칭 0건이라
  ACL·프롬프트에 안 닿음)으로 프로덕션 쿼리를 실제 API 에 던져 `errSecParam` 이 아님을 단정한다.
  기대값이 "성공"이 아니라 **"파라미터가 유효하다"(`errSecItemNotFound`)** 인 게 요점이다.
  `kSecMatchLimitAll` 을 데이터 쿼리에 되돌리면 이 테스트가 빨개진다(주입 확인 완료).
- **자격증명 "없음"과 "계정 로그인 없음"은 다른 안내다.** Claude Code 2.1.x 의 `Claude Code-credentials`
  항목이 MCP 서버 OAuth(`mcpOAuth`) 상태만 담고 계정 토큰(`claudeAiOauth`)은 안 담는 경우가 있다. 이때
  파싱 실패를 형식 오류로 뭉뚱그리면 "재로그인하면 된다"를 안내 못 해 한도 섹션이 원인 불명으로 사라진다.
  → `LimitsError.credentialMissingAccountOAuth` 로 구분해 재로그인 안내를 띄운다
  (`OAuthCredentialData.isAccountOAuthMissing`).
- **다중 Keychain 항목 순회 시 사용자 계정을 최우선으로 정렬하라 — 안 그러면 항목마다 시스템 암호 프롬프트가 연쇄된다.**
  #243 에서 `errSecParam(-50)` 회피를 위해 속성 열거 후 단건 데이터 조회 루프로 바꿨는데,
  Claude Code 가 MCP OAuth 를 쓰면 `acct="unknown"` 항목이 생겨 서비스 내 항목이 2개 이상이 된다.
  macOS 의 ACL 승인은 항목(Item) 단위라 `unknown` 에 암호를 입력해도 `justinjeong` 에서 또 암호를 묻는다.
  속성 목록에서 `NSUserName()` 을 1순위, 이메일(`@`)을 2순위, 일반 계정을 3순위, `unknown` 을 최하위로 정렬해
  진짜 계정을 먼저 찌르면, 첫 조회에서 바로 유효 토큰(`claudeAiOauth`)을 찾아 루프를 끝내므로 2회차 암호 창이 원천 소멸한다.
  가드: `testPrioritizedAccountNamesPlacesCurrentUserNameFirstAndUnknownLast`·`testPrioritizedAccountNamesFullHierarchy`.

## 동시성

- **비동기 완료가 "그 사이 교체된 대상"에 착지하지 않게 하라 — 상태를 통째로 바꾸는 경로를 새로 만들면
  진행 중인 await 를 전수 점검한다.** 이 레포가 세 번 겪은 부류다(#136·#138 스프라이트, 그리고 세이브
  불러오기 중 부화). `isHatching` 같은 중복 실행 락은 *같은 작업의 재진입*만 막을 뿐, await 창에서 상태가
  **다른 주체로 교체되는 것**은 못 막는다. 방어는 두 형태 중 하나로 통일한다: ① `activeGeneration` 을
  진입 시 캡처하고 mutation 직전 재검사(`hatchCore`·`revealDitto`·`loadCurrentLine`) ② 대상을 id 로 다시
  찾아 없으면 무시(`dexChainNames` 의 `firstIndex(where: id)`). 회귀 가드는 sleep 이 아니라 신호(actor +
  continuation)로 await 지점을 정확히 잡아 재현한다 — `testImportDuringHatchDiscardsTheHatch`.
  **세대는 호출 체인에서 *가장 이른* await 앞에서 캡처하라 — 안쪽 함수에서 캡처하면 가드가 자동 통과한다.**
  딥리뷰 실측: `hatchCore` 에만 가드를 넣었더니 `hatchIfNeeded` 의 `chooseBase()` 창에 들어온 교체를 못
  막았다. `hatchCore` 는 *교체 이후*의 세대를 캡처하므로 `activeGeneration == generation` 이 항상 참이 된다
  (출발할 때 봐야 할 시계를 도착해서 보는 격). 가드를 넣을 땐 그 함수 위의 await 까지 거슬러 확인하고,
  회귀 테스트도 **그 await 를 실제로 지나는 진입점**으로 써라 — `hatch(baseID:)` 경로 테스트는
  `chooseBase()` 를 안 지나 통과하면서 아무것도 지키지 않았다(`testImportDuringSpeciesRollDiscardsTheHatch`).

## 프로세스·인스턴스

- **LaunchAgent의 등록 성공과 실행 성공은 별개다.** macOS 26.5에서 PokeTokenBar 2.5.7 자체 서명
  배포본은 `SMAppService.agent.status == .enabled`였지만, launchd가 직접 실행하면 AMFI가
  `Launch Constraint Violation`으로 프로세스를 종료했다. 수동 실행과 기존 E2E의 `open`은
  LaunchServices 경로여서 이 실패를 검증하지 못했다. 설정은 `SMAppService.mainApp`으로 등록하고
  승인이 필요할 때 로그인 항목 설정을 연다. 기존 에이전트는 새 항목이 활성화된 뒤 제거한다.
  기존 에이전트가 현재 앱을 실행했다면 앱이 갑자기 종료되지 않도록 다음 일반 실행까지 제거를 미룬다.
  새 로그인 항목은 기존 KeepAlive의 크래시 후 자동 재실행을 제공하지 않는다.
  업데이트 후에는 `open`으로 재실행한다. 기존 `kickstart`의 성공은 작업 제출 성공만 뜻해서 앱이
  뜨지 않아도 재실행 루프를 끝냈다. `LoginItemTests`와 `UpdateCheckerTests`에서 각각 마이그레이션과
  기존 작업 제출이 성공하더라도 앱 번들을 여는 경로를 검증한다.

- **로그인 실행을 LaunchAgent 로 등록하면 "등록하는 순간" 앱이 한 번 더 뜬다.** plist 의 `RunAtLoad` 는
  로그인 때만이 아니라 **에이전트가 로드되는 시점**의 실행을 뜻하고, `SMAppService.agent.register()` 가
  곧 그 로드다. 이전 구현에서는 설정 토글과 구 로그인아이템 사용자의 업데이트 첫 기동이 모두
  에이전트를 등록했다. 후자는 **사용자가 아무것도 누르지 않아도** 일어났다.
  **LaunchServices 의 중복 실행 방지를 믿지 마라** — GUI 로 여는 경로(Finder·`open`)에만 걸리고
  launchd 는 `Contents/MacOS/…` 를 직접 exec 한다. **피해는 아이콘이 아니라 상태다**: 두 인스턴스가
  `CompanionStore`·`UsageStore` 를 같은 파일에 각자 써서 저장이 last-writer-wins 가 되고, 진화·사용량이
  조용히 덮인다. 방어는 기동 지점 한 곳에서 판정하고
  (`SingleInstance` — 나중에 뜬 쪽이 물러난다) **메뉴바 항목을 만들기 전**에 둔다. 위치는
  `CrashReporter.install` **앞**이어야 한다: 뒤면 물러나는 인스턴스가 running 마커를 덮어쓰고 종료 시
  `markClean()` 이 발화해, 살아남은 쪽이 나중에 크래시해도 다음 실행이 정상 종료로 읽는다.
  물러나기 직전 로그는 `AppLog.writeAndFlush` 로 밀어낸다 — `write` 가 async 라 `terminate` 이 `exit(0)` 에
  닿으면 사라지고(실측 100회 중 42회), 그 줄이 없으면 가드 오작동("앱이 안 뜬다")과 크래시를 구별할
  단서가 없다. **대가를 함께 적어둔다: 물러나는 쪽이 launchd 소유라 살아남는 인스턴스는 워치독 밖이고,
  크래시 자동 재실행은 다음 로그인까지 꺼진다** — 메뉴바 앱은 로그아웃 없이 몇 주를 돌아 공백이 길다.
  반대 방향(먼저 뜬 쪽이 물러남)은 워치독을 즉시 지키지만 토글 직후 창이 사라져 크래시처럼 읽힌다.
- **프로세스 나이를 `NSRunningApplication.launchDate` 로 재지 마라 — launchd 가 exec 한 프로세스에선 nil 이다.**
  그 값은 LaunchServices 가 띄운 프로세스에만 기록된다. 하필 물러나야 할 쪽이 launchd 가 띄운
  인스턴스라, launchDate 로 판정하면 **가드가 통째로 무효인데 테스트는 전부 통과한다**(실측: 로그인
  에이전트가 띄운 인스턴스는 `launchDate == nil`, 같은 pid 의 `p_starttime` 은 정상). 커널
  `p_starttime`(`sysctl` `KERN_PROC_PID`)은 두 경로 모두에 남고 프로세스 간 비교도 성립한다.
  일반화: **판정을 순수 함수로 뺐어도 그 함수에 들어가는 입력이 무테스트면 결함은 입력 쪽에 산다** —
  입력을 읽어내는 층에도 가드를 따로 둔다. 회귀 가드: `SingleInstanceTests` 의 판정 8건 + 입력 3건
  (`testProcessStartTimeIsReadableForTheCurrentProcess`·`…IsPlausible`·`…IsNilForAnUnknownProcess`).
  시작 시각을 못 읽거나 같으면 아무도 물러나지 않는다 — 아이콘 하나 더 뜨는 것보다 둘 다 사라지는 쪽이 나쁘다.
- **async logger 는 exit 경로의 로거가 아니다.** `AppLog.write` 는 백그라운드 큐에 넣고 바로 돌아온다.
  같은 턴에 호출자가 `exit()` 에 닿으면 그 줄은 자주 사라진다(실측 100회 중 42회). 마커 파일처럼
  동기인 반쪽만 남으면 로그는 세션이 항상 비정상 종료된 것처럼 읽히고, **줄이 없다고 분기가 안 돈
  증거로 쓰면 안 된다**. `willTerminate` 의 `CrashReporter.markClean`(`clean shutdown`)과 중복 인스턴스
  yield 가 그 자리 — 둘 다 `writeAndFlush`(`queue.sync {}`). 판정은 주입된 sink 로 고정한다
  (`AppLogTests`) — `write` 는 `AppEnv.isBundledApp` 가드라 프로덕션 로그를 여는 테스트는 수정
  여부와 무관하게 통과한다. 부류 스윕: `write` 직후 `terminate`/`exit` 하는 자리를 전수하고
  `writeAndFlush` 로 묶는다. `AppLog.writeAndFlush` 는 테스트된 `backend.writeAndFlush` 를
  타야 한다 — `write()`+`flush()` 두 번째 쌍은 가드가 안 되고, `flush()` 만 빼면 스위트가
  초록인데 #174 가 다시 산다. (#174)

## 표시·UI

- **Floating pet panels must accept the first mouse press while inactive.** All three
  panels share `PetHostingView`. Its default first-mouse behavior could consume the
  first press when another app was frontmost, leaving the drag without a starting
  point. Earlier tests called controller methods or wrote saved origins directly.
  Opt the pet host into first-mouse handling and compute screen positions from each
  mouse event. `testMouseDragMovesAndPersistsEachRealPetWindowIndependently` sends
  press, drag and release events to each real panel and checks the resulting window
  positions and saved origins, plus the primary pet's plain-click action.

- **When placing a new floating pet, reserve the visible slots' saved positions first.**
  The initial placement loop only knew about earlier slots. Turning on slot 3 before
  slot 2 left slot 2 free to pick the same origin as slot 3. Restoring fixed origins
  alone could not catch this because neither slot needed a new origin. The window
  manager now reserves saved frames before placing new ones.
  `testNewSlotAvoidsAnotherPetThatWasEnabledFirst` opens slot 3 first, then checks
  both the lack of overlap and that slot 3 stays in place.

- **A menu bar app without an Edit menu has no ⌘V.** AppKit sends ⌘V/⌘C/⌘X/⌘A/⌘Z to a text field
  through the main menu's key equivalents. `_EmptyScene` creates a main menu with only a View item, so
  none of them worked in the session key fields, the scan-folder and account fields, or the Pokédex
  search. **Why it was missed:** the main menu is never visible in an
  accessory app, and the session key tests checked layout and focus, not keyboard input.
  → `EditMenu.install()` at launch. **Regression guard:** `EditMenuTests` sends key events through
  `performKeyEquivalent` on the installed main menu; removing the Paste item fails it.

- **A platform control's intrinsic width can widen the whole popover column.** On macOS 27.2 the
  popover's segmented tab bar is laid out at its intrinsic width (equal segments × the widest
  label), not the proposed 332pt. Japanese tabs measured 386pt: the picker widened the column,
  `PopoverView`'s fixed 360pt frame centred it, and after switching tabs every row (tab bar,
  companion card, totals, footer) sat 27pt to the left with both edges clipped. English, Spanish,
  French, German and Russian overflowed by 6–36pt; Korean and Portuguese shrank against the
  leading edge instead (upstream #476 reports only that half). **Why it was missed:** the
  rendering tests use Korean, where the bar is too narrow to overflow; CI runs macOS 15, which
  still compresses segmented pickers; and the shift depends on layout timing (it reproduced in an
  off-screen hosting window and after tab switches in the installed app, not in every on-screen
  render), so screenshots alone gave false confidence. `.frame(width:)`, `.frame(maxWidth:)` and
  `.buttonSizing(.fitted)` do not help: the control keeps its intrinsic width inside any frame, and
  SwiftUI's segmented control always uses equal segments. `.buttonSizing(.flexible)` alone (#476)
  fixes the narrow case but leaves Japanese at 386pt.
  → `fitsPopoverColumn()` (macOS 26+: `.controlSize(.small)` + `.buttonSizing(.flexible)`) on the
  tab bar and the Pokédex / catch-log switch. Small labels fit every language (Japanese 324pt).
  Swept the other segmented pickers: Settings and Recap use `.fixedSize()` inside rows and fit.
  **Regression guard:** `PopoverSegmentedPickerWidthTests` mounts Home, Collection, Settings and
  Recap in all languages. On macOS 26+ it requires every segmented control's intrinsic width to
  fit its frame and the two full-width pickers to fit and span the column; on every OS it
  requires all segmented controls to stay inside the popover. The intrinsic check is the
  deterministic one, because the frame only shows the overflow when layout adopts it. Removing
  `.small` fails Japanese/English/Russian; removing the Collection call fails every language.
  A new language whose tab labels exceed the column fails this test before it ships.
  Compare the control's alignment rect, not its view frame: macOS 15 pads a segmented control's
  frame by 2pt per side (x=12, width 336 for the 332pt column) while macOS 27 does not, so the
  first version passed locally on 27.2 and failed every language on CI's macOS 15.

- **Floating-pet features share one click route and one bubble reservation.** Agent activity (#457)
  and pet interactions (#466) both changed the controller, hosting callbacks and sprite composition.
  Keeping either side of their conflict alone discards egg prayers or agent acknowledgement, or
  clips agent-only speech by reserving headroom only for limit alerts/hearts. Their original tests
  exercised each feature separately. Resolve the shared surface together: limit > agent done >
  agent waiting > hearts > hover/event; a plain click acknowledges agents before egg prayer or
  hatched-pet Open, while context-menu Open always opens. Keep the heart/particles attached to
  the sprite's bob modifier. `FloatingPetAgentTests` checks combined speech/headroom/event gates;
  `FloatingPetAgentWiringTests` invokes the production hosting callbacks for eggs and hatched pets.

- **초기 설정 이동은 애니메이션 완료에 의존하지 않는다.** 세션 키 만료·등록 안내에서
  `startExpanded`로 연 고급 섹션의 animated `scrollTo`가 비활성·non-key native 호스트에서
  반영되지 않았다. 원래 500ms 검사 시 clip Y는 0, 입력란의 host Y는 1483이었고, 입력 포커스만
  `NSSecureTextView`로 이동했다. 기준 버전과 최종 전체 게이트에서 재현됐지만 단독·선별 실행은
  통과해 원인을 좁히지 못했다. 호스트 크기 지정·명시적 표시·bitmap 렌더·화면 안 배치로는
  해결되지 않았고, 원래 테스트에서 애니메이션만 끈 대조 실험은 통과했다.
  → 초기 `proxy.scrollTo`는 바로 적용한다. 80ms 대기·대상 ID·상단 anchor·포커스·1회 진입 가드는
  유지하고, 사용자가 누르는 고급 섹션의 펼침 애니메이션은 바꾸지 않는다. 스윕한 컬렉션 로그의
  위치 복원은 이미 직접 스크롤하므로 대상이 아니다. 원래 `SessionKeySettingsRenderingTests`의
  500ms·viewport·슬라이더·navigation 검사를 유지한 focused 실행은 1건, 실패 0건으로 통과했다
  (1.266초). 실제 clip Y는 1312, 입력란의 host Y는 171로 화면 안에 들어왔다. `scrollTo` 한 줄만
  제거한 대조 실행은 같은 테스트의 기존 viewport 검사만 실패했다(1건, 실패 1건, 1.524초).
  재현 범위는 native 호스팅 테스트이며 설치 앱의 활성·key 팝오버에서 같은 실패를 확인한 것은 아니다.

- **화면을 if/else로 갈아 끼우면 내려간 쪽의 `@State`는 Back에서 돌아오지 않는다.** 도감 상세는
  `CollectionView`에서 격자와 포획 로그를 대신 차지한다. 그래서 Back을 누르면 `DexGridView`가 새로 만들어지고
  `page`가 0으로 돌아갔다. 3페이지에서 연 포켓몬도 Back 하면 1페이지였다. 포획 로그도 같은 분기라 스크롤이
  맨 위로 갔다. 필터는 `CollectionView`에 있어서 멀쩡했고, 페이지만 내려가는 쪽에 있었다.
  **왜 못 걸렀나:** 휠 페이징(#393)과 스프라이트→상세(#394) 테스트는 페이지 이동과 상세 진입을 따로 봤다.
  상세에서 Back으로 돌아오는 왕복 경로를 밟은 테스트가 없었다.
  → `CollectionView`가 방금 본 종(`dexReturnAnchor`)과 로그 행(`logReturnAnchor`)을 기억한다. 다시 만들어진
  격자는 그 종이 있는 페이지에서 시작한다(`DexScrollPager.page(containing:)`).
  로그는 그 행을 가운데로 스크롤한다. 앵커는 한 번만 쓴다. `LazyVStack`의 첫 `scrollTo`는 아직 안 잰 행
  높이를 추정치로 써서, 드러난 행이 측정되면 대상이 밀려 한 행 못 미친다. 그래서 측정이 끝난 뒤 한 번 더
  스크롤한다. 처음엔 한 턴(`Task.yield`) 미뤄 한 번만 스크롤했는데, 로컬은 타이밍이 맞아 통과했고 CI
  (macOS 15)에서 한 행 못 미쳐 실패했다. 스크롤을 한 번만 하도록 되돌리면 로컬에서도 실패한다.
  `scrollPosition(id:)`도 시도했지만 macOS 14 API(`anchor:` 없음)는 마지막 행을 맨 위로 올리려다 목록 끝을
  넘겨 빈 화면을 보였다.
  격자 앵커는 처음에 Back마다 썼다. 그런데 지우는 곳은 격자의 `onAppear`뿐이라, 로그로 돌아가는 Back
  (로그 행에서 열었거나 로그 세그먼트에서 Home 스프라이트로 열었을 때)에서는 남았다가 다음에 도감으로
  전환할 때 소비됐다. 그래서 Back이 격자로 돌아갈 때만 쓴다. 일회성 앵커는 소비할 화면이 확실할 때만 쓴다.
  또 처음엔 앵커를 격자의 `selectedID` 초기값으로 넣어 페이지를 계산했다. 그러자 #264 이후 화면에서 볼 수
  없던 선택 테두리와 하단 정보 줄이 Back마다 되살아났고, 스크롤만 돌려놓는 로그와도 달라졌다. 테스트가 이
  부수 효과를 "선택 유지"라는 의도된 동작으로 단언해서 리뷰에서도 못 걸렀다. 위치 복원용 값은 선택과 다른
  상태(`DexGridView.returnAnchor`)로 둔다.
  **부류 스윕:** 팝오버에서 목록→상세→Back 구조는 컬렉션 탭뿐이다. 설정과 리캡은 화면 전체를 덮고 닫으면
  Home 맨 위로 돌아오는 게 의도한 동작이라 대상이 아니다.
  **회귀 가드:** `DexBackNavigationTests`는 실제 `CollectionView`를 창에 띄우고 상세→Back 왕복 후 렌더된
  글자를 Vision으로 읽는다. 앵커 저장, 1회 소비, 로그 앵커를 각각 지우면 실패한다. 격자 앵커를 무조건 쓰게
  되돌리면 `testBackToTheLogLeavesTheGridOnItsFirstPage`가 실패한다. 앵커로 종을 다시 선택하게 하면
  `testBackFromDetailReturnsToThePageOfThatSpecies`가 하단 줄의 종 이름을 읽고 실패한다. 접근성 트리는 AX 클라이언트
  없이는 비어 있어 쓸 수 없다. Back은 AppKit `NSButton`이라 합성 마우스 다운을 보내면 추적 루프가 마우스 업을
  기다리며 멈추니 `performClick`으로 누른다. 화면 전환 직후엔 뷰 트리가 이전 화면을 히트 테스트해 누름이
  빠질 수 있어(CI), 화면이 바뀔 때까지 다시 누른다.

- **"재인증하라" 플래그는 성공뿐 아니라 "조회할 로그인이 없음"(nil) 에서도 내린다.** Cursor 401 뒤
  로그아웃·`CURSOR_USAGE_API=0` 이면 `fetch()` 가 던지지 않고 nil 을 주는데, 플래그 해제가
  `if let status` 안에만 있어 재로그인 안내가 재시작까지 남았다. 회귀:
  `testCursorAuthExpiredClearsWhenThereIsNoCursorLoginAnymore`. (#411)
- **겹치는 두 슬라이더는 서로의 순서를 지켜야 한다.** 경고(50…95)·위험(80…100) 임계가 겹쳐 경고 95 /
  위험 80 이 가능했고, 85% 창이 경고선 아래에서 "위험" 알림을 띄우며 경고 단계는 영영 발화하지 않았다.
  한쪽을 넘기면 다른 쪽을 한 칸(5) 밀고, 저장값도 로드 시 정렬한다. 회귀:
  `testWarningStaysBelowCritical`, `testStoredThresholdsLoadInOrder`. (#409)
- **한도 막대는 `LimitProgressBar`·`PaceTier.gauge` 한 경로로만 그린다.** Cursor 행이 자체
  `ProgressView(value: utilization)` 와 절대 임계색을 써서, 잔량 모드에서 라벨은 "80% 남음"인데 막대는
  20% 만 차고 색도 메뉴바·다른 탭과 달랐다. 새 행을 추가할 때 `quotaRow` 를 거치지 않으면 같은 부류가
  재발한다. 회귀: `LimitPaceTests.testEveryPopoverLimitBarFollowsTheDisplayMode`. (#407)
- **`L.t` 는 위치 인자라 옆 칸 문구를 붙여도 컴파일·자리표시자 검사를 통과한다.** 포르투갈어 칸에
  스페인어 "evolución" 이 두 곳 들어가 홈 카드에 그대로 노출됐다(#405). 같은 문구를 옆 언어에서
  복사할 때 생기는 부류라 소스 전체의 `t(` 호출을 스캔해 es/pt 전용 표지를 교차 검사한다.
  회귀: `LocalizationColumnTests`.
- **외부 응답 배열의 원소 하나가 전체 디코드를 죽이지 않게 한다.** Antigravity 쿼터의 `remaining` 은
  protobuf oneof 라 `remainingFraction` 이 빠진 bucket 이 온다. 필드가 non-optional 이라 한 bucket 때문에
  응답 전체가 throw → 모든 Antigravity 막대가 직전 값에 얼어붙었다. 빠진 bucket 은 "소진"이 아니라
  "알 수 없음"이므로 버리고 나머지는 디코드한다. 회귀:
  `testBucketWithoutRemainingFractionDoesNotDropTheResponse`. (#413)
- **Antigravity 그룹 표시명은 한 헬퍼로.** API 의 `displayName`("Gemini Models" 등)을 알림·사탕·
  펫 버블에 그대로 넣으면 앱 언어가 한국어여도 본문에 영어가 섞인다. 팝오버만 `L` 로 바꾸던
  분기를 `L.antigravityGroupTitle` 로 끌어올려 candy / `buildLimitWindows` / 팝오버가 공유한다.
  판정 축은 `gemini` · `claude|gpt|3p`(status 의 gemini/thirdParty 헬퍼와 동일). 회귀:
  `AntigravityGroupLocalizationTests`.

- **계속 쌓이는 로그는 정렬이 아니라 실제 화면 생성 비용을 검증하라.** 포획 로그의
  `ScrollView` + `VStack` 이 화면 밖까지 모든 행을 만들고, 각 `SpriteView.init` 이 동기
  `cachedImage` 를 호출했다. 268개 기록(진화 단계 이미지 579개)으로 초기 레이아웃을 재면
  이미지 조회 1,160회, 783~953ms였다. 디스크 캐시가 있어도 파일 읽기와 `NSImage` 생성은
  메인 스레드에서 반복됐다. **왜 못 걸렀나:** `testLargeDexSortPerformanceAndCorrectness` 는
  1,000개 기록의 정렬만 측정했다. 실제 데이터의 정렬·집계는 약 0.18ms라 결함 경로와 달랐다.
  → 로그만 `LazyVStack` 으로 바꾸고, `SpriteLoader` 의 동기·async 경로가 `NSImage` 객체 캐시를
  공유한다(`NSCache`, `countLimit = 64`). 키는 파일 경로로 종·일반/이로치·PNG/GIF·디렉터리를
  구분한다. 이미지 생성 실패는 이 캐시에 넣지 않고, 일반색 폴백은 일반색 키에만 둬 이로치를 가리지 않는다.
  `countLimit` 은 엄격한 메모리 상한이 아니며, 실제 프로세스 메모리 사용량은 별도로 측정해야 한다.
  **부류 스윕:** 같은 동기 로딩을 하는 아이템 아이콘에도 공유 캐시를 적용했다. 도감은 24칸 페이지,
  상점·가방은 고정된 아이템 종류별 행이라 같은 무한 증가 조건이 없고, 알 이미지는 이미 메모이즈한다.
  **회귀 가드:** `CatchLogRenderingTests` 는 실제 `CollectionView` 를 300개 기록으로 세 번 생성하고
  스프라이트 레이아웃 작업 수와 고정 높이를 검사한다. `VStack` 재주입 시 매번 1,200회로 실패했다.
  `SpriteImageCacheTests` 는 임시 파일의 생성 이미지로 객체 재사용·동시 로드·폴백·재시도를 검증하며,
  동기 캐시 히트를 제거하면 포켓몬과 아이템 테스트가 모두 실패한다. 외부 이미지나 실제 세이브는
  테스트에 포함하지 않는다. SwiftUI 워밍업 후 같은 268개 데이터/520pt 높이의 release 프로브는 초기 4행,
  22~25ms, 재진입 디스크 읽기 0회였다(클릭부터 화면 표시까지의 전체 시간과는 별도 측정).
  끝까지 스크롤 → 희귀도 필터 → 필터 해제 → 도감 전환·로그 재진입도 격리된 앱에서 확인했다.
  (사용자 리포트: 200개 이상 포획 로그 진입 지연, 2026-09-10.)
- **앱 언어와 시스템 로케일은 다른 축이다 — SwiftUI 가 스스로 만드는 문장은 로케일을 따른다.**
  `L` 문구는 `AppLanguage` 를 따르는데 `Text(_, style: .relative)` 는 `Locale.current` 를 따라, 한국어
  Mac 에서 앱을 영어로 쓰면 "Catch log" 옆에 "3시간 46분" 이 붙는 한 화면 두 언어가 된다. 팝오버 루트
  (`PopoverView.body`)에서 `.environment(\.locale, companion.language.displayLocale)` 로 내려 8곳
  (한도 7 · 포획 로그 1)을 한 번에 맞춘다. **`body` 안에서 줘야 한다** — `rootView` 조립 시점에 주면
  설정에서 언어를 바꿔도 팝오버를 다시 열기까지 안 바뀐다. 경계: 이 환경값은 SwiftUI 가 생성하는
  문장에만 걸리고 `TokenFormatter` 처럼 포매터를 직접 만드는 코드는 여전히 시스템 로케일을 쓴다
  (ko/en/ja 는 천 단위 구분자가 같아 차이가 안 보인다). 회귀 가드 `DisplayLocaleTests` 는 코드 비교로
  끝내지 않고 **그 로케일이 실제로 해당 언어의 상대 시각을 만드는지**까지 본다 — 코드만 비교하면
  `.current` 로 잘못 매핑해도 통과한다.
- **`.task(id:)` 키와 그 안의 재로드 가드는 같은 축 집합을 써야 한다.** 두 곳이 어긋나면 태스크는
  재실행되는데 안의 작업만 조용히 건너뛴다 — 실패가 화면에만 남고 로그엔 안 남는다. `SpriteView` 는
  `.task(id:)` 에 `종+shiny` 를 담고 내부 가드는 `loadedID`(종)만 비교해, 도감의 이로치 토글
  (종 고정·shiny 만 뒤집힘)에서 색이 바뀌지 않았다 — 재렌더 플래시를 막던 가드가 토글을 삼킨 것.
  판정은 순수 함수로 빼고(`SpriteView.needsReload` — `frameDelay` 와 같은 이유) 축마다 회귀 테스트를
  둔다(`SpriteShinyReloadTests`, 양방향 토글). 부류 스윕 확인분: `menuSpriteKey`("id-shiny" 포함)·
  `SpriteStore.cacheKey`(3축)·`DexEntryRow`(항목+언어) 안전 — `SpriteView` 만 결함이었다.
  같은 상태를 두 곳에 나눠 들면 재발하므로, 축을 늘릴 땐 `SpriteSubject` 처럼 주체 하나로 모으는 쪽이
  낫다(현재는 `loadedShiny` 가 subject 밖에 있어 반영 시점을 손으로 맞춘다).
- **지연 백필로 채워지는 데이터는 화면마다 트리거가 필요하다 — 새 화면은 그 트리거를 물려받지 않는다.**
  `DexEntry.names` 는 나중에 생긴 필드라 그 전 졸업분은 `nil` 이고, 포획 로그가 행이 뜰 때
  `dexResolveChainNames` 로 채워 왔다. 종 격자는 저장분만 읽어서 구버전 저장분이 `#41` 로 남았고,
  하필 격자가 기본 화면이라 로그를 눌러야 고쳐지는 상태가 됐다 — 자가치유가 *다른 화면*에 달려 있으면
  그 화면을 안 여는 사용자에게는 치유가 없다. 파생 화면을 새로 만들 땐 원본 화면이 하던 **조회·백필까지**
  같이 옮겼는지 본다(`DexGridView.task` → `backfillMissingDexNames`). 폴백(`#id`)은 저장하지 말 것 —
  저장하면 이름이 영구히 번호로 굳는다(`testBackfillRetriesAfterAnOfflineAttempt`).
  부류 스윕 확인분: 저장분을 읽는 소비자는 `DexEntryRow`(자체 백필 보유)와 격자뿐이고,
  `activeDexEntry`·`graduate()` 의 `line.names` 는 소비가 아니라 생성 지점이라 무관.
- **상태 뱃지의 문구와 판정은 같은 의미여야 한다.** 현재 개체에서 파생된 도감 칸은 알을 새로 사거나
  (`buyEgg` 는 `active` 만 버리고 `dex` 는 안 건드린다) 메타몽이 리빌하면(`pathIDs` 가 통째로 교체)
  사라질 수 있다. 이를 설명하려고 졸업 기록이 없는 모든 도달 단계에 `키우는 중`을 달면, 진화 뒤 이전
  형태까지 동시에 키우는 포켓몬처럼 읽힌다. `키우는 중`은 저장 안정성이 아니라 현재 상태를 뜻하므로
  `id == active.currentID` 인 현재 형태 한 칸에만 표시하고, 지나온 형태에는 아무 뱃지도 표시하지 않는다.
  이전 형태의 휘발성을 안내해야 한다면 `키우는 중`을 재사용하지 말고 별도 개념으로 설계한다. 회귀는
  2단계 도달 상태의 `[false, true]`, 졸업한 라인을 다시 키우는 상태의 `[false, true, false]`, 현재 개체가
  없는 졸업 기록의 전부 `false`를 함께 고정한다.
- **뱃지로 설명하려던 휘발성은 애초에 없애는 게 답이었다.** 위 항목이 남긴 숙제 — "이전 형태의 휘발성을
  안내해야 한다면 별도 개념으로" — 의 결론은 새 뱃지가 아니라 **휘발 자체를 제거**하는 것이다. `buyEgg` 가
  `active` 만 버리고 `dex` 를 안 건드린 탓에, 현재 개체에서만 오던 종이 통째로 도감에서 빠져 종 수가 줄었다.
  수집 화면이 "쌓이기만 한다"는 약속을 주는데 이게 그 약속을 깨는 유일한 경로였다. 이제 놓아준 개체를
  `releasedAt` 을 단 `DexEntry` 로 `state.dex` 에 남긴다 — 도감(`dexSpecies`)이 `state.dex` 를 접으므로 종
  보존은 자동으로 따라오고, 포획 로그만 `놓아줌` 뱃지로 졸업분과 구분한다. 규칙 셋: ① **도달분만 기록**
  (`pathIDs.prefix(stageIndex + 1)` — `plannedPathIDs` 를 쓰면 알을 사서 포기하는 게 도감을 채우는 지름길이
  된다) ② 이로치는 `currentIsShiny`(위장 메타몽은 리빌 전까지 숨김 — 놓아주기가 리빌 수단이 되면 안 된다)
  ③ `collectedFinals` 는 그대로 — 끝까지 키운 게 아니므로 최종체 완성·분기 가중에 넣지 않는다.
  `releasedAt == nil` 이 곧 "졸업분"이라 구버전 저장분에 마이그레이션이 필요 없다. 부수 효과로, 놓아준 종을
  가리키던 **대표 선택이 이제 유지된다**(예전엔 종이 사라져 `reconcileRepresentativeSelection` 이 해제했다).
  가드: `testReleasedSpeciesStaysInTheDex`·`testReleasingMidChainCreditsOnlyReachedForms`·
  `testReleasingDisguisedDittoKeepsShinyHidden` — 기록을 빼거나 `plannedPathIDs` 로 바꾸면 실패한다(주입 확인).

- **위장 메타몽 이로치 숨김은 표시 경로 전부가 같은 판정을 써야 한다 — `MonState.displaysShiny`.**
  규칙은 `currentIsShiny`·`ownsShinySpecies` 에 손으로 두 번 적혀 있었고, 세이브 스냅샷(`SaveSnapshotManager`
  의 생성·목록·구버전 파일 경로 3곳)은 원값 `active.isShiny` 를 읽었다. 설정 → 스냅샷 행이
  `SpriteView(shiny: snapshot.currentIsShiny)` 로 위장 종을 이로치로 그려 리빌을 미리 누설했다.
  **왜 못 걸렀나:** 숨김 테스트는 `CompanionStore` 경로(홈·놓아주기·도감)만 봤고, 스냅샷은 `CompanionState` 를
  직접 받아 store 를 거치지 않는다 — 새 표시 경로가 규칙을 재구현하지 않고 원값을 읽어도 막을 장치가 없었다.
  **수정:** 판정을 `MonState.displaysShiny` 하나로 모으고 store·도감·스냅샷이 모두 그것을 쓴다.
  `graduate` 의 `DexEntry(isShiny: a.isShiny)` 는 저장값(표시 아님)이라 원값이 맞다.
  **회귀 가드:** `SaveSnapshotTests.testSnapshotDoesNotRevealShinyOfDisguisedDitto` — 생성·목록·구버전 파일
  3경로와 리빌 후 공개를 확인. 수정 전 4건 실패 확인.

- **컴팩트 표시는 오늘 사용한 프로바이더만.** 메뉴바(`menuLines`) 등 좁은 표시에서 한도·상태를 보일 땐
  `snapshots` 의 오늘 토큰>0 으로 게이트한다 — 설치만 되고 오늘 안 쓴 프로바이더(Codex 등)를 노출하지
  마라(#56 "미사용 프로바이더 탭" 계열의 표시 버전). 팝오버 상세 뷰는 전체 노출 유지(의도된 상세). 함정:
  Claude 한도(OAuth)·Codex 한도(프로세스)는 *설치/인증만 돼 있으면 오늘 사용과 무관하게 값이 존재*하므로
  `limits != nil`/`codexLimits != nil` 만으로 표시하면 미사용 프로바이더가 샌다.
- **다중 토글 UI 레이아웃은 조합표 전수로.** 토글/입력이 여러 개인 표시 레이아웃을 바꿀 때, 사용자
  지시가 여러 메시지에 걸쳐 진화하면 각 지시를 **전체 대체가 아니라 특정 조합(행)에 대한 제약**으로
  누적한다. 구현 전 **모든 토글 조합 → 기대 출력 표**를 만들어 누적 지시와 대조·확인하고, 각 조합을
  테스트로 고정한다(`testMenuLinesAllCombinations` 처럼). — 회귀: "토큰+비용 세로로"(2개 활성 케이스
  지시)를 전역 규칙으로 오해해 "3줄 금지"(3개 활성 케이스 제약)를 깨고 3줄을 만든 사례. 두 지시는 서로
  다른 조합에 관한 것이라 **둘 다 성립**해야 했다(2개→세로, 3개→토큰·비용 한 줄+한도 아랫줄). 최신
  지시가 이전 제약과 충돌해 보이면 조합별로 재조정하고, 못 풀면 조합표로 되물어라.
- **수동 관찰(withObservationTracking) 표면은 companion 직접 변이 경로까지 추적해야 한다.** SwiftUI
  표면(팝오버·플로팅 펫)은 읽는 속성을 자동 추적하지만, AppKit 수동 관찰(`AppDelegate`)은 *등록한 속성만*
  본다. 메뉴바 스프라이트 갱신이 `observeStore`(=`store.menuTitle`)에만 걸려 있으면 store 틱 없이
  companion 만 바뀌는 경로 — 사탕 진화·졸업(`useRareCandy`), 세이브 가져오기(`applySave`),
  `hatchIfNeeded`·`revealDitto` 의 async 완료 — 는 다음 사용량 폴링(기본 120s)까지 이전 포켓몬이
  메뉴바에 남는다(사탕 졸업 직후 잔상 리포트). 같은 부류의 선례가 `UsageStore.onRefresh` 주석(한도
  변경이 menuTitle 미변경으로 companion 에 안 전달)이다. 표시가 파생되는 원천(`currentSpeciesID`·
  `currentIsShiny`)을 직접 추적하는 관찰 루프를 별도로 건다(`AppDelegate.observeCompanionSprite`).
  회귀 가드: `testCandyGraduationFiresSpriteIdentityObservation` — AppDelegate 쪽 배선은 AppKit
  (NSStatusBar)이라 헤드리스 테스트 불가, 관찰 계약(변이가 발화하는지)을 CompanionStore 쪽에서 고정.
- **메뉴바(상태아이템) stale dim 금지.** 시간 기반 stale(=`isStale`)로 `appearsDisabled` 를 켜면
  슬립/런치 직후 refresh 완료 전 몇 초간 메뉴바가 회색이 돼 '고장/비활성'으로 오인된다(사용자 반복 지적,
  `&& lastUpdated != nil` 로 런치만 막는 건 슬립-후 stale 을 못 막음). '오래됨' 신호는 팝오버에서만.
- **UI 변경 → 스크린샷 stale** 은 `release.sh` 가 자동 경고(`CLAUDE.md` §릴리스) — 통과의례화 방지.
- **`ScrollViewReader.scrollTo` 뒤에 거는 포커스는 한 번의 고정 지연에 걸어선 안 된다.** 세션 키 만료
  안내로 들어온 Settings 는 `advancedExpanded = true` 로 숨은 행을 펼친 뒤 `proxy.scrollTo(anchor: .top)`
  로 그 행을 뷰포트 위로 올리고 포커스를 준다 — 펼침이 실제로 레이아웃을 치기 전에 스크롤을 계산하면
  옛(접힌) 기하로 앵커를 잡아 목표 필드가 뷰포트 밖에 남는다. 이전 코드는 이 순서를 "펼침 → 80ms 대기
  → 애니메이션 스크롤" 한 번의 도박으로 처리했는데, 이 80ms는 같은 프레임에서 SwiftUI 가 처리해야 할
  뷰 트리 크기에 반비례하는 여유일 뿐 보장이 아니다 — 무역 신원 섹션(`tradeIdentityGroup`) 하나가 Settings
  본문에 추가되자 이 여유가 특정 환경(호스팅 CI)에서 소진돼 `SessionKeySettingsRenderingTests`가 깨졌다.
  Settings 에 행 하나가 늘 때마다 이 지연이 다시 부족해질 수 있으므로, 고정 지연 한 번이 아니라
  **여러 런루프 턴에 걸쳐 스크롤을 반복**한다 — 이른 시도가 옛 기하를 잡아도 늦은 시도가 정착된 기하로
  덮어써 자기 교정된다. 새 Settings 섹션을 앵커보다 앞에 추가할 때 이 반복 스크롤을 다시 한 번짜리로
  되돌리지 않는다.
- **번역 가드는 "이미 표에 있는 문구"만 본다 — 표에 *못 들어간* 문구는 구조상 안 보인다.**
  `LocalizationInterpolationTests` 는 `L(lang)` 을 거친 문자열의 `\(...)` 보간이 언어마다 살아남는지
  검사한다. 그래서 `Text("Antigravity 세션 갱신 필요")` 처럼 애초에 `L` 을 안 거친 리터럴은 통과한다 —
  #210 이 이 경로로 한국어 3줄(`PopoverView` 세션만료 안내)을 넣어 전 언어 사용자에게 한국어가 보일
  뻔했다. 가드가 답하는 질문("번역이 인자를 지켰나")과 결함의 질문("이 문구가 번역 대상이긴 한가")이
  다른 층이다. 그래서 표를 검사하지 말고 **소스를 스캔**한다(`LocalizedUILiteralTests`):
  `Sources/PokeTokenBar/UI/**` 의 문자열 리터럴에 한글이 있으면 실패. 한국어 *주석*은 하우스 스타일이라
  허용해야 해서 정규식이 아니라 문자 순회로 문자열/주석 상태를 추적한다 — `"https://x//경로"` 처럼
  리터럴 안의 `//` 를 주석으로 오인하면 진짜 결함을 놓친다(역검증에서 이 케이스로 반증함).
  새 프로바이더 UI 를 붙일 땐 같은 부류의 형제 문구(여기선 `claudeAuthExpiredTitle/Hint`)를 먼저 찾아
  문안 구조까지 맞춘다 — 문구만 새로 지으면 같은 화면에서 두 안내가 다른 말투로 갈린다.
- **`localizedCaseInsensitiveContains` ignores case, not diacritics.** Pokédex and Catch Log search
  promised accent-insensitive names but each screen had its own matcher built on it, so "flabebe"
  missed Flabébé; the tests only searched ASCII names. Name search goes through the one shared
  `CompanionStore.DexSearchMatcher` (`.caseInsensitive` + `.diacriticInsensitive`), and any new
  searchable list reuses it instead of adding a matcher. Guard:
  `testNameSearchIgnoresCaseAndDiacriticsInPokedexAndCatchLog` queries both screens.

- **팝오버 세로 `ScrollView` 는 콘텐츠 안쪽에 스크롤러 레인을 비운다 — `.reservesScrollerLane()`.**
  홈 탭을 `ScrollView` + 고정 520pt 로 감싸자(상점·가방·도감과 같은 높이), 오른쪽 끝에 붙은 수치(오늘 비용·Peak·추이 막대
  "오늘" 칸)를 스크롤러가 가렸다. 두 경로가 있다: ① 얇은 오버레이 스크롤러(기본)는 스크롤 중 콘텐츠
  위에 뜬다 — 상점·가방·도감 카드의 "구매" 버튼 끝도 같다. ② "스크롤 막대 항상 표시"에선 SwiftUI 가
  **넘칠 때만** legacy 거터(~15pt)를 예약하는데, 홈 콘텐츠가 520pt 보다 짧으면(실측 477.5pt) 거터 없이
  332pt 전폭으로 깔리고 빈 트랙이 그 위에 그려진다.
  **왜 못 걸렀나:** 고정 높이 변경은 "팝오버가 화면 밖으로 넘친다"만 검증했고, 스크롤러와 콘텐츠의 겹침은 어떤
  테스트도 보지 않았다. 오버레이 스크롤러는 스크롤할 때만 보여 정지 스크린샷에도 안 잡힌다.
  **수정:** 스크롤바를 숨기지 않는다(`.scrollIndicators(.never)` 는 스크롤 위치 단서를 없애고,
  사용자가 고른 "항상 표시" 설정을 무시한다). 대신 스크롤 콘텐츠에 trailing 12pt 를 항상 비운다
  (`PopoverMetrics.scrollerInset`) — 스크롤 여부와 무관하게 비워 탭 간 폭이 같다. 설정은 자체 16pt
  패딩이 있어 제외.
  **함정:** `.contentMargins(.trailing, _, for: .scrollContent)` 는 안 된다 — AppKit 이 오버레이
  스크롤러를 콘텐츠 인셋만큼 안쪽으로 옮겨 여전히 텍스트 위에 뜬다(렌더로 확인). 반드시 콘텐츠 **안쪽**
  패딩이어야 한다. 또 스크롤 안에서 폭을 고정하는 자식은 `scrollContentWidth` 를 써야 한다 — 제안 폭보다
  넓은 자식 하나가 열 전체를 다시 전폭으로 넓힌다(`frame(width:)`·`minWidth` 332 자식으로 재현).
  진화 라인의 현재 셀 폭(홈 310pt·도감 302pt)으로는 이 범위에 안 들어 실제 오버플로는 없지만, 페이징
  폭·페이드가 실제 보이는 폭과 맞도록 `scrollContentWidth` 로 바꿨다.
  **회귀 가드:** `ScrollerLaneTests` 가 `Sources/PokeTokenBar/UI` 의 모든 세로 `ScrollView` 가 자기
  클로저 안에서 `.reservesScrollerLane()` 을 쓰는지 괄호 매칭으로 검사한다(주석·문자열 제외, 바깥에 붙인
  패딩은 스크롤러까지 밀어 불인정). 다섯 곳 각각을 빼면 해당 `파일:줄` 로 실패하는 것을 확인했다.
- **A view that sets the cursor must reset it when it disappears, not only when hover ends.** Dex
  links (#394) used `.pointerStyle(.link)`. Clicking one navigates the link away while the pointer is
  still on it, so no hover-ended event arrives and the hand cursor stuck on the next screen. Nothing
  caught it: hover can't be synthesized in tests (offscreen `mouseMoved` events don't drive SwiftUI
  hover), and the PR screenshots were offscreen renders with no cursor. `DexEntryLink` now sets the
  cursor from `onContinuousHover` and resets it in `onDisappear` (only if it set it), via the pure
  `DexEntryLink.cursor(after:wasHovered:)`. **Regression guard:** `DexEntryLinkCursorTests`; with the
  disappear reset removed, it fails.
  **Test trap:** in the test process `NSCursor.arrow` compares equal to `nil` (`nil == .arrow` is
  true), so an `XCTAssertEqual` on `NSCursor?` passes no matter what. Decide with a plain enum and map
  to `NSCursor` only at the call site.

- **숫자 표기 구간은 원값이 아니라 반올림된 문자열로 판정한다.**
  `TokenFormatter.percent` 는 `value == value.rounded()` 로 정수 여부를 보고 아니면 `%.1f` 를 찍었다 —
  79.96 은 정수가 아니라 `%.1f` 로 가서 "80.0%" 가 됐다(88% 는 "88%" 인데 80% 만 소수점). `costCompact` 도
  `usd < 100` 을 원값으로 판정해 99.96 → "$100.0", 9 999.6 → "$10000"(K 구간 대신 5자리)이 나왔다.
  Cursor `usedPercent`·잔여 모드 `100 − x`·리캡 증감 `abs(delta)*100`·토큰 단가 기반 비용은 전부 임의의
  소수라 메뉴바·팝오버·알림에 실제로 나온다.
  **왜 못 걸렀나:** `testFormatterEdges` 는 구간 한가운데 값(88, 88.35, 9.54, 311.4)만 넣었다. 반올림이
  구간 경계를 넘는 값(x.95 이상)이 없으면 "판정 후 반올림" 순서 결함은 보이지 않는다.
  **수정:** 먼저 그 구간의 정밀도로 포맷하고, 그 문자열(파싱값)로 구간을 고른다.
  **회귀 가드:** `testFormatterRoundingBoundaries` — 경계 직전·직후 쌍(79.96/79.94, 99.96/99.94,
  9 999.6/9 999.4). 수정 전 코드로 5건 실패 확인. 스윕: `L.difficultyValue` 도 같은 모양이지만
  `snapDifficulty` 가 유효숫자 2자리로 스냅해 경계 넘는 입력이 존재하지 않아 손대지 않았다.

- **아이콘만 있는 `.plain` 버튼은 히트 영역을 명시한다(#379).** `.plain` 버튼은 라벨 프레임만 클릭되므로
  `Image(systemName:)` 하나를 라벨로 쓰면 글리프 크기(도감 셰브론은 약 7×12pt)가 곧 클릭 영역이라 자주
  빗나갔다. 라벨에 `.frame(width:height:)` + `.contentShape(Rectangle())` 로 최소 24~28pt 를 준다 —
  시각 위치를 지켜야 하면 바깥 음수 패딩으로 레이아웃 폭을 되돌린다(`DexPageButton`). 기존 렌더 테스트는
  픽셀·텍스트만 봤지 클릭 도달 여부는 안 봐서 못 걸렀다. **회귀:** `DexPageButtonHitAreaTests` 가 글리프
  밖·히트 영역 안 지점에 합성 마우스 이벤트를 보내 액션 발화를 확인한다. 스윕: 같은 형태의 나머지
  (`questionmark.circle` 키체인 도움말, 검색 지우기 `xmark.circle.fill`)는 채워진 원형 글리프라 라벨
  프레임이 이미 아이콘 전체라 제외.

## 에너지 (상시 표시 애니메이션)

- **절전용 정지 상태는 짝 알림 하나에만 복구를 맡기지 마라.** `screensDidSleep` 이 폴링 타이머를 끄고
  `screensDidWake` 만 되살렸다. wake 알림을 놓치면 폴링이 영영 멈추고, 자정 `NSCalendarDayChanged` 갱신이
  남긴 빈 스냅샷(menuTitle "0", providers [])이 재시작 전까지 굳었다(#350, `lastError` 도 비어 무증상).
  **왜 못 걸렀나:** 정지/재개 경로에 테스트가 하나도 없었고, 실기기에서는 알림이 대개 짝지어 와서 재현이
  안 됐다. → 정지 중엔 5분 점검 타이머가 실제 디스플레이 상태(`CGDisplayIsAsleep`)를 보고 복구하고,
  `didWake`·모든 `refresh()` 진입도 같은 검사를 한다. 회귀 가드: `UsageStoreTests` 의
  `testSuspendedPollingProbe*`·`testSystemWakeResumes*`·`testRefreshWhileDisplays*`.

- **메뉴바 상태아이템 = idle CPU 저격수 (두 규칙 필수).** 실측: 라이브 앱 idle ~14% CPU → 수정 후 ~2%.
  ① **`statusItem.button.image` 대입은 반드시 `setDisableActions` 트랜잭션 안에서** (`AppDelegate.setStatusImage`).
  레이어 백드 `NSStatusBarButton` 은 이미지 대입마다 `NSStatusItemScene` 암묵적 전환 애니메이션
  (`updateSettings:transition:` → `NSAnimationContext runAnimationGroup:`)을 돌려 상태바를 재합성한다 —
  5fps 스프라이트 루프면 이 전환이 CPU를 먹는다. `CATransaction.begin()/setDisableActions(true)/commit()` 로
  즉시 반영해 전환을 없앤다(애니메이션은 유지). ② **`.transient` NSPopover 는 `contentViewController` 를
  평생 보유**해 닫혀도 `NSHostingView` 트리가 상주하며 매 디스플레이 사이클 재레이아웃된다(특히
  `Text(_, style:.relative)` 가 `requestUpdate` 로 self-invalidation → `StackLayout.placeChildren` 폭주). 위
  전환 CA 커밋이 이 레이아웃을 flush해 둘이 곱해진다. → `NSPopoverDelegate.popoverDidClose` 에서
  `contentViewController = nil`, 열 때 재생성(`buildPopoverContent`). ③ 메뉴 애니는 팝오버 열림 중 정지
  (`menuShouldAnimate` 에 `!popover.isShown`) — 팝오버 SpriteView가 이미 애니메이션하고, 트래킹 중 상태아이콘
  리드로우는 WindowServer 부하(데스크톱 비컨볼) 위험. **status-item 전용 앱은 occlusion 이 실제로 잘 안
  떠서**(앱이 status item 표시 중엔 occluded 안 됨) occlusion 게이팅은 보조 — 슬립/열림 게이팅이 실질 방어.
  검증 함정: bare/`open -n` 보조 인스턴스는 애니메이션이 안 돌아 14%를 **재현 못 함** → 실측은 설치된
  primary 앱 교체로만. **배터리(idle wakeup) 차원:** CPU% 낮아도 button.image 대입마다 레이어 dirty →
  CA 커밋 → WindowServer 디스플레이 사이클 왕복이 wakeup을 증폭한다(실측 ~47 wakeup/s). `setStatusImage`
  diff-gate(동일 프레임 객체 재대입 스킵 — 애니 프레임은 서로 다른 객체라 정상 통과) + GIF fps 하한
  (`AppDelegate.menuFrameFloor`, 당시 0.4s≈2.5fps) + `Timer.tolerance` 0.5(코얼레싱)로 ~5 wakeup/s(−89%),
  애니메이션 유지. **캡 값 자체는 튜닝 가능하고 0 만 금지**다 — 세 대책 중 CPU 14%의 주범은 CA 전환·팝오버
  상주였고 fps 캡의 몫은 wakeup 을 프레임 수에 비례해 줄이는 것뿐이다(22px 에서도 2.5fps 는 느리다는
  지적이 있어 값을 사용자 선택으로 열었다 — `UsageStore.AnimationQuality` 의 0.4/0.2/0.1. CA 전환이
  제거된 뒤라 14% 당시와 같은 조건이 아니다. 단 **fps 를 올리면 CPU 는 실제로 오른다**: 실측 idle
  0.2s/tol 0.5 = 1.8% → 0.1s/tol 0.1 = 5.1%(2.8배). "CA 전환이 주범이었으니 fps 는 공짜"가 아니라,
  주범이 사라진 만큼의 여유가 생긴 것뿐이다. 그래서 **기본값은 이 설정 이전과 같은 0.4s(powerSaver)**
  이고, 더 부드러운 쪽은 opt-in 이다).
  배터리-vs-AC/thermal 적응·CADisplayLink
  전환은 1인 로컬 노트북 기준 수확체감으로 판정, 미도입(필요 시 Agent Team 계획 참조). (Agent Team 조사 + 실측, 2026-07-22.)
- **프레임 교체는 `button.image` 대입이 아니라 `spriteLayer.contents` 로 한다 — 전환 억제와 다른 축이다.**
  `setDisableActions` 는 NSStatusItemScene *전환 애니메이션* 을 없앨 뿐, 대입 자체가 유발하는 **버튼
  재드로잉**(`NSViewBackingLayer display` → `_NSViewDrawRect`)은 그대로 남는다. 그 재드로잉에는 스프라이트
  22px 뿐 아니라 **2줄 attributedTitle 텍스트 렌더**가 통째로 포함돼, 5fps 루프에서 상시로 깔린다.
  프레임 픽셀을 전용 서브레이어(`AppDelegate.spriteLayer`)의 `contents` 로 넣으면 이미 업로드된 비트맵을
  바꿔 끼우는 것뿐이라 드로잉 경로를 아예 타지 않는다. `button.image` 는 폭 확보용 **투명 자리표시자**만
  두고(크기가 바뀔 때만 재대입) `imagePosition`·텍스트 배치·상태아이템 폭 계산은 AppKit 에 그대로 맡긴다.
  **실측** — ① A/B 프로브(같은 타이머·5fps·2줄 타이틀·60초×2라운드, `/tmp/ptb-probe.swift` 형태):
  `button.image`+CATransaction 2.00ms/프레임 · CATransaction 없이 3.51ms · **`layer.contents` 0.27ms**.
  ② 라이브 앱 `sample` 전후(메인스레드 샘플 비중): 타이머 경로 235/17212(1.37%) → 33/16581(0.20%),
  `CA::Transaction::commit` 163 → 14, `_NSViewDrawRect` 105 → **0**. 타이틀을 끄고 재면 2.00 → 1.43ms 라
  텍스트 렌더는 기여분의 일부일 뿐이고 나머지는 뷰 드로잉 왕복 자체다(= 텍스트만 손봐선 안 없어진다).
  `contentsScale` 은 화면이 아니라 **비트맵 자신의 픽셀/포인트 비율**을 따라야 한다 — 프레임은 `lockFocus`
  합성 시점의 백킹 스케일로 픽셀이 굳으므로, 화면에서 읽으면 1x 외부 모니터에서 스프라이트가 2배가 된다.
  **5-whys(왜 여태 안 보였나):** ① 14%→2% 를 만든 주범(CA 전환·팝오버 상주)이 워낙 커서, 남은 2% 는
  "프레임 수에 비례하는 어쩔 수 없는 비용"으로 읽혔다 — 실제로는 성격이 다른 축이 하나 더 있었다.
  ② 판정을 CPU% 로만 해서 "2% 면 충분히 낮다"에서 멈췄다. 콜스택을 뜨자 그 2% 안에서 드로잉 경로가
  단일 최대 항목으로 드러났다(추정이 아니라 `sample` 로 봐야 보이는 층). ③ fps·tolerance 처럼 *얼마나
  자주* 축만 튜닝 대상으로 보고, *한 번에 얼마나 비싼가* 축은 손댈 수 없는 상수로 취급했다.
  **회귀 방지:** 변환이 실패하면 `setStatusImage` 가 조용히 `button.image` 폴백으로 떨어져 애니메이션은
  멀쩡해 보이는 채로 절감만 사라진다(무성 실패) → `testMenuBarFramesConvertToLayerBitmaps` 가 전 스프라이트
  형태·bob 위상에서 변환을 못 박고, 빈 이미지로 **nil 이 실제 도달 가능함**까지 함께 단언한다(주입 검증).
  스케일은 `testSpriteContentsScaleFollowsTheBitmapNotTheScreen`. (실측 2026-09-01.)
- **fps 캡은 hold 가 아니라 decimate 다 — `max(floor, delay)` 는 애니메이션을 슬로모션으로 만든다.**
  프레임 delay 에 하한을 걸면(`max(floor, delay)`) 프레임 *수* 는 그대로라 각 프레임이 늘어나고, 결과적으로
  **루프 전체가 느려진다.** Gen-V 스프라이트는 55프레임×0.05s(=2.75s, 20fps)라 floor 0.4s 에서 22s 루프
  = **1/8 속도**가 됐다(메뉴바·플로팅 펫 둘 다). 올바른 적용은 누적 delay 가 floor 를 넘을 때만 프레임을
  내보내 **루프 길이를 보존**하는 것(`GIFDecoder.capFrameRate`) — 같은 wakeup 예산에서 속도가 원본이 되고,
  floor 0.4s 면 합성할 프레임이 55→6개로 줄어 오히려 가볍다.
  **5-whys(왜 안 걸렸나):** ① 원 근거가 "22px 에선 2.5fps 와 5fps 가 구분 안 된다"였는데 이는 *프레임
  레이트* 에만 맞는 말이고 *재생 속도* 8배 지연은 시야에 없었다. ② 테스트(`frameDelay(base:floor:)`)가
  **프레임 1개 단위**로만 검증해 — `max(0.1,0.4)==0.4` — 프레임이 55개 쌓였을 때 루프가 8배가 되는 걸
  구조적으로 볼 수 없었다(결함 트리거와 다른 경로로 통과하는 전형). ③ 2프레임 bob 은 늘리기와 솎아내기가
  같은 결과라 이 결함이 드러나지 않았고, bob 과 GIF 를 같은 하한으로 다룬 게 착시를 굳혔다.
  **영구 캡처:** 단일 프레임이 아니라 **루프 총 길이**를 단정한다(`testCapPreservesPlaybackSpeed` —
  옛 hold 방식 주입 시 11.0s/22.0s 를 잡고 실패 확인). 오용된 API `SpriteView.frameDelay` 는 제거했다.
  (사용자 리포트 "툴바 포켓몬이 팝오버보다 느리다", 2026-08-20.)
- **`Timer.tolerance`(및 `Task.sleep(tolerance:)`)는 곧 재생 지연의 상한이다.** tolerance 는 **늦게만**
  발화시킨다(Apple: "fire the timer later than the scheduled time, up to the tolerance"). 배수 0.5 는
  코얼레싱 강도가 아니라 "루프가 최대 1.5배까지 늘어져도 좋다"는 선언이었다 — 2.75s 루프가 최대 4.13s 가
  되어, `tolerance: .zero` 로 정확히 도는 팝오버와 나란히 보면 메뉴바만 느려 보였다(같은 리포트의 두 번째
  원인). 상시 애니메이션 표면에서 이 배수를 정할 땐 **wakeup 절약과 재생 지연을 같이 적어라** — 현재 0.1
  (지연 ≤10%). 가드: `testToleranceDoesNotVisiblyStretchPlayback`(>0 로 코얼레싱 유지 + 최악 지연 ≤15%).
- **항상 뜬 애니메이션 표면은 메뉴바와 같은 idle 규율을 공유한다.** 플로팅 펫(`FloatingPetPanel`)처럼 상시
  표시되는 두 번째 GIF 표면을 더할 땐 메뉴바 규율을 그대로 상속해야 회귀(#102 후속)를 안 만든다. **규율 =
  "캡이 존재한다(>0)"이며 값의 일치가 아니다** — 표면이 크면 같은 fps 에서도 끊김이 더 보여 값은 갈릴 수
  있다(현재는 두 표면이 사용자 설정 `UsageStore.AnimationQuality` 하나를 공유한다 — 표면별로 값을
  갈라야 할 근거가 생기면 그때 프리셋에서 표면별 값을 뽑아라): ① GIF fps 하한
  (`SpriteView(minFrameDelay:)` — 펫은 `store.animationQuality.frameFloor`, 메뉴바는
  `AppDelegate.menuFrameFloor`, 팝오버 등 *일시적* 표시는 0=네이티브) + `Task.sleep(for:tolerance:)` 코얼레싱, ② 저전력 모드 정적화(`FloatingPetController.shouldAnimate(lowPower:)`
  — `NSProcessInfoPowerStateDidChange` 관찰 후 콘텐츠 재구성), ③ 숨김/슬립 시 `contentView=nil` 로 프레임 루프 정지
  (팝오버 `popoverDidClose` 패턴). 회귀 가드: `FloatingPetEnergyTests`(fps 하한 clamp·`frameFloor>0`·팝오버 불변·
  low-power 정적화 순수 판정 — SwiftUI `.task` 타이밍 자체는 호스트 없이 xctest 불가라 순수 경로만 잠금).
  **가드 비대칭 주의:** 펫 캡만 상수로 잠겨 있었고 메뉴바 캡은 인라인 리터럴 `max(0.4, delay)` 여서
  *캡이 통째로 사라져도 테스트가 못 잡았다*. 지금은 두 표면이 같은 프리셋 값을 읽어 비대칭 자체가
  구조적으로 불가능하고, 가드는 프리셋 계약에 걸린다(`testNoAnimationQualityPresetDisablesTheCap`,
  `testTransientSurfaceIsTheOnlyUncappedOne` — 캡=0 주입으로 실패 확인). 상시 표시 표면을 더할 땐
  캡을 반드시 **이름 있는 값**으로 두고 `>0` 를 단정한다. occlusion 게이팅은
  all-spaces/`.floating` 펫이 실제로 거의 안 가려져 메뉴바와 동일 수확체감으로 미도입. (#102 리뷰 지적 반영, 2026-07-22.)

## 알림

- **Codex 사탕은 사용률 하락을 관측해야 다시 지급한다.** Codex는 구독 한도를 다 써도 credits로
  같은 세션을 계속 사용한다. 실제 로그에서도 credits 잔액이 감소하는 동안 주간 사용률은 100%,
  `resets_at`은 같은 값으로 유지됐다. 사용자는 이 상태에서 매 새로고침마다 사탕을 받았다고 보고했다.
  같은 epoch 반복 조회와 ±1초 지터는 #375의 `isNewEpoch`가 이미 막으므로, 보고된 반복 지급의 직접
  원인은 아직 확정하지 못했다. 다만 `evaluateCandyGrants`에는 리셋 시각이 창 규모(세션 30분, 주간
  24시간) 이상 전진하면 100%가 유지돼도 지급 기록을 지우는 경로가 남아 있다. #375 테스트도 Codex 키로
  큰 epoch 전진 시 재지급을 기대했고, credits 사용 중에도 그 기대가 맞는지는 검증하지 않았다.
  새 기준은 Codex primary와 secondary 창에 `epoch`를 넘기지 않아, epoch 변화만으로 지급 기록을 지우지
  않는 것이다. 판정 함수의 기존 계약(`epoch == nil`이면 사용률 하락으로만 재무장)을 그대로 쓰므로 별도
  플래그를 두지 않는다. 기존 세이브에 남은 Codex `candyWindowEpoch`는 더 읽히지 않는다.
  100% 미만을 관측한 뒤 다시 100%에 도달하면 지급한다. credits 보유 여부와 잔액은 지급 조건이 아니다. 앱 종료나 슬립 중 리셋과 재소진이 끝나 중간 사용률을 못 봤으면
  재지급하지 않는다. 최초 시드와 기존 지급 원장은 유지하고, 이미 지급한 사탕은 회수하지 않는다.
  스윕 결과 지급 기록 해제는 `CompanionStore`의 epoch 변경과 사용률 하락 두 경로에만 있고,
  `SaveTransfer`는 원장을 병합해 유지한다. Claude와 Antigravity는 기존 epoch 재무장을 유지한다.
  회귀 가드: `testCodexCreditsAtFullLimitDoNotRegrantWithoutUtilizationDrop`은 app-server 응답을 디코딩해
  `UsageStore → candyEligibleWindows → grantCandies`를 검증한다. primary가 주간인 실제 형태와
  primary=세션, secondary=주간 형태를 모두 다룬다. 잔액 감소, 동일 시각, 지터 왕복, 다음 epoch에서도
  추가 지급이 없고, 99%→100%에만 재지급한다. `testEligibleWindowsCodexOmitsResetEpoch`는 `resetsAt`이
  있는 응답에서도 Codex 창의 `epoch`가 비어 있는지 확인한다. 최초 시드, 재시작, 한도 조회 누락,
  재무장 영속과 Claude, Antigravity epoch 재지급도 별도 테스트로 검증한다. Codex 창에 `epoch`를
  되살리는 결함을 주입해 회귀 테스트가 실패하는 것을 확인했다.

- **사탕 재무장도 util dip 만 믿지 마라 — 창 epoch 를 같이 보되, 휘발성 지터에 재무장되지 않게 하라.**
  Codex는 위 사용률 관측 기준을 따른다. 지급 key 는 안정
  (`claude.fiveHour`)이어야 알림 dedup 과 같은 이유로 `resets_at` 을 key 에 넣으면 안 된다. 그런데
  재무장을 *오직* utilization&lt;100 관측에만 걸면, Mac 이 리셋 구간을 잠자거나 앱이 꺼져 있는 동안
  창이 바뀌고 다음 poll 이 다시 100%면 `candyGrantTier` 가 영원히 1 로 남아 "한도를 여러 번
  찍었는데 사탕이 안 온다"가 된다(#326). 해결: `candyWindowEpoch[key]=resets_at` 을 영속하고, 같은
  key 에서 epoch 가 바뀌면 util 과 무관하게 tier 를 비운 뒤 100%면 재지급. nil→첫 epoch 는 재무장이
  아니다(구세이브 업그레이드 폭탄 방지).
  **그러나 날 것의 epoch 문자열을 단순 `!=` 로 비교하면 안 된다**: Anthropic API 가 매 응답 새로 매기는
  마이크로초(`...00.928794` vs `...00.935515`)나 Codex app-server 의 ±1s 지터, 롤링 5h 창의 분 단위 드리프트로
  인해 매 poll(60초)마다 새 epoch 로 오판되어 100% 상태에서 사탕이 매분 무한 지급되는 결함이 터졌다.
  방지: ① `UsageStore` 에서 ISO8601 초 단위 정규화로 마이크로초 휘발성 제거, ② `CompanionStore.isNewEpoch` 에서
  타임스탬프 차이를 파싱해 창 규모(세션 ≥30분, 주간 ≥24시간) 이상 전진했을 때만 실제 리셋으로 인정(지터·1분 드리프트 차단).
  회귀 가드: `testRearmWhenWindowEpochAdvancesWhileStillAt100`·`testGrantAfterSeedWhenEpochAdvancesWithoutUtilDip`·
  `testLearningEpochForFirstTimeDoesNotRegrant`·`testVolatileMicrosecondEpochDoesNotRegrant`·
  `testCodexJitterEpochDoesNotRegrant`·`testRollingWindowMinorDriftDoesNotRegrant`·`testSessionFullResetWhileStillAt100Regrants`.

- **휘발성 필드를 dedup/identity 키에 쓰지 마라.** 매 fetch/refresh 마다 값이 변하는 필드(예: rolling
  한도 창의 `resets_at`)를 알림 중복방지 키에 넣으면 매번 새 키가 되어 dedup 이 무력화된다 — 주간 한도
  알림이 80·81·84…갱신마다 반복되던 회귀. 임계값 알림은 **엣지 트리거**(직전 tier 보다 높아진 순간만
  발화, 경고선 아래로 내려가면 재무장)로 구현하고, 판정은 부수효과(실 알림 전송·`.app` 번들 가드)와
  분리한 **순수 함수**(`UsageStore.evaluateLimitAlerts`)로 테스트한다 — 번들 가드 때문에 실 발화 경로는
  xctest 에서 조기 return 되어 커버 불가였던 게 무테스트의 원인.

## 상태 파일 이전·병합

- **상태 파일을 옮기거나 합칠 땐 "진행"과 "이 기기 장부"를 먼저 분류하라.** 같은 파일에 살아도 성격이
  다르다 — `usedSinceInstall`·`dex`·`inventory`·`candyGrantTier` 는 어느 기기에서든 참인 **진행**이고,
  `claimedTodayTokens`·`lastDate`·`installBaselineSet` 은 *그 기기가* 어디까지 적립했나를 적은 **로컬
  장부**다. 장부를 그대로 들여오면 옛 기기의 오늘 최고치가 문턱이 되어 `update` 의
  `todayTokens > claimedTodayTokens` 게이트가 이전 당일 내내 거짓 → 새 기기 사용분이 조용히 안 잡힌다
  (자정에 저절로 낫기 때문에 버그로 안 보인다). 반대로 계정 전역 근거로 만들어진 원장(`candyGrantTier`
  — 한도 창 key)은 **버리면** 같은 창에서 재지급된다. 이전·병합 경로를 만들 땐 필드를 전수로 이 두 부류에
  넣어 보고, 로컬 장부만 새 기기 기준으로 다시 잡는다(`SaveTransfer.rebasedForThisDevice`). 회귀 가드:
  `testTransferDayTokensStillCountAfterRebase` — 재정렬 없는 대조군을 같이 돌려 결함 조건이 살아 있는지도
  함께 확인한다(테스트가 트리거 브랜치를 실제로 밟는지 보증).
- **Read a rotated file into memory before any write that can prune it.** Snapshot restore took
  the pre-restore safety snapshot first; at exactly `maxSnapshotsToKeep` files that 11th snapshot
  pruned the oldest one, so restoring the oldest entry read a deleted file. The restore test only
  used two snapshots, below the retention limit where pruning never runs. Load and validate the
  selected snapshot first, then write the safety snapshot and apply the in-memory data; an
  unreadable selection must fail before anything is written or pruned.
  Guards: `testRestoreOldestSnapshotAtRetentionLimit`,
  `testRestoreUnreadableSnapshotLeavesStateAndSnapshotsUntouched`.
- **정규화는 "디코드 가능한데 쓰면 트랩인 값"까지 — 체인 내 중복 종 id.** `DexEntry.chainOrder`·
  `MonState.pathIDs` 에 같은 종이 두 번 들어간 세이브(손편집·외부 불러오기)는 디코드에 성공하지만,
  도감 이름 조회(`dexResolveChainNames` 오프라인·온라인 양쪽)·놓아주기·졸업이 그 배열로
  `Dictionary(uniqueKeysWithValues:)` 를 만들어 `Duplicate values for key` 로 앱이 죽는다. 디코드 성공이라
  `.corrupt` 복구도 안 걸린다.
  **왜 못 걸렀나:** `sanitized` 는 수치 트랩(토큰 상한·`totalForms`)만 다뤘고, 컬렉션 불변식(중복 없음)은
  "정상 플레이로는 안 생긴다"는 이유로 검사 대상이 아니었다 — 그러나 이 함수의 존재 이유가 손편집 입력이다.
  **수정:** `sanitized` 에서 `chainOrder`·`pathIDs`·`plannedPathIDs` 의 첫 등장만 남기고, `stageIndex` 는
  dedupe 전의 현재 종 위치로 다시 맞춘다. 디스크 로드·스냅샷 복구·불러오기가 모두 이 함수를 지난다.
  **회귀 가드:** `SaveTransferTests.testDuplicateSpeciesInSavedChainsAreRemovedOnLoad` — 수정 전엔
  `Fatal error: Duplicate values for key: '1'` 로 프로세스가 죽는 것을 확인.
  **스윕:** `CompanionStore` 의 나머지(`claimedTodayTokensByProvider` 키)는 딕셔너리 키라 유일하다. 세이브
  밖의 사용처(로그 스캔·PokéAPI 스탯)는 이 입력 경로가 아니라 범위 밖.

## 렌더 기하 (스프라이트·이미지)

- **`.resizable()` + `.frame(w:h:)` 는 "맞춤"이 아니라 "늘여 채움"이다.** 대조 없이 정사각 프레임에 넣으면
  비정사각 원본은 그대로 왜곡된다. 이 부류가 오래 안 잡힌 이유가 핵심이다 — **정적 자산이 전부 정사각이라
  증상이 안 났다**(종 PNG 96×96, 아이템 30×30). 왜곡은 캔버스가 종마다 크롭된 **Gen-V 움직이는 GIF**
  에서만 드러났다(잭키 #325 는 36×66 → 가로 1.83배 뚱뚱, 피카츄 #25 50×46, 팬텀 #143 74×75). 즉 정적
  경로만 검증한 테스트는 통과하면서 GIF 경로를 통째로 비워 둔다. 규율은 셋이다:
  ① 원본 비율은 한 곳(`SpriteFit.size`)에서만 계산하고 **모든 렌더 경로가 그걸 공유한다** — SwiftUI
  (`SpriteView`·`ItemIconView`)든 AppKit `draw(in:)`(메뉴바 `menuBarLayout`)든.
  ② **바깥 슬롯은 정사각으로 유지하고 안쪽 이미지만 줄인다** — 진화 라인·도감 그리드의 폭 계산
  (`EvoLineView.rowWidth`)이 칸을 정사각으로 전제하므로 바깥을 건드리면 레이아웃이 흔들린다.
  (메뉴바는 예외: 세로 22 고정 + 가로는 맞춘 폭 — 정사각 고정이면 세로로 긴 종 좌우에 죽은 여백이 생겨
  사용량 숫자와 벌어진다.)
  ③ **크기가 0 인 원본**(디코드 실패)은 0 나눗셈이 되므로 정사각 폴백으로 막는다.
  회귀 가드(`SpriteAspectRatioTests`)는 실제 PokeAPI 캔버스 치수를 넣고, **"비정사각이 정사각으로 나오지
  않는다"는 트리거 명제를 따로 둔다** — 이게 없으면 원본이 애초에 정사각인 케이스로도 전부 통과한다.
- **In a fixed-height slot, fit the height, not a square.** The menu bar still fitted a 20pt
  square after the fix above, so a wide canvas was sized by its width: Swanna #581 (137×69) came out
  10pt tall, Tynamo #602 (57×19) under 7pt, and 345 of the 649 species missed the full 20pt height.
  The tests missed it because their widest fixture was Pikachu (50×46), where width and height
  barely differ, and the wide case asserted the square rule ("fills the 20pt content box" on the
  width). `menuBarLayout` now fits 20pt tall up to `menuBarSpriteMaxWidth` (36pt, 645/649 at full
  height). Measure a new cap against every canvas in the dex, not the cached few; the guard is
  `testWideSpriteFillsMenuBarHeightUntilTheWidthCap` with the real Swanna and Tynamo canvases.

## 프로세스 제어·업데이트

- **"나중에"는 이 버전을 다시 안 보여 주는 스킵이지, 다음에 또 물어보기가 아니다.** `skipCurrent()` 가
  `skippedUpdateVersion` 에 한 번 쓰면 `check()` 는 그 태그를 `available` 에서 빼고, Settings 의
  `else` 는 `available == nil` 을 "최신"으로 읽는다. 배너를 숨기는 것과 최신임을 선언하는 것은 다른
  상태다. 스킵한 릴리스는 `skipped` 로 남기고 Settings 는 "건너뜀" + 업데이트/다시 알리기를 보여 준다.
  더 새 태그는 배너로 돌아온다. 회귀: `testSkippedReleaseStaysVisibleAndANewerOneReturnsToTheBanner`,
  `testShowAgainRestoresTheBannerAndUpdateUsesTheSkippedRelease`.

- **쿨다운 스탬프는 *검증까지 통과한* 조회에만 찍는다.** `UpdateChecker.check` 가 GitHub 호출 *전에*
  `lastChecked` 를 쓰면 네트워크·파싱 실패도 30분 쿨다운을 시작해, 팝오버를 다시 열어도(`minInterval`
  디바운스) 재시도가 막히고 배너가 조용히 안 뜬다. "응답을 받았다"도 성공이 아니다 — 태그가 `MAJOR.MINOR.PATCH`
  가 아니면(`v2.6.0-beta.1`·`latest`·`v2.5`) `isNewer` 가 숫자 아닌 부분을 0 으로 읽어 prerelease 가 정식과
  같게, 쓰레기가 `0.0.0` 으로 비교된다. 실패·불안전 URL·지원하지 않는 태그는 스탬프하지 않고, 정규화
  (`normalizedReleaseVersion`)까지 통과한 릴리스만 스탬프한다. 조기 스탬프가 없어지면 겹친 `check()` 가
  동시에 나갈 수 있으므로 in-flight 가드도 둔다. 회귀(세 가드 각각 결함 주입으로 실패 확인):
  `testFailedCheckDoesNotStartTheCooldown`, `testRejectedReleaseUrlDoesNotStartTheCooldown`,
  `testMalformedOrPrereleaseTagIsAFailedCheckAndDoesNotBlockTheNextOne`, `testOverlappingChecksShareOneFetch`.

- **`pgrep -x <name>` 은 실행 파일의 정체성 검사이지, 기다리는 특정 프로세스에 대한 검사가 아니다.**
  중복 인스턴스가 떠 있는 동안 실행될 수 있는 모든 wait-for-exit 루프는 PID를 받아야 한다. `UpdateChecker`가
  자동 업데이트 시 앱 종료를 기다릴 때 `pgrep -x PokeTokenBar`를 쓰면, 중복 인스턴스가 살아있는 동안 루프를
  결코 빠져나오지 못하고 20초 타임아웃을 온전히 소모한다(#175). `ProcessInfo.processInfo.processIdentifier`로
  종료 대상 프로세스 PID를 전달하고 `kill -0 "$3"`로 특정 프로세스의 종료를 대기한다.

## 뷰 수명과 외부 자원

- **탭 전환은 뷰를 파괴하지만, 뷰가 심은 클로저는 그 뷰의 `@State` 상자를 계속 붙잡는다.** SwiftUI
  뷰는 값 타입이라 "뷰가 사라지면 그 안의 것도 사라진다" 는 직관이 통하지 않는다 — 콜백이 뷰 구조체
  복사본을 캡처하면 그 복사본이 `@State` 상자를 붙잡고, 상자가 세션과 트랜스포트를 붙잡아 화면 없이
  살아남는다. `PopoverView` 의 `else if nav.tab == .trade { TradeView(store:) }` 는 탭을 옮기는 순간
  `TradeView` 를 트리에서 걷어내는데, `TradeView` 에 `.onDisappear` 가 없어 고아가 된 `TradeSession` 이
  상대의 `.accept` 를 계속 받아 `onReadyToCommit` → `CompanionStore.applyTradeCommit` 까지 실행했다.
  **누수가 아니라 세이브 변경이 문제다** — 사용자가 다른 탭을 보는 사이 되돌릴 수 없는 변경이 일어나고,
  그 백업 경로는 버려진 상자에 적혀 영영 화면에 안 뜬다. 게다가 탭으로 돌아오면 새 상자가 `.idle` 로
  시작해, 아직 연결·광고 중인 고아 위에 두 번째 세션이 겹친다.
  규율: **뷰가 네트워크 연결·타이머·`Task`·세션을 `@State` 로 쥐면 `.onDisappear` 에서 반드시 놓는다.**
  해제는 참조를 버리기 전에 **콜백부터 nil 로** 끊어야 한다(`TradeView.releaseSession`) — 끊는 순서가
  반대면 해제 도중 도착한 마지막 메시지가 여전히 커밋 경로를 탄다.
  부류 스윕(2026-09-21): `Sources/PokeTokenBar/UI` 전수 — 외부 자원을 `@State` 로 쥔 뷰는
  `SettingsView`(`customScanMatchTask`, `.onDisappear` 로 cancel 함)와 `TradeView` 둘뿐이었고,
  `UI/` 밖에는 SwiftUI 뷰가 없다. `TradeView` 만 결함이었다.
  **테스트가 못 걸렀던 이유**: 이 저장소는 SwiftUI 뷰를 단위 테스트하지 않는다(명세의 테스트 전략도
  "UI 는 수동 확인" 으로 둔다). 그래서 `TradeSession` 커버리지가 아무리 높아도 **누가 세션을 놓는가**
  라는 소유권 질문은 어느 테스트도 묻지 않는다. Core 계층에 남길 수 있는 가드는
  `TradeSessionTests.testWeaklySelfCapturingCallbackDoesNotRetainTheSession` 처럼 "콜백이 세션을 붙잡지
  않는가" 까지이고, "뷰가 사라질 때 놓는가" 는 수동 QA 항목으로만 남는다 — 그러니 이 부류는 테스트가
  아니라 **코드 리뷰 체크 항목**으로 막는다: 새 뷰가 위 네 부류 중 하나를 `@State` 로 선언하면
  `.onDisappear` 를 같은 diff 에서 확인한다.

## 리뷰·프로세스

- **"기존에 알던 flaky"는 주장이 아니라 2분짜리 검증이다.** `SessionKeySettingsRenderingTests` 가
  p2p-trade 브랜치에서 깨지자 "브랜치 전체의 기존 flaky 테스트"로 핸드오프됐고, 그 판단만으로 다음
  구현자들에게 그대로 넘어가 방치됐다. 실제로는 브랜치 시작 커밋(`a910767`)에서 3/3 통과, 브랜치
  HEAD 에서 3/3 실패, `tradeIdentityGroup` 한 줄을 빼면 다시 3/3 통과 — 브랜치가 만든 회귀였다.
  **단, 이 3/3 실패는 머신이 바쁠 때(백그라운드 작업 다수)만 재현된다** — 유휴 상태에서는 같은 커밋이
  통과한다. 한가할 때 한 번 돌려 보고 "재현 안 되니 역시 flaky"로 결론내면 같은 함정에 두 번 빠진다.
  고정 지연에 건 타이밍 결함은 여유가 줄었을 뿐 사라진 게 아니고, 부하가 남은 여유를 마저 먹을 뿐이다.
  **왜 못 걸렀나:** "pre-existing" 판단에 필요한 검증 — 같은 테스트를 브랜치 시작점에 임시 워크트리로
  체크아웃해 돌려 보는 것 — 이 실제로 실행되지 않았다. 실행에 2분이 안 걸리는 이 확인을 생략하고 이전
  실패 이력이나 "SwiftUI 레이아웃 테스트는 원래 불안정하다"는 일반화에 근거해 결론을 내렸다. **영구
  캡처:** 어떤 실패 테스트를 "이 브랜치와 무관한 pre-existing/flaky"로 분류하려면, 그 분류를 다음 사람에게
  넘기기 전에 반드시 (1) 브랜치가 갈라진 지점에서 같은 테스트를 3회 이상 돌려 통과를 확인하고 (2) 그
  결과(커밋 SHA·통과 횟수)를 핸드오프 메모에 남긴다. "이전에도 실패했다"는 기억이나 인상은 검증이
  아니다 — 검증 없이 내려진 flaky 판정은 그 뒤로 이어지는 모든 세션에서 실제 회귀를 숨긴다.

## 테스트 격리 (영구 저장소)

- **주입 파라미터를 만들어 두는 것만으로는 격리되지 않는다 — 프로덕션 호출부가 기본 인자를 쓰면
  테스트가 실제 사용자 도메인에 쓴다.** `TradeIdentity` 는 처음부터 `defaults: UserDefaults = .standard`
  를 받았고 `TradeIdentityTests` 도 `UserDefaults(suiteName:)` 로 격리했다. 그런데 `TradeSession.sendHello()`
  가 인자 없이 `TradeIdentity.code()` 를 불렀고, `TradeIdentity.code()` 는 **읽기가 아니라 쓰기다**
  (없으면 8자리 코드를 생성해 저장한다). `TradeSessionTests` 는 `transportA.onConnected?()` 를 직접
  호출해 hello 교환을 검증하므로, 테스트를 한 번 돌릴 때마다 실제 `.standard` 도메인에 `tradeCode` 가
  생겨 디스크에 영구히 남았다. 규율: **기본 인자로 `.standard` 를 두는 API 라도, 테스트가 도달하는
  프로덕션 경로에서는 저장소를 명시적으로 넘긴다.** `TradeSession.init(transport:defaults:)` 로 세션이
  신원 저장소를 들고 있게 하고, 뷰(`TradeView`/`SettingsView`)는 앱 런타임 전용이라 `.standard` 기본값을
  그대로 둔다 — 이 저장소는 SwiftUI 뷰를 단위 테스트하지 않으므로 뷰 호출부는 오염원이 아니다.
  **테스트가 못 걸렀던 이유**: 격리 테스트가 `TradeIdentity` 자신에게만 있었다. 격리는 API 의 성질이
  아니라 *호출부*의 성질인데, 단위 테스트는 자기가 넘긴 suite 만 보므로 "다른 테스트가 기본 인자로
  부르고 있는가" 를 절대 묻지 못한다 — 통과가 곧 false confidence 였다.
  부류 스윕(2026-09-21): `Sources` 전수에서 `UserDefaults.standard` 를 직접 쓰는 곳은
  `KeychainAccess`(`disableKeychainAccess` 읽기), `BinaryLocator`(`<binary>Path` 읽기),
  `CompanionStore.swift:1114`(`companionNotifications` 읽기) 뿐이고 **모두 읽기**라 오염이 없다.
  주입 기본 인자를 생략해 부르는 프로덕션 호출부 중 *쓰기* 에 닿는 것은 `TradeSession` 하나였다.
  회귀 가드: `TradeSessionTests.testHelloUsesTheInjectedDefaultsAndLeavesStandardUntouched` —
  상대가 받은 코드가 **주입한 suite 의 코드와 같은지**를 본다(`.standard` 로 되돌리면 다른 코드가 와서
  실패한다. 결함 주입으로 확인함). `.standard` 의 `tradeCode` 가 전후로 안 변하는지도 함께 본다 —
  다만 이미 값이 있으면 이 단정만으로는 못 잡으므로, 실패를 책임지는 쪽은 앞의 등가 단정이다.

## Scene registration and rendered text

- **An empty SwiftUI `Settings` scene is still a real window.** The menu bar app registered
  `Settings { EmptyView() }` solely to satisfy its SwiftUI `App` entry point, although actual
  settings are hosted inside `PopoverView`. This leaves an unnecessary standalone Settings
  window available to framework launch/reopen behavior; the declaration predates the reported
  update. Keep the SwiftUI `App` and delegate adapter, and use `_EmptyScene()` instead of
  registering a window. The public underscored empty scene is present in macOS 14's SwiftUI;
  a bare empty `SceneBuilder` body does not compile with the macOS 14.5 SDK. Existing navigation
  tests only exercised
  the popover's settings flag and missed the separate framework-owned scene. Compare actual
  SwiftUI cold launch and status-item popover placement: changing startup to manual AppKit
  introduced clipped first-show geometry and was removed rather than adding placement code.

- **OCR output is an interpretation of rendered pixels.** `ZeroUsageHomeRenderingTests`
  failed on CI because Vision ranked `이번 달 일벌` before the correct `이번 달 일별`
  at the same maximum confidence. The saved fixture visibly contained the correct caption
  and chart; fixed-2× capture and lexical hints did not change the candidate ordering.
  Match the exact localized chart caption within one candidate from one observation's
  maximum-confidence tie, identically in both history states. Do not combine candidates,
  accept lower-confidence alternatives, or seed recognition with the expected vocabulary.
  Period summaries retain their top-1 text assertions. Hiding `MonthDailyTrend` must still
  fail the historical-chart assertion. Keep explicit pixel density, candidate diagnostics,
  and both CI fixture PNGs so recognition failures can be checked against rendered pixels.
  Other OCR harnesses passed the same CI runs; this repair is limited to the failing fixture.

## Authored effect samples and comparison timing

- A shared fixed wait is not valid once authored profiles have longer timelines. The Pikachu
  samples use one profile duration for live progress and input gating. The mounted-layer test
  derives its deadline and minimum elapsed time from both queued profiles, rather than ending
  before the new effects finish. Native pixel tests inspect all four samples, both directions,
  miss impact suppression and the end-of-life transparent frame. Comparison-only timelines
  normalize both old/new effects to the same phase so a finished old effect cannot misleadingly
  appear blank beside the new effect. GIF playback is a separate, unchanged production view.
  Trigger validation: temporarily removing the Thunderbolt hit guard makes the miss-target
  pixel assertion fail (675.75 sampled alpha instead of zero); restore the guard before
  building. Inspect region coverage as well: Volt Switch's late return phase requires a
  separate 1.72-second fixture, since launch/impact frames cannot execute that branch.

## PokéRogue self-target previews

- The source format separates USER and TARGET sprite operations, even for a move used on
  oneself. In self-target playback, apply TARGET entries and omit the redundant USER entry;
  otherwise an extra solid Pikachu overlays the intended afterimages. The exact Double Team
  midpoint test expects three copies on the caster side in both directions. Removing the
  skip was mutation-tested and fails twice (four copies instead of three), then restored.
  All 48 selected definitions and original hashes/background dependencies are verified; empty
  definitions stay explicitly empty. Keep native GIF playback separate from frame transforms.
- Preview modes use distinct bundle identifiers. Reusing one identifier across simultaneously
  running standalone comparison apps left UI automation resolving stale window elements after
  a process replacement. The PokéRogue sandbox now has its own executable app folder/identity.

## Imported effects can be technically valid and visually absent

- Psychic's original background is created at zero opacity and later updates keep it at zero;
  the earlier 255-opacity update occurs before that background exists. Native color multiplication
  also cannot faithfully represent the source's positive additive sprite tone. This leaves the
  preview almost unchanged despite valid data, textures and finite pose coordinates. Earlier
  tests checked dependencies/coordinates but never required visible target-local feedback.
  The same-class sweep included Confusion and quiet stat/psychic move profiles. The preview now
  optionally adds explicitly authored, description-based pressure rings, levitation fields,
  exchange trails or caster auras for eight named profiles, and a bounded background floor for
  Psychic/Confusion. Source JSON/hash files remain unchanged; disabling readability restores
  the unmodified data path. Empty originals remain explicitly empty. New pixel tests require
  visible target/caster feedback, distinguish Psychic from Confusion, and reject miss/end-frame
  output. Preserve the separate GIF view: no sprite transform is performed by the added layer.
  Trigger mutation: bypassing the new layer's miss checks makes all eight profile miss-pixel
  assertions fail; checks were restored. Psychic is a single-target move in normal BW2 rules,
  so the permanent test uses the reachable all-miss event, not a fabricated spread Psychic.

## Effect-only PokéRogue battle import

- Removing Pokémon transforms is required to retain the app's GIF/idle animation, but leaves
  30 motion-only and three empty original definitions without visible feedback. Import-time
  metadata now selects semantic supplements, and every canonical move/charge path must render
  pixels. Original match counts alone are not the gate. Six base moves (and one charge record)
  include out-of-range source indices: discard those operations, retain provenance/counts,
  and supplement the resulting profile. Never read outside a PNG or silently mark it faithful.
- Timed backgrounds cannot be drawn in a single foreground overlay without covering Pokémon
  and HP cards. The production battlefield shares active event/start time across its background
  preference layer and foreground layer. Actual GIF/stance views stay structurally unchanged.
- Showdown's resolved spread token omits protected targets instead of always listing them with
  hit=false. A doubles Surf fixture with ally Splash and opposing Protect verifies the ally and
  unprotected foe are rendered while the protected foe is absent. All-unprotected spread and
  single-target immunity tests remain. Volt Switch verifies the outgoing identity before the
  forced replacement, so slot-based effects are not tested only against the final replacement.

## Ability mechanics need visible attribution; manual loadouts need persistence

- The simulator already executed Gen V abilities, but the view discarded `[from] ability:`
  causes, showed stage changes without their adjacent `-ability ... boost` source, and hid
  the log by default. Existing damage/stat tests proved mechanics, not the visible cause.
  A public-protocol-only ability banner and cause-aware localization now cover both source
  formats, weather/status/HP/block events, all languages, and viewer-relative ally/foe names.
  Blocking events between doubles targets must not clear Intimidate attribution. A new move,
  switch or turn does clear it so a later Growl is never attributed to Intimidate.
- `PokemonProfile.enrich` regenerated moves on every details load and could resolve a selected
  historical ability against modern metadata. Earlier tests checked automatic deterministic
  enrichment only. Explicit optional custom-selection flags preserve manual choices; old
  saves keep automatic learning. Tests edit the actual store, reload metadata, recreate the
  store from disk, and check nature/IV/level invariance, active individuals and released records.
- Ability export must accept only normal slots 0/1 and hidden H. Showdown also has event-only S
  (e.g. Basculin-Blue-Striped), which is not a numeric PokéAPI slot. A first decoding test caught
  a null numeric slot before this shipped. The Node catalog test compares every supported
  species/form to the pinned Gen V slot set, while Swift decodes the packaged resource.
- Native Menu labels containing a trailing Spacer can collapse to just the slot number, even
  while accessibility reports the full move name. The real collection preview exposed this;
  use one explicit textual menu label and verify its rendered appearance, not AX text alone.
- Trigger mutations: disabling semantic supplements makes the all-move pixel test fail; restored.
  Removing manual-selection preservation, current-level/duplicate restrictions, released-record
  protection and boost-source attribution produces 62 assertion failures across the seven
  loadout/ability tests. Restored all production sources before the final passing run. Mutation
  tests use count-safe assertions so one missing message does not abort the remaining checks.
- A real doubles Intimidate → Defiant → second Intimidate target trace revealed that one
  global “last ability” is insufficient. Keep per-actor boost sources plus the opposing-drop
  source for Gen V Intimidate until the move/turn boundary. The pinned engine and Swift text
  tests both reproduce this order. Explicit `[from] ability:` causes take precedence. Public
  named ability endings (Illusion) and otherwise unhandled ability-caused events get visible
  localized text too. Disabling source tracking and named-ability endings causes 56 assertions
  in the five presentation tests to fail; restored. llvm-cov region inspection confirms actual
  append/replace, auto/custom preservation, active/stored persistence and supplement rendering
  bodies execute, rather than relying on a line-coverage percentage.
- Preserving a manual ability blindly across evolution can retain Eevee's Adaptability on
  Vaporeon. The same-class sweep of all eight enrichment callers now supplies the actual form
  where an edited profile can exist. Preserve a legal Gen V selection; otherwise remap its
  normal/hidden slot on the evolved species. Tests distinguish evolution remapping from
  historical Gengar/modern API and Shaymin-Sky/base API mismatches. Disabling the new remap
  produces three assertions in the reachable evolution test, then passes after restoration.

## Registered reserves were also battle participants

- Registration is now a one-time snapshot per matching session. Removing only the edit button
  would leave replacement possible through register(), peer roster/withdrawal messages, mode
  changes, collection changes and engine-start error cleanup. Lock local/public snapshots,
  reject repeated publications, replacements and
  withdrawals, freeze the mode after either registration, and preserve registration on readiness
  cancel or engine error. Only ending matching/new matching clears it. Tests cover local repeat
  registration, peer replacement/withdrawal, mode bypass and lobby cancellation in both modes.
  Removing the local one-registration guard causes four regression assertions to fail; restored
  before final verification. The UI no longer contains an edit/withdrawal action.

- Registration and final consent previously shared one packet and opposing rosters stayed
  hidden, so the owner could choose a subset before seeing the opponent's six. Split public
  registration from final lineup consent. The public DTO contains only species/appearance,
  identity and level; no selected flags or private loadout data. Require both registered rosters
  before readiness, preserve immutable registered individuals, reset readiness on re-registration
  or withdrawal, and keep public roster order unchanged by private final selections. Both rosters
  render as fixed six-cell rows together. Tests exercise one-sided registration, early ready,
  public-packet privacy, registration edits, private order and both battle modes; pixel tests
  require the full twelve-member view to fit within 240 logical pixels in every language.
  Removing the both-rosters readiness guard fails four assertions in the reachable one-sided
  registration test; restored. Region inspection covers roster publication/withdrawal, consent
  gating and registered-snapshot matching. Native QA displays all twelve sprites together,
  permits three own selections, marks their order/LEAD and leaves the opponent row unmarked.

- Six-member registration was also used as the actual battle roster, so the switch menu and
  win condition naturally included all six. Separate roster size (six) from battle size
  (three/four). The lobby validates a distinct ordered subset and sends it first in the six-member
  roster; the engine validates the complete registration but creates only the selected members.
  No renderer-only filtering: unselected reserves do not exist in the simulation. Sweep normal
  switches, forced replacements, simultaneous doubles knockouts, last-member defeat, Illusion's
  last eligible teammate, peer snapshots and history. Engine tests reject forged reserve switches
  and finish on selected-team defeat. Two-client tests use non-prefix selections, preserve saved
  loadouts/stats and verify selected history. The protocol revision excludes older six-on-six peers.
  Removing the engine subset boundary fails both the ordered-lineup and unselected-reserve
  regressions; restored before final validation. Native QA confirms 6/6 registration, 3/3 and
  4/4 readiness, incomplete 3/4 readiness disabled, mode-change reset, and ordered LEAD cards.

## Collection selection candidates omitted descriptions

- Accuracy existed in exported offline JSON but was not decoded; the engine inspector also
  discarded it. Earlier menu tests required descriptions/power/PP only. Both data paths now
  preserve percentage versus always-hit values with a shared Codable type. All catalog entries
  and languages require an accuracy tooltip; real singles/doubles snapshots verify 100, 70,
  always-hit and OHKO 30 base values. Production details pixel tests distinguish numeric/always
  values and retain the compact-height limit. Replacing the displayed value with unavailable
  produces 16 failing pixel assertions; restored before final validation. The wire revision now
  includes move accuracy.

- Collection selection menus previously exposed names/checkmarks only. Save/loadout tests
  checked chosen IDs, so missing candidate descriptions went unnoticed. Use native menu-item
  tooltips as well as control help; SwiftUI help on a closed Menu label alone does not cover
  candidates while its menu is open. Sweep editable ability/move selections, disabled duplicate
  candidates, read-only released moves/abilities and the complete learnset. Offline text covers
  all Gen V moves and abilities in every language, with BW2 move metadata. Native menu tests
  verify tooltips, checkmarks, enabled states and callback IDs, rather than testing strings alone.
  Removing menu-item tooltip assignment causes 24 assertions to fail; restored before the final
  passing run. Region inspection confirms selected/unselected and disabled-selection bodies run.

## Effect coverage did not directly verify provider priority

- Effect-provider priority is now exercised through the production renderer selector, rather
  than inferred from catalog coverage alone. Every matched move/charge timeline, including the
  four older Pikachu-specific authored profiles, must select PokéRogue first. Bypassing that
  selector branch caused 577 assertions to fail; restored before the passing run. Empty-source
  imports still use documented authored supplements, not a claim of original source particles.

## Public field snapshot omitted effect duration

- Field snapshots preserved IDs/layers but discarded engine timers. Existing mechanics tests
  checked expiration internally and could not detect missing countdown labels. Observe successful
  public field/side start and restart events, retaining their initialized duration in a WeakMap;
  read remaining turns directly from current state. Do not assume all effects last five turns,
  or count indefinite Gen V ability weather as zero out of five. Sweep weather, pseudo-weather,
  both side orientations, suppression, permanent hazards, expiration and reapplication in singles
  and doubles. Disabling initial-duration capture fails the real-turn regression (4/4 vs 4/5).
  Native rendering tests change each weather/field/side timer independently and require changed
  production pixels. The protocol revision includes the new duration fields.

## Own battle stats omitted temporary stages

- Frames previously exposed only stored numerical own stats, and the view only displayed HP.
  Ability mechanics and localized event tests never required a persistent current-rank view;
  reconstructing ranks from the truncated log would also fail after clearing, switch or reconnect.
  The engine now sends own-only current boosts, separately from immutable stats, and each active
  own Pokémon has a compact localized readout. Sweep: singles/doubles, positive Moxie, negative
  Intimidate, neutral and switch reset, plus opponent privacy. A revision bump prevents an old
  host from being interpreted as a valid all-neutral snapshot. Pixel tests exercise the actual
  production readout in all languages and require colored glyphs, not just formatted text.
- Final presentation is stage-only: `(Attack : -1)`, not `91 (-1)`. The readout model has no
  numerical-stat field or access to `pokemon.stats`; only stage values reach the view. Real
  Growl/Dragon Dance/Sand Attack/Haze turns verify capped ranks, stage stat ratios, and clearing.
  Removing color/sign feedback makes the production pixel/text tests fail; restored before
  the final passing run. Region inspection covers negative, positive and neutral branches.

## Move target range missing from selected details

- Earlier frames sent selectable individual targets but dropped the move's runtime target rule.
  The picker worked, so existing command tests missed the absence of spread/self/team scope
  information. Details now use the actual requested rule, with all fourteen BW2 rules swept.
  Tests cover singles/doubles, friendly single-target selection, and Curse's Ghost/non-Ghost
  runtime difference. Substituting the static dex target makes the Curse test fail; restored.
  Shared translation tests distinguish self, ally, ally team/side, foe side, all and random/
  scripted recipients. Bump the protocol revision rather than silently mislabel old peers.
- Trigger mutation: suppressing the selectable-ally distinction makes both normal/any
  friendly-target assertions fail; restored. Region inspection confirms both ally-capable and
  opposing-only bodies execute. Native production details verified Surf (everyone except self),
  Double Team (self), and Psychic (one opponent) as the selected move changes.

## Stored reached species is not proof of a terminal evolution

- The selector excluded active/released Pokémon, but `finalID` and `chainOrder.last` describe the
  reached species, not an independently verified terminal form. Imported/truncated chains can
  end at Pikachu. Earlier team tests used lower stages and checked stats, not the eligibility
  rule. Use a pinned Gen V terminal-species catalog and the actual stored-graduation list;
  never infer graduation from level 100 or reject legacy graduation records by missing dates.
- Sweep includes branches, single-stage species, evolved forms and future evolutions inherited
  by Showdown's Gen V dex (Primeape still lists Annihilape; filter evolution generation explicitly).
  The UI, builder and both local/remote ready paths now enforce terminal species. Tests send an
  invalid remote ready packet, verify active level-100 exclusion, preserve legacy saves, and
  compare every catalog species/form with the pinned Gen V dex. Mutating terminal eligibility
  to always true fails filtering, builder and ready assertions; restored. llvm-cov confirms both
  local/remote rejection bodies and the builder's pre-network rejection execute.


## Effect-only imports cannot reproduce an original move animation

- The earlier importer deliberately removed USER/TARGET and sound commands, discarded invalid
  graphic indices and supplemented sparse/empty profiles. Coverage/pixel tests proved that
  particles existed, not that motion, background commands or cleanup matched PokéRogue.
- Production now runs the pinned original source player and complete timelines. A packaging
  gate hashes every raw timeline and dependency; a real production WebGL sweep executes every
  track in both directions. Legacy comparison providers are excluded from the production queue.
  Existing native GIFs supply the original player's sprite frames, preserving current characters.
- An unfocused WKWebView may stop Phaser's automatic loop. Waiting for animation completion
  would stall HP application despite a correctly working foreground prototype. Native playback
  now advances both the source clock and actual WebGL renderer while active, and sleeps the
  automatic loop when idle. Offscreen-window tests exercise the actual production player and
  real battle tests require damage, forced replacements and final knockout to arrive in order.
- Psychic's source timeline updates an absent background before creating it. Phaser tolerates
  missing tween targets; the host clock initially dereferenced them. Sweep both original hosts
  and skip absent targets in the host shim, leaving source code and JSON unchanged. A real
  Psychic hit/miss regression executes this exact source event ordering.
- Validation: 573 raw timelines execute in both directions (1,146 source runs). A mutation
  removing the missing-tween-target skip fails the real WebGL sweep; restored before passing.
  Native elapsed-time samples require the original 1× clock rather than the former 65% rate.
  Charge, hit/miss, spread targets, Reduced Motion, cancellation, failed-player recovery and
  pending-WebKit shutdown execute in production-player tests. llvm-cov region inspection
  confirms the normal/reduced, hit/no-hit, charge and recovery bodies execute. Allocation,
  corrupt-bundle/startup and long-timeout failure regions remain outside the success-path tests.


## Modern default abilities blocked BW2 six-member registration

- A complete saved Gengar loadout skipped enrichment in the battle team builder; a newly
  generated default inherited current PokéAPI Cursed Body. BW2 Gengar requires Levitate, so
  strict engine validation rejected all six members and the lobby stayed on registration.
  Prior historical-ability tests covered custom selections only, and the matching demo had
  never exercised a complete default Gengar through the actual registration builder.
- Default enrichment now maps a real current API ability that is absent from the BW2 options
  to its historical slot, falling back to a regular slot when that slot did not yet exist.
  Legal saved choices remain unchanged; arbitrary incompatible names still fail strict engine
  validation. The builder refreshes ability compatibility for complete legacy profiles while
  preserving their equipped moves, stored levels, IVs and collection data.
- Sweep: all 46 base-species ability-slot differences between the pinned modern and Gen V dex,
  for new defaults and complete legacy profiles. The six-member Gengar registration fixture
  starts singles and doubles with Gengar first, checking Levitate and unchanged owned stats.
  Removing the repair causes 93 regression assertions/errors; restored before the passing run.
  The actual development lobby was restored to the user's six-member order and visibly reached
  the own/opponent roster screen with 0/3 selected. Native source-region coverage checks the
  historical replacement body rather than relying on aggregate line coverage.


## Original move effects were occluded by native HP cards

- A single original-player WebView was attached as the battlefield background. Its internal
  particle/Pokémon ordering was valid in isolation but all WebGL pixels still sat behind native
  HP cards. Original-source execution tests and isolated canvas snapshots could not detect
  occlusion by the actual production native view hierarchy.
- Split the player into synchronized background/foreground surfaces around the native battle
  HUD. Each receives identical source commands and native deltas at 1×. Background resources
  render only below native views; original Pokémon commands and graphics render above them.
  After each source depth update, stable layer ordering puts all move graphics above actors.
  No source timeline or asset is rewritten. Both WebGL loops sleep outside active playback.
- Sweep the shared singles/doubles battlefield, timed rectangles/images, Pokémon containers,
  USER/TARGET clones, spread tracks, front/back directions, failed loading and cleanup.
  Regression mounts the actual production layer modifier around a native HP probe, checks
  native sibling order, original actor/particle ordering and real WebGL alpha pixels on both
  surfaces. Reverting foreground placement behind the HUD must fail this trigger regression.
- Visual testing also exposed foreground textures delivered as original timed background events:
  Surf, Muddy Water, Sludge Wave and Flash FG, plus the opposing Lick overlay. Classify these
  reviewed foreground resources separately from true arena/background changes. Regression
  exercises their actual source frames/variants (Aeroblast Flash at frame 66, opposite Lick),
  with wave pixels required in front and absent from the background surface. Treating all
  timed events as backgrounds fails 85 assertions; restoring native background placement also
  fails the native hierarchy trigger test. Both mutations are restored before final validation.
- Final validation: all 573 original timelines execute in both directions; the mounted layer
  regression covers seven representative moves/variants and both surfaces' cleanup. Original
  1× elapsed timing, GIF cadence, spread tracks and failure recovery pass. Real battle HP,
  forced replacement/final knockout and singles/doubles height checks also pass. llvm-cov
  region inspection confirms both WebView branches and both mounted surfaces execute.


## Recovery eligibility must distinguish ordinary healing from revival

- The earlier shop intentionally allowed ordinary HP recovery to revive and PP recovery to
  target fainted members. The new randomized-shop rule separates them. Prior tests encoded
  the old rule, so retaining those success assertions would conceal an incomplete transition.
  Fainted saved resources are reachable after real victories; the engine integration fixture
  itself finishes with its first member fainted, requiring a living PP-recovery target.
- Sweep covered store rewards, shared shop eligibility/application, UI default targeting,
  disabled roster buttons, all eight translated descriptions and three-win full recovery.
  Ordinary HP/PP/status items reject fainted targets. Explicit revival alone restores a fainted
  individual; milestone full-team recovery remains the intended revival exception.
- The new four-product selection is part of the atomic victory save, not a UI random draw.
  Regression tests check persistence after purchasing/reopening, refresh only on a new win,
  legacy migration once, unavailable-product rejection, and corrupt stock preservation.
- All 63 native challenge tests pass, including real engine carryover and native-view OCR of
  the new four-card stock. Removing the ordinary-item living-HP guard causes 12 assertions
  to fail in the exact fainted-target regression; the mutation is restored before final checks.


## Encounter-only sleep cleanup must not run during battle replay

- The corrected challenge rule excludes sleep from inter-encounter status carryover. The
  previous generic resource carry test deliberately preserved sleep, so it did not enforce
  the newly requested boundary. Clearing sleep in the engine initializer would also wake a
  Pokémon on crash recovery, changing replayed move outcomes and saved PP.
- Clear sleep only in the store's new-encounter transition, before checkpoint capture.
  The real engine integration checks poison/burn/paralysis/freeze/toxic carryover, wakes
  the previous encounter's sleeper, then uses Rest and replays its still-asleep checkpoint.
- Recovery/UI/localization sweep removes living-only HP/PP gates, keeps the status-cure
  living-target rule and clears ailments on HP-based revival. Removed shop products decode
  for migration only and cannot be offered, selected as a reward or purchased.
- Tests also retain three-win full-team HP/PP/revival/status cure and one-time old-stock
  replacement while preserving run identity/resources/points; no existing release notes
  are rewritten for this later correction.

- Disabling the new sleep-reset predicate causes four assertions to fail in the actual
  next-encounter test, then restoring it passes all 13 focused tests. Source-region inspection
  confirms the sleep reset, retired-stock replacement and HP-revival status cleanup execute.


## Dynamic shop prices must use one persisted purchase count and one move slot

- Constant-price labels/checks were correct under the prior rules but would undercharge or
  show stale prices after the new five-point increment. Sweep covers native card/sheet labels,
  model/session forwarding, saved-run affordability and debit. Only the base-price fallback
  and centralized current-price helper may read the product's base price directly.
- Per-product counts belong to the same atomic write as the recovery and debit. Regression
  uses repeated purchases on different slots of a fainted member, preserving other products'
  prices, then checks reopening, new stock and new-run reset. Failed writes and invalid/full
  move selections must neither spend points nor increment counts.
- The move selector may find eligible members before a slot is chosen, but the committing
  purchase must require a selected valid depleted slot. Otherwise a missing selection could
  charge/inflate without restoring PP. Both nil and out-of-range slots are reachable inputs
  through a purchase request; full slots are reachable after earlier purchases.
- Old save counters default to zero. User-editable JSON can contain negative/huge counters;
  validate before computing prices, preserve malformed files and refuse writes. Team full
  recovery is separately tested for six members with one charge and no mandatory-reward bypass.

- Omitting the purchase-count increment deliberately fails five assertions in the persisted
  price regression. After restoration all 69 native challenge tests pass; the sheet's actual
  rendered price increase (10 → 15) is OCR-verified. Source regions confirm counter writes,
  selected-slot recovery, team scope, the affordability check and corrupt-counter rejection.


## Tiered victory awards require a matching saved-balance ceiling

- Increasing the award alone leaves the previous `encounterCount * 100` validation cap.
  Normal 27-battle progress would then reject the 19th victory at 2,920 points, even though
  early three-victory tests still pass. The production save commit is the trigger path.
- Sweep updates award calculation, missing-point migration, maximum balance, purchase-count
  bound and all eight shop guidance translations. Existing spent balances are never topped up.
  A 27-victory regression follows real store transitions, reloads every win and checks 4,860
  total, every three-battle boundary and duplicate-terminal rejection without crafting a high
  balance directly into JSON.

- The old-ceiling mutation fails on an ordinary victory transition; after restoration the
  full 27-win and legacy-spent-balance regressions pass. All 16 point/shop tests passed;
  source-region inspection verifies the tiered award, cumulative cap and legacy migration.


## Opponent level policy must recalculate stats and preserve existing replay checkpoints

- The engine intentionally trusts explicit owned/NPC stats; changing only `level` would leave
  level-100 HP/offense/defense/speed. The new level-policy compiler rebuilds every stat using
  Gen V base stats, stored IVs/nature and zero EVs. Independent formula and real engine checks
  cover all 162 members and all three level tiers, including the 12→13 and 16→17 boundaries.
- Catalog content hashes intentionally reject arbitrary roster changes, so a raw JSON edit
  alone would block existing active runs. A pinned, reviewed previous hash is eligible for a
  version-only save adoption. Replay retains the stored opponent unchanged; new encounters
  draw from the new catalog. Regression completes/resumes the old battle and then observes
  a level-75 opponent, while an unknown hash or wrong encounter count cannot rewrite a save.
- NPC-only held items must remain on the NPC side of engine tests. The independent test
  initially used Red as the player with NPC-only gear, triggering the intended user item gate;
  its player fixture now clears held items while testing every opponent's original items.

- Bypassing the prior-catalog allowlist fails two assertions in the unknown-version/save-byte
  regression. After restoration both focused level tests pass; source-region inspection
  confirms the adoption and rejection branches. Full engine validation passes 145 tests,
  and the broader native session/level selection passes 14 tests.


## Drive update detection must use the app version and a complete ZIP filename

- The user replaced the date/round proposal with app-version updates starting at 3.0.0.
  Reusing GitHub lookups or its skipped-version preference would show or suppress unrelated
  upstream notices; running the former brew updater would update the wrong distribution.
  The shared checker/banner now use only the pinned Drive source and open its download page.
- Public Drive HTML and filenames are external inputs. Parse a complete expected ZIP basename,
  reject non-ZIP suffixes/prereleases/login pages, bound HTML reads and compare numeric semantic
  versions against the actual installed bundle version. Merely changing dates/rounds must not
  notify. Equal/older versions clear offers, while failed fetches leave successful cooldown
  unset and preserve an existing offer.
- Regression renders the actual reused Home banner with 3.0.1 over 3.0.0, checks its absence
  on other tabs and after installing 3.0.1, and verifies the button requests the exact pinned
  browser URL. Removing the filename end anchor fails the non-ZIP suffix regression; restored
  before final tests. The packager separately rejects mismatched archive/app version labels.

- After restoring the suffix anchor, all 22 native tests (including the real public fetch)
  pass. Production Home OCR verifies 3.0.1/current 3.0.0 and the Update button; same/newer
  installs and other tabs hide the banner. Eight packaging tests pass, and a real signed
  ARM64 3.0.0 app/temporary ZIP verifies embedded version and metadata equality. Engine
  validation remains green at 145 tests; source/notes bytes are preserved by packaging.


## Challenge preparation must edit both item snapshots without rebuilding profiles

- The engine creates sets from `team`, then restores `resources.item`. A preparation UI
  changing only one silently loses the new equipment or leaves the saved roster inconsistent.
  Persist the same item in both records in one validated commit, matching resources by ID
  when reordering. Preserve carried HP, PP and status and frozen moves, ability and stats.
- Preparation is reachable only before the first encounter or after claiming a victory
  reward. It cannot mutate a live checkpoint or a lost run. Validate exactly the same six
  member IDs, species/form item eligibility and the team item clause before writing.
- Trigger tests use the actual UI model, close/reopen preparation, change the lead and item,
  start the real engine, win, claim a reward and prepare the next encounter. Invalid edits
  must preserve save bytes. A separate production-window render covers the preparation UI.


## Item-clause legality does not establish role compatibility

- The old offline NPC compiler filled item conflicts from a fixed list and validated
  generation legality and uniqueness. This allowed Wise Glasses on physical-only Donphan,
  offense items on fixed-damage supporters, and Choice items on the selected slash variant
  containing Substitute/recovery. Existing tests only covered valid items and unique teams,
  so all these role mismatches passed. The raw analysis role label alone is not sufficient:
  evaluate the actual fixed four moves, ability and evolution stage.
- Sweep all 162 slots, not only `itemAdapted`: a non-adapted analysis item may be incompatible
  with the concrete selected variant. Reject incompatible candidates, reserve explicit Red
  items and optimize the six-member assignment together. Keep the pinned recommendations,
  prior item baseline and per-member reasons reviewable. Do not present authored scores as
  usage statistics, learned weights or measured win-rate optima.
- Regression covers known bad builds, late reserved-item contention, a case where greedy
  first-slot allocation loses to a global assignment, all fixed builds and real NPC White
  Herb/Flame Orb activation. Replacing the solver with greedy assignment in memory makes the
  global and fixed-catalog regressions fail. The full roster generator must reproduce the
  checked-in catalog. Existing checkpoints retain old items; a reviewed compatible catalog
  changes only subsequent encounter creation.


## A removed battle view must not leave the challenge shop animation-locked

- Live 3.0.1 showed 100 points in the first intermission and an affordable HP-20% card,
  but all six damaged/fainted targets and Buy were disabled. The saved run had valid HP,
  offers, no purchases and a 100-point balance. No live purchase or state edit was made.
- BattleEffectsLayer calls `onFinished()` before its defer resets the busy binding. That
  callback settles the terminal frame and removes BattleView. Its `.onChange` forwarding
  of `busy = false` is not guaranteed after removal, leaving the model's mirror true.
  Shop eligibility used that stale UI flag in addition to the otherwise valid run checks.
- Finish/close synchronously clears the mirror; callbacks from non-battle screens cannot
  restore it. Shop eligibility uses the reward screen and authoritative presentation
  completion, plus the existing affordability/need/state checks. Live battles and unfinished
  final presentations stay blocked. Sweep found this shop predicate and QA-next predicate
  as the only model mirror gates; QA-next retains the active-battle animation lock.
- Prior shop tests manually completed presentations or created the reward view after combat;
  the end-only surrender test had no final hit animation. Neither covered removed-view
  callback delivery. A new real-engine end-frame regression failed 14 assertions before
  the fix, tests reward/intermission purchases with a stale mirror and delayed callbacks,
  and verifies debit, recovery, price inflation and disk persistence. A mounted actual
  animated-victory test makes no manual presentation completion calls before purchase.


## Accuracy misses need a notice tied to the actual public move record

- Showdown already emits `-miss` scenes, but the transient-notice allowlist omitted
  them. Existing miss tests verified that failed attacks do not produce hit particles;
  they never checked the presentation message, so the missing feedback passed.
- Sweep of the UI log consumers found one presentation allowlist. Add `-miss` there
  and use its attacker plus the preceding actual `move` record to localize the notice.
  Never use the selected move or search past another move/turn; clipped public logs
  may lack context. Misses remain separate from immunity, failure and blocked actions.
- Real-engine accuracy misses cover singles/doubles, both viewpoints and every app
  language, event order and absent hit bursts. Context and Korean topic particles have
  regressions. Removing `-miss` from the allowlist must fail the real-engine regression.
- The broader status-notice fixture still required direct-damage and weather-damage
  text removed by earlier presentation changes. Confirmed the same failure without
  the miss change; align it with the current no-text rules while retaining scene
  assertions and poison/burn/blocked-action notice checks.


## A blocked original move must retain the defender's base sprite

- The native renderer hides its GIFs during original playback. BattleAnim also hides
  the base USER/TARGET sprites before drawing authored copies. The miss/block filter
  removed TARGET commands, leaving no original copy and no native fallback. Existing
  miss checks proved only the absence of hit particles, not actor visibility.
- Restore the untouched target base after each original clock step when hit is false;
  keep original user movement, GIF cadence and hit-path TARGET tracks unchanged.
  A real Showdown Protect activation maps to a defender-only Protect/Detect replay,
  retaining authored sounds, one foreground audio owner and the effects-volume control.
- Sweep covers miss/immunity/protection through the shared false-hit path and spread
  targets through the shared player. Regression samples original Psychic/Thunderbolt/Surf
  timelines in both compositor surfaces and checks authored shield sound events.
  Removing the base restoration must fail that actual WKWebView regression.

## Challenge defeat currency must use actual wins and an atomic per-run receipt

- Only lost runs with at least three victories receive M: the first two victories
  pay nothing, the third pays 10M, then remaining Gym wins pay 10M each, eight Elite
  Four wins 30M each and two Champion wins 50M each (480M before the final trainer). A fully
  cleared run receives zero M and keeps the existing shiny reward. New runs persist
  actual victory rewards so developer next-trainer skips do not create money. Older
  saves fall back to their completed-round count, as the old format has no win ledger.
- Receipt and wallet credit are the same companion-state field committed atomically;
  retries and reopening cannot add another credit. Currency does not alter lifetime
  usage, evolution, egg progress or challenge shop points. Import retains per-run
  receipts by key. The next run cannot replace an unpaid lost run after a write failure.
- Boundary/tier totals, full clear, persistence, repeated synchronization, skipped rounds,
  old-save decoding and write-failure publication are exercised by dedicated regressions.

## No-target move records are failures, not successful self-targeted animations

- After Explosion/Self-Destruct faints the last active foe, Showdown logs the queued
  attack with `[notarget]` and `-fail`. Calculations already fail correctly. The effect
  mapper treated every `move` record as executable; its unparseable `p2: Name` target
  became an empty target list and then a successful source-target fallback. The UI
  also announced every move. Prior miss/blocked tests retained a real active target,
  so they never exercised this no-target fallback and gave no protection here.
- Exclude `[notarget]` records in the engine-derived effect list and in native event/
  message ingestion. The native filter is required for still-running older peers and
  old checkpoint frames. Retain state/failure scenes and authoritative PP/HP/turn rules.
  Never cancel every action after a self-KO: self-directed recovery and legal doubles
  retargeting still execute. No engine revision bump is needed for presentation-only
  mapping, keeping saved decision replay compatible.
- Sweep found one engine effect builder, one presentation ingester and one direct move
  text formatter. Shared no-target handling covers other self-KO/empty-field causes
  without hard-coding a move-name blacklist or dropping valid field/self moves.
- Real-engine regression covers both moves, normal survival, Ghost immunity, the chosen
  user's KO, doubles with both foes self-KOing before its action, a living alternate foe
  and Recover. Both viewpoints/all app languages also test the released sender's exact
  legacy fallback effect. Removing either engine/native exclusion fails its regression.
- The broader presentation suite exposed an older timing assertion that still required
  the pre-1.5x minimum duration. The release already uses the requested 1.5x speed
  (confirmed unchanged in HEAD); align that test's bounds and explicit rate assertion
  without changing production playback speed.


## A height-dependent curve must still produce visible small/large battle differences

- Species height records were correct, but extent used metres^0.3 and compressed all
  extents above 140 toward 160. Lugia's wide authored aspect ratio reduced its visible
  height further: front bounds were about 89 versus Pikachu's 63 design pixels.
  Tests checked Pikachu/Wailord relative widths, data coverage and camera bounds,
  without minimum visible differences for ordinary large species or actual artwork.
- Use a square-root height curve with smooth compression above 180 toward 200 design
  pixels. Keep the common roster/form camera, proportional fitting, GIF cadence, stance
  and ground inset unchanged. Native idle sprites and original move/entry actors use
  the same battleSize helper; no per-species fixed square or stretched art is introduced.
- The four-species regression fails 22 assertions on the released policy. Cover both
  modes and facings, plus a giant reserve, to require distinct Charizard/Lugia versus
  Pikachu/Mew visible heights and widths without changing viewport limits. Existing
  real native/original-player, Mega and physical-height regressions remain applicable.
- An opt-in read-only artwork test copies the existing GIF cache and bundled original
  Charizard into a temporary directory. It checks actual cropped GIF proportions and
  exports an offscreen production-stage comparison; it never fetches or changes user
  sprites. The deterministic catalog/camera regression still runs without local artwork.

## A battle slot's ground must remain stable through a switch

- The ground took its width and height from each incoming species. A large size
  difference made the oval jump on reveal. The previous sizing test explicitly
  required different ground widths, so it protected the old presentation rule.
  Use the shared stage width for the oval and retain the established foot inset.
- A new sprite also repeats its animation crop and stance calculation. Read alpha
  from a packed bitmap instead of creating a color object for every pixel, and
  reuse existing bitmap representations. The original player calculates the target
  size once per animation and yields between encoding batches. Cancelled or stopped
  playback cannot resume encoding into a newer player's cache.
- The rendered small/large stages showed 53pt and 184pt ground widths before the
  fix. The regression requires matching oval widths while checking that the two
  sprites still differ in size and their feet land on the same baseline. Existing
  crop and recall tests cover pose offsets, frame timing and the reveal handoff.

## Sparse lower pixels can pull a floating sprite off the ground center

- The original anchor treated the bottom quarter of the shared GIF crop as feet.
  In Koffing's actual front GIF that band accounts for about 5% of the opaque area
  and is biased to the right by detached smoke. Its anchor was 62.17% of the crop
  width, while the complete silhouette is centered at 49.29%. Earlier regressions
  used grounded sprites with a substantial lower body and missed this case.
- The shared native/original-player anchor uses the complete silhouette when the
  lower quarter contributes less than 10% of the duration-weighted alpha mass.
  Otherwise the stance remains the anchor. One anchor for the full GIF keeps
  pose motion and hovering intact. Compute row moments from packed alpha bytes.
- A centered body with an offset bottom puff fails the old rule at 81.25% and
  passes with the silhouette anchor. The actual cached Koffing GIF also resolves
  to 49.29% with the new rule. Grounded tail and GIF pose tests cover the other path.

## Native rendering and OCR checks from main

- **A native coordinate test must hit the requested glyphs and await the whole transition.**
  CI run `41867694174` failed only the new region-chip test: Kanto's Maple card remained
  visible after one Johto click, although the local full gate passed. The test clicked the
  midpoint of Vision's whole observation and bypassed the existing navigation helper's
  bounded transition retry. Vision can combine adjacent chip labels into one observation,
  and native SwiftUI hit testing can lag the first rendered pixels. The original test saved
  neither click bounds nor pixels, so the CI log could not distinguish those two paths.
  Resolve the label's substring range against the same `VNRecognizedText` candidate and use
  its glyph bounds; do not fall back to the merged row's midpoint. Check the complete target
  state from one OCR snapshot before and after each bounded attempt, stopping immediately
  on success so a late first click is not blindly toggled back off. The class sweep found
  existing Back-navigation transitions already used a bounded retry; keep this repair on
  the new region interaction. Preserve exact both-visible → Johto-only → both-visible checks,
  log selected candidates/bounds, and save before/filtered/restored/failure PNGs into CI's
  existing native-render artifact. `testClickBoundsFocusOnTheRequestedTextInsideAMergedObservation`
  fails when glyph bounds are replaced by the full observation. The real CollectionView
  interaction must still fail if the production region selection is disconnected, even after
  all retry attempts. No production UI behavior or CI gate is changed for this harness repair.

- **Retrying a toggle is only safe when the screen settles between attempts.**
  `testRegionChipFiltersMountedCollectionAndTogglesBack` kept failing on unrelated PRs (CI runs
  `41991406830`, `42189590277`, `42297809746`, `42685395324`) while `main` passed. The chip
  runs its selection inside `withAnimation`, and the offscreen CI window did not finish that
  0.15 s fade within the 1 s attempt window: the saved `dex-region-failed.png` shows one card
  with Maple and `#152` cross-faded. The bounded retry from the entry above then pressed the
  chip again, which toggles the selection back, so the five attempts alternated between two
  states and none of them rendered completely. The local gate could not catch it because
  animations tick normally on a developer display. `host(_:_:)` now clears the transaction
  animation for the hosted `CollectionView`, so each press renders its final state on the next
  update. Stretching the chip animation to 30 s reproduces the CI failure locally without this
  change (five clicks, both phases stuck) and passes with it (one click per phase). The class
  sweep found the other native-click harnesses do not retry a toggling control, and none of
  them failed in those runs, so they are unchanged. Production animation is untouched.

- **Use unambiguous fixture words for exact OCR navigation assertions.**
  `DexBackNavigationTests.testBackFromDetailReturnsTheLogToWhereItWas` failed in CI run
  `39184274574`: after Back, Vision read the artificial oldest-catch label `Mon1` as
  `Mont`/`Monl` even though the rendered log had reached its bottom rows. Retrying the same
  pixels could not recover a candidate that was absent. A subsequent successful feature-branch
  run used `Oldest`, but that fixture repair had not reached `main`. Name only the first catch
  `Oldest` and keep the exact OCR match, rendered-row click, Back round trip, and segment-switch
  reset assertions. The production `CollectionView` and OCR candidate acceptance stay unchanged.
  This keeps the guard focused on restoring the viewed catch row rather than reading an
  ambiguous digit in a synthetic name.

- **A wider navigation label must not squeeze numeric period summaries.** Adding the localized
  recap capsule to the home's fixed-width summary row left too little space for its week/month
  labels and costs: the real English and German popovers split `$31.64` and `$121.30` across
  lines. The existing production render used Korean with costs disabled, so it never exercised
  that combination. Preserve the period totals' intrinsic width and let `ViewThatFits` move
  the recap button to a trailing row when the inline arrangement does not fit. If the two period
  groups alone exceed the content width (German `Nicht verfügbar`), stack those groups too;
  forcing their combined intrinsic width expands and clips the entire popover. The sibling
  Claude account period row has no recap control and does not share this trigger.
  `testRecapLabelKeepsPeriodCostsOnOneLine` renders the full production popover in English
  and German with costs enabled and requires each complete amount in one top-ranked OCR
  observation. Restoring the previous inline row makes both languages fail; joining OCR
  observations would conceal the broken digits. `testUnavailablePeriodCostsKeepGermanHomeWithinPopover`
  also requires the full leading home captions and both unavailable labels, so a clipped
  popover cannot pass merely because its trailing recap button remains visible.
  Match OCR recognition languages to each fixture: inheriting Korean for English made CI
  read `This` as `Thls` despite correct pixels. The period-cost fixtures retain strict labels
  and complete amounts; the original Korean quiet-day fixtures own the strict chart assertion.
  On the same CI image, English-only recognition corrected the period label but still read
  the unrelated chart caption `Daily` as `Dally`; do not teach OCR that misspelling or relax
  the original chart guard to make a period-row regression pass.

## Roster picker rows need stable identity during selection

- The preset editor moved entries between two lazy lists on click. The visible row could
  retain its append action and add the same ID repeatedly, driving the count past six.
  The persistence test exercised valid input, so it missed this interaction.
- Keep each candidate in the same list and derive its checkmark and order from the current
  selection. Recheck uniqueness and capacity in the action, and test repeated toggles
  and an attempted seventh pick.

## Shared doubles ground must ignore fainted slots without renumbering them

- The engine retains an active fainted Pokemon when no bench member can replace it,
  with `canPass=true` and `mustSwitch=false`. Summing every active slot left a two-body
  surface and a translucent defeated sprite. Initial visual tests only had two living
  leads and therefore never exercised this reachable request state.
- Derive ground bounds from living actors, preserve slot positions and hide fainted
  native/player actors. Never compact active members: slot 1 must remain slot 1 after
  slot 0 faints, for target and effect keys to stay correct.
- The seeded real-engine fixture uses Gyarados/Charizard, Protect and Explosion with
  all reserves already fainted. Render both possible survivors and both living leads
  through production BattleView. Assert a smaller surface under the original surviving
  slot, full coverage in both facings and layout containment for two maximum-width actors.

## In-battle challenge exits must forfeit, never save and hide

- The combat save/exit callback called `NSWindow.close()` directly and bypassed the
  delegate's surrender confirmation. App termination checked peer battles only, so
  it also left a running challenge resumable. Existing save/replay tests verified
  persistence and recovery, not the allowed user exit actions.
- Running challenge UI exposes surrender only. Remove the combat save/exit callback
  throughout the root/controller/view chain. Window close and app quit must confirm
  surrender and persist `.lost`; cancellation keeps `.battling`. Preparation and
  between-match saves are separate from this combat-only rule.
- Render actual singles/doubles windows and require the Surrender label and absence
  of Save and exit. Exercise cancelled and accepted app termination against a real
  session and reopen the persisted save to verify that an accepted exit cannot resume.
- Mutation check: allowing termination without calling surrender causes ten assertions
  to fail across singles and doubles (live/persisted phase and repeated exit policy).
  Restore the surrender call before the final test run.

## Explicit same-version ZIP rebuilds must replace equal installed versions

- The normal installer opens an equal or newer app unchanged. A requested rebuild
  with the same version therefore needs an explicit archive flag, otherwise the
  user opens the installer but continues running the unpatched executable.
- `--reinstall-same-version` is valid only with the install-on-launch wrapper. The
  signed launcher plist carries that choice; newer installed versions remain protected.
- Packaging tests check the default and opted-in plist/metadata. A compiled Swift
  policy test covers equal, older and newer versions with both choices. Restoring
  the original `>=` skip policy makes the regression fail; the fixed policy passes.

## Installer launch identity and packaged resources must survive App Translocation

- The installed payload launched from an AppTranslocation mount. Comparing its URL
  string with `/Applications` misclassified the correct executable as a different app,
  threw the generic busy error and rolled back. The log then showed a resource-bundle
  fatal error while the new app's resource location was being removed/restored.
- Validate file identity for normal path aliases; for AppTranslocation, validate both
  complete signatures and require equal code identities. Reject different signed code
  and unrelated copies. Use separate errors for concurrent installs, an installed app
  changing, a newer running app and an unexpected launch path. Preserve quarantine.
- The generated SwiftPM accessor expects a bundle beside the main app or in the build
  checkout. A signed macOS app instead embeds it in Contents/Resources. AppResources
  resolves that physical bundle; CLI/test runs retain the development fallback. Legacy
  Contents/Resources paths are aliases into the one physical resource copy.
- Earlier ZIP checks verified file bytes and executable architecture but never resolved
  the resource bundle from an app without the checkout, or validated a virtual launch
  path. Compiled regression probes now cover both; removing the resource bundle fails
  the lookup probe, and accepting mismatched signed code fails the identity probe.
- A separately signed QA app uses the packaged Node and resource tree, with private
  data/cache directories and no main-app startup, to play an actual move successfully.
  The package tool rejects shipping resource trees without their module bundle.


## Safari continuation must distinguish player escape from wild escape

- A timer advanced every `between` phase, so the Continue button was bypassed after
  the player selected Run. Earlier engine tests checked saved phases only; render
  tests disabled music, which also disabled that timer and hid the live UI path.
- Use the persisted `ran` notice to pause automatic continuation across redraws and
  app restarts. Audio settings must not gate gameplay. Hidden, never-ordered test
  hosts exercise the real timer, including a positive control after wild escape.
- Pixel-art trainer images must bypass NSImage Retina resampling: render the raw
  bitmap with nearest-neighbor integer scaling at integral positions. Tests compare
  every enlarged 3×3 pixel block with its source, including alpha.


## Local QA saves must not depend on protected checkout access

- After re-signing the Safari QA app, startup stalled inside `CompanionStore.load`
  at the file open for a save under the Desktop checkout. Headless tests had used
  temporary saves, so they never exercised the packaged QA launch path.
- Keep Safari QA progress in an isolated temporary or Application Support directory,
  not alongside the app in the Desktop checkout. Copy the existing save unchanged
  and update the QA bundle's state path before re-signing. The production save stays
  untouched. Verify the live bag and ticket count after launch, as well as signatures.

## Safari capture must persist original checks rather than invent visual outcomes

- Earlier Safari capture used one final probability roll and derived failed shake
  counts from a Pokémon profile seed. It could not represent PokéRogue critical
  capture or the actual first/second/third failed check. Tests only covered the
  custom BST probability and a separate presentation timeline, hiding that mismatch.
- Resolve the original critical and shake checks against the persisted session RNG;
  save the result before presentation. Reference vectors, scripted rolls for every
  failure point, guaranteed/critical branches and legacy-save round trips cover the
  production path. Rock/bait remains an explicitly approved final percentage-point
  extension. Audit all 221 catch rates against the pinned original generation data;
  Basculin and Metagross differ from the earlier PokéAPI table.
- Validate every capture WAV and trimmed atlas frame. Use SwiftUI ImageRenderer for
  offscreen evidence: NSHostingView cacheDisplay omits the colorMultiply GPU filter
  and therefore cannot prove the original red absorption tint is present.

## Safari encounters must share the battle's visible-pixel foot anchor

- Safari used a 145-point square centered at a fixed Y and a separate 120-point
  oval. Transparent padding, wide tails and different species heights could place
  the visible stance away from the oval center. Previous capture snapshots checked
  timings, not the stance-to-ground relationship.
- Use the battle renderer's union crop and duration-weighted horizontal stance,
  with PokéRogue's bottom-center origin. Keep the Safari camera fixed; derive the
  black/brown ground width from the species display size once per encounter, never
  from the current GIF pose or capture scale. The existing GIF and static fallback
  bob remain active. Prepared crops/anchors are bounded and reused across capture
  timeline redraws, invalidating when the underlying cached image objects change.
- Offscreen production rendering verifies the actual foot location using asymmetric
  transparent fixtures for small, tall and wide species. All Gen I–V species sizes
  must fit the fixed camera. Existing battle animation and capture tests also run.

## Safari Finish must exercise a real button and atomically keep the caught Pokémon

- The reported unresponsive Leave control only toggled a SwiftUI confirmation state;
  existing coverage invoked store methods directly and never pressed that control.
  Remove the redundant header action as requested. A native target/action Finish
  button and native window-close confirmation now share one finish-and-dismiss API.
- Award the retained individual and clear the session in the same atomic write.
  A failed write must leave both the active catch and the collection unchanged;
  closing an already-credited finished session must not credit it again. Pending
  replacement choices remain protected from accidental dismissal.
- A hidden production host presses the real native Finish button and checks the
  on-disk collection/session, with zero-catch, already-finished, replacement and
  failed-save cases. Rendered-text OCR verifies that Leave, capture/flee rates,
  capture HP and percentage hints are absent. Numeric action-effect translations
  are removed from the Safari UI; internal capture and flee rules are unchanged.

## Safari area transfer must wait for a persisted confirmation

- Continuing after the ball/encounter limit previously chose an area, changed its
  background and spawned a Pokémon in one call, leaving no confirmation boundary.
- Persist an optional pending destination without changing the current area, visit
  count or wild Pokémon. Suspend auto-advance and reject repeated Continue calls
  until the native modal confirmation consumes that destination. Existing saves
  without the new field still decode. Finish clears a pending transfer safely.
- Engine tests cover both triggers, round trips, repeated Continue/Confirm rejection
  and the final-area finish. A hidden production host waits past the normal timer,
  checks the unchanged area, rendered destination and disabled underlying controls,
  then presses the real confirmation button and verifies the saved new encounter.
- Native representable buttons must combine their own enabled flag with SwiftUI's
  isEnabled environment; otherwise an enclosing disabled modal background does not
  disable their AppKit target/action.

## Safari random selection must exclude the last encountered species

- Independent random indices allowed back-to-back appearances of the same species;
  previous encounter tests checked quotas and rarity, not adjacent species IDs.
- Filter the preceding wild species before selecting either ordinary or legendary
  candidates. Use the persisted wild encounter, not the retained catch, so Run,
  replacement decisions, area confirmation and restart preserve the exclusion.
  If the preceding species is an area's sole legendary, use ordinary candidates
  for that encounter rather than violating the no-repeat rule or rerolling forever.
- All areas/pool indices, the eligible legendary gate, sole-legend fallback and
  128 full saved/resumed journeys cover the selection path without visible windows.

## Safari area and battle preset lists must reserve overlay scroller space

- Full release validation found missing scroller lanes in the new Safari area grid
  and the existing battle roster preset list. Focused gameplay tests did not include
  the repository-wide source scanner for scrollable content.
- Apply the shared lane reservation to each scroll view's own grid/stack content,
  rather than outside the ScrollView. Re-run the scanner, actor-isolation check and
  affected Safari/preset tests after the fix. The existing source gate prevents new
  lists from shipping without that reservation.

## Safari rule changes must migrate pending trips before applying tighter limits

- Changing 6/6/8 balls, five encounters and three areas to ten balls, eight
  encounters and two areas would reject existing pending transfer/third-area saves
  as invalid and discard retained catches during sanitization.
- Version the area rules. Cancel obsolete first-area prompts while preserving their
  counters, finish trips already beyond the new area cap with their retained catch,
  and keep unresolved legacy catch replacements until the user chooses. Validate
  after migration; a terminal third-area record is allowed only to complete this
  older trip. New journeys cannot enter a third area.
- Test both independent quota boundaries, second-area completion, legacy pending and
  replacement states, and real store reload/registration without changing wallet or
  inventory. Rendered UI checks verify restored probabilities/action descriptions.


## Safari effect changes must update response gates and persisted modifier bounds

- Rock formerly bypassed accumulated modifiers with a fixed 40% flee gate, while
  saved flee modifiers only admitted nonpositive bait effects. Merely adding a
  positive rock modifier would either leave the old gate active or fail the save.
- Both actions now modify the same persistent percentage-point totals: rock adds
  5 capture / 10 flee, bait subtracts 5 capture / 10 flee. Validate the five-turn
  bounds, preserve positive and negative totals across reload, and reset on encounter
  end. The existing fifth-turn forced escape and capture-first priority stay intact.
- Regression tests distinguish 35% first-rock flee from the old fixed 40%, exercise
  the reduced bait gate, stacked/alternating actions, sanitized round trips and
  reset. All eight language descriptions and the production UI render are checked.


## Safari ball-only transfers must persist candidates instead of a forced destination

- Encounter-count transfer guards, display denominators and validation bounds were
  coupled to the previous eight-encounter rule. Remove the gameplay cap rather than
  changing just the counter label; saturate the informational count on integer overflow.
- At ten used balls, save three distinct unvisited candidates and block continuation.
  Confirm accepts only an offered selection. The modal starts with no selection and
  keeps Confirm disabled until a real native option button is pressed.
- Migrate older encounter-based prompts back to the current area if ten balls are
  not spent; convert due single destinations into stable three-option prompts while
  preserving the old announced destination as one choice. Keep catches and completed
  trips intact. Full model/store tests cover repeated escapes, randomness, persistence,
  invalid choices, both area quotas and the hidden production modal's actual buttons.


## Safari legend coverage must be checked per region, not just as one global ID set

- Type-compatible legends can be placed in the wrong compatible region while the
  global species IDs, totals and type guard still pass, leaving another region
  without any legendary/mythical encounters.
- Require a legendary/mythical candidate in every region in addition to the fixed
  roster and per-region type rules. Seven fixed additions bring the pool to 228
  species with twelve legends/mythicals; existing ordinary pools stay unchanged.
- Tests relocate Terrakion to its other compatible Rock region to isolate the
  missing-legend check and validate the full fixed mapping. The final user rule is
  3% per eligible legendary/mythical species: one candidate gives 3%, two give 6%.
  Tests verify individual counts as well as the combined pool and no-repeat fallback.


### Full-battle renderer checks must budget the complete battle

- The mounted six-on-six challenge test reached its final presentation with the
  engine already finished, but its 65-second whole-battle deadline expired before
  the reward screen settled. Runtime varies with mounted GIF/effect rendering; a
  separate run completed all original assertions in 63.3 seconds.
- Raise only the test scenario's outer safety deadline to 180 seconds. Keep actual
  entry/hit/HP/faint playback and all reward/purchase assertions; do not force the
  presentation-complete callback or shorten production animations.
- Two collection color checks also failed during the full run and passed all
  original pixel assertions on a separate run. Those tests still use a fixed
  100ms render wait, so the initial full-suite result is recorded as a transient
  rendering failure rather than silently reported as an uninterrupted pass.

## 화면 진입 경로에서 사용자 데이터 크기에 비례하는 동기 작업을 하지 않는다

- **증상:** 설정 버튼을 누를 때마다 0.3~0.4초 멈췄다(릴리스 빌드, 실제 세이브 사본 측정, 앱 시작 직후 첫 진입은 약 0.46초).
- **원인:** 설정의 `onAppear` 가 매번 메인 스레드에서 ① 백업 스냅샷 10개(합계 4.2MB)를 전부 읽어 세이브
  전체를 디코딩했고(약 110ms), ② 번들 앱에서는 `SMAppService` 상태를 5~7번 동기 조회했다(약 35~110ms).
  나머지 약 165ms 는 SwiftUI 가 스크롤 안 설정 전체를 한 번에 측정하는 비용이다(샘플의 91%).
- **왜 못 걸렀나:** 지연을 재는 테스트가 없었고, 스냅샷 테스트는 작은 상태 1~2개로만 돌아 비용이 드러나지
  않았다. 로그인 항목 경로는 `AppEnv.isBundledApp` 이 false 인 테스트에서 아예 실행되지 않는다. 스냅샷 비용은
  세이브 크기에 비례해 커지므로 개발 초기 데이터로는 체감되지 않았다.
- **수정:** `SaveSnapshotManager.listSnapshots` 는 파일 크기·수정 시각이 같으면 디코딩한 요약을 재사용한다
  (`SnapshotSummaryCache`, 앱 시작 때 한 번 읽고 이후 약 1ms). `LoginItem`·`LoginItemService` 의 `@MainActor` 를
  풀고 `LoginItem.loadState()` 가 백그라운드에서 조회하며, 설정은 세대 번호로 늦게 온 결과가 토글 변경을 덮지 않게 한다.
- **회귀 가드:** `SaveSnapshotTests.testListingReusesSummariesWhileAFileIsUnchangedAndRereadsItAfterAChange`,
  `LoginItemTests.testSettingsStateIsQueriedOffTheMainThread…`. 캐시를 끄거나 조회를 메인 스레드로 돌리면 각각 실패함을 확인했다.
- **부류 스윕:** UI 의 `onAppear`/`.task` 진입 호출을 전수 확인했다. 나머지는 `await` 비동기이거나, 앱에 내장된 작은
  리소스를 한 번만 읽어 정적으로 보관한다. 남은 큰 비용은 설정 본문 전체 측정(약 165ms)이며 `LazyVStack` 전환은
  고급 설정 자동 스크롤과 얽혀 별도로 다룬다.

## Offscreen production WebGL tests must mount both render layers

- The 3.3.1 full release gate timed out waiting for the first move in the unfocused
  WebGL test, then WebKit reported `failed(removedFromContainer)`. An isolated rerun
  passed all original assertions, so the initial failure was transient.
- The fixture mounted only the foreground web view even though player readiness
  requires both foreground and background bridges. Production mounts both layers.
  Match that composition and wait for both views to belong to the host window before
  starting playback; keep every original speed, motion, background and cleanup assertion.
- The mounting precondition also guards against removing either fixture layer. A search
  for direct `NSHostingController(rootView:PokeRogueBattleSurface...)` fixtures found
  this sole occurrence. No production timing or animation behavior was changed.

## Coverage profiles must use the matching build binary

- After all 2,463 Swift tests passed for 3.3.1, the coverage gate selected an older
  release test binary for the new debug profile because it searched all of `.build`.
  Select the test binary only inside the profile's own build output and retain
  llvm-cov diagnostics instead of suppressing them.
- With both release and debug test bundles present, the old selection fails; the
  paired debug selection reports 94.06% core line coverage against the 75% gate.
  Existing dSYM exclusion remains intact. No tests or coverage threshold were removed.

## 저장한 창 위치는 화면 구성이 바뀔 때마다 다시 판단한다

- **증상:** 절전에서 깨어나면 외장 모니터 두 대에 있던 2·3번 플로팅 펫이 노트북 화면으로 옮겨져 있었다.
- **원인:** 깨어날 때(`screensDidWake`) 한 번만 펫을 다시 배치했다. 외장 모니터는 그보다 늦게 다시 인식되므로 그 순간
  화면 목록에는 노트북뿐이었고, 저장 위치가 어느 화면에도 없어 노트북 임시 위치를 썼다. 모니터가 돌아와도
  `NSApplication.didChangeScreenParametersNotification` 을 받는 곳이 없어 다시 배치하지 않았다. 저장값은 드래그·최초 배치 때만
  쓰므로 외장 모니터 좌표가 그대로 남아 있었다(실제 저장값으로 확인).
- **왜 못 걸렀나:** 위치 테스트는 모두 화면이 고정된 한 순간만 다뤘다(저장 → 복원, 드래그 → 저장). 화면이 나중에 생기는 경로가 없었고,
  1번 펫은 보통 노트북에 있어 같은 구조인데도 드러나지 않았다.
- **수정:** 1번 펫(`FloatingPetController`)과 2·3번 펫(`AdditionalFloatingPets`)이 화면 구성 변경 알림에서 `sync()` 를 다시 돈다.
  1번 펫은 집(.home) 상태에서 드래그가 아닌 창 이동도 위치로 저장했다(`resolveMove`). 그러면 깨어 있는 중 모니터가 빠질 때
  macOS 나 `sync()` 가 옮긴 노트북 임시 위치가 저장돼 원래 자리를 잃는다(리뷰 지적). 이제 드래그만 저장한다.
- **회귀 가드:** `MultipleFloatingPetsTests.testScreenReconfigurationMovesEveryPetBackToItsSavedOrigin` — 저장값만 바꾸고 알림을 보내
  세 펫이 저장 위치로 옮기는지 본다. 두 컨트롤러 중 어느 쪽 관찰을 빼도 실패함을 확인했다.
  `FloatingPetAgentWiringTests.testNonDragMoveAtHomeKeepsTheSavedOriginForTheMonitorToReturn` — 드래그가 아닌 이동은 저장값을
  바꾸지 않고 드래그는 바꾼다. 예전 규칙으로 되돌리면 실패한다. 실제 마우스 드래그 저장은 기존 `testMouseDragMovesAndPersists…` 가 지킨다.
- **부류 스윕:** 위치를 저장하거나 `NSScreen.screens` 로 배치하는 창은 플로팅 펫 두 곳뿐이다(배틀·챌린지·사파리 창은 위치를 저장하지 않는다).
- **남은 한계:** 모니터 좌우 배치를 바꾸면 좌표 체계가 달라져 펫이 다른 모니터에 놓일 수 있다. 위치를 디스플레이 ID 기준으로 저장해야 막힌다.

## 자동으로 끈 설정은 그 조건이 풀릴 때 자동으로 되돌린다

- **증상:** 별표 메뉴로 2번 플로팅 펫을 해제했다가 다른 포켓몬을 다시 지정했는데 2번 펫이 나타나지 않았다(3.3.3, 실제 세이브로 확인:
  12:29 스냅샷 2번=417·3번=172 → 이후 2번=298·3번 없음, `secondFloatingPetEnabled`·`thirdFloatingPetEnabled` 모두 0, 417·172 는 계속 보유).
- **원인:** `AdditionalFloatingPets.sync()` 는 슬롯이 비면 노출 토글을 끄지만, 다시 지정될 때 켜는 반대 방향이 없었다. 사용자는 지정만 하고
  설정에서 토글을 다시 켜야 하는지 알 수 없었다.
- **왜 못 걸렀나:** 테스트는 "빈 슬롯이면 꺼진다"와 "지정·이동이 저장된다"를 각각 봤고, 해제 → 재지정을 이어서 밟는 경로가 없었다.
- **수정:** 직전 동기화에 없던 슬롯이 지정되면(빈 슬롯 → 지정) 토글을 켠다. 이미 지정된 슬롯의 포켓몬 교체와 앱 시작 시의 기존 지정은 켜지 않아,
  "숨기기"로 끈 펫은 그대로 숨는다.
- **회귀 가드:** `MultipleFloatingPetsTests.testAssigningAnEmptySlotTurnsItsSwitchBackOnButReplacingDoesNot`(수정 전 실패 확인),
  `testLaunchingWithAnAssignedButHiddenSlotKeepsItHidden`(시작 시 기존 지정을 새 지정으로 보게 바꾸면 실패 확인).
- **부류 스윕:** 조건부로 사용자 설정을 자동으로 끄는 곳은 이 토글뿐이다(`[floatingPet: slot] = false` 는 빈 슬롯 자동 끄기와 사용자의 "숨기기" 두 곳).
