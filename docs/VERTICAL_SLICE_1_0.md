# THE HOLLOW TIDE — Vertical Slice 1.0

## Production goal

Turn the playable combat prototype into one representative, polished section of the final game. The slice must prove the core loop: explore a compact connected space, uncover a story through environmental evidence, inherit a meaningful ability, use it in traversal and combat, and confront a boss whose behavior teaches the player what the inherited skill means.

## Canonical narrative premise

The sea once carried the memories of the dead. The royal attempt to restore one lost life helped trigger the Great Recession, when the sea withdrew beneath the world. The protagonist awakens carrying a remnant of the First Tide. The central question is not simply whether the past can be recovered, but who pays when the living refuse to let it go.

## Inheritance system

Abilities are not arbitrary upgrades or loot drops. They are legacies left by people and institutions whose choices helped shape the catastrophe. Each legacy has:
1. A historical source and a human conflict.
2. A discoverable memory or testimony.
3. A playable ability with a clear input and gameplay purpose.
4. A contradiction or uncomfortable truth that complicates the source's reputation.
5. A visual and audio identity that can be reused throughout the game.

The protagonist does not copy a dead person's entire identity. They inherit a technique and become responsible for what that technique represents.

## First three legacies — Forgotten Shore

| Memory | Legacy | Ability | Existing control |
|---|---|---|---|
| The Retreating Current | The Shore Wardens | Tide Step / dash | SHIFT |
| The Unstruck Bell | The Bellwrights | Bellbreaker / heavy + down strike | K |
| The Witness Beneath the Salt | The First Witnesses | Echo Wave | L |

Quick attacks, jumping, and parrying remain the protagonist's baseline combat training. The three legacy abilities are gated behind their matching memories. The three-memory gate to the Tidekeeper arena remains intact.

## Canonical legacy conflicts

### The Shore Wardens
They saved some refugees by abandoning the outer villages. Their movement technique embodies survival, but its origin is a morally compromised retreat.

### The Bellwrights
They forged the resonant locks used beneath the royal court, then became rebels against the system they helped build. Their heavy technique embodies liberation through destruction and responsibility for one's creations.

### The First Witnesses
They preserved and transmitted memories, but every retelling altered what it carried. Their Echo technique embodies the tension between testimony and truth.

## Current implementation scope

- Keep the existing combat timings, damage, hitboxes, energy costs, boss behavior, and arena gate unchanged.
- Unlock SHIFT dash after the first Shore memory.
- Unlock K heavy/down attacks after the second Shore memory.
- Unlock L Echo after the third Shore memory.
- Derive unlocked abilities from the existing saved memory flags. This keeps existing version-1 save files compatible and avoids a risky save migration.
- Keep quick attacks, jump, and parry available as baseline abilities.
- Show which legacies have been restored in the HUD.
- Preserve the existing three-memory arena requirement.

## Vertical Slice roadmap

### VS-01 — Inheritance foundation
- Establish the legacy registry and canonical lore.
- Connect the three existing memories to three existing combat abilities.
- Verify old saves, unlock order, and combat regression tests.

### VS-02 — Forgotten Shore art direction
- Replace procedural placeholder presentation incrementally, not all at once.
- Establish player silhouette, palette, material language, background depth, platform edge treatment, and memory-shrine visual language.
- Keep collision geometry independent from art.

### VS-03 — First Witness memory sequence
- Add one short playable or interactive memory scene.
- Reveal a contradiction in the First Witnesses' history.
- Let the player test Echo outside the boss arena without making the lore a text dump.

### VS-04 — Tidekeeper encounter pass
- Give the boss a readable silhouette, authored telegraphs, stronger phase identity, and a story connection to the three legacies.
- Preserve fairness and the current combat response windows.

### VS-05 — Slice polish
- Add sound feedback, impact layering, transitions, checkpoints, and save validation.
- Run the full combat regression suite and a manual end-to-end playthrough.

## Non-goals for this slice

- Do not add all eight planned regions or twelve bosses.
- Do not create a large skill tree or random loot system.
- Do not rewrite the combat system while art and narrative foundations are being proven.
- Do not claim runtime validation until the project has actually been launched and tested in Godot 4.4.
