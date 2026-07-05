# Escape The Forest — Grodor the Goblin

A [JASON](https://jason-lang.github.io/) (AgentSpeak) multi-agent system in which a **Hero** agent searches an 8×8 forest, collects three treasures, and delivers them to a **Goblin**.

> Grodor the Goblin has stolen some of your items. To get them back he sends you into the forest to collect a **coin**, a **vase**, and a **gem**, then return them to him. Rather than brave the forest yourself, you employ an autonomous agent to do it for you.

This repository is my solution to a mid-module assignment: the task was to implement the Hero agent (`src/agt/hero.asl`). The forest environment and the Goblin agent were provided and are unchanged.

## Demo

| Hero collects all items (preset 0) | Hero survives the teleporter (preset 4) |
| --- | --- |
| Sweeps the grid, picks up coin → vase → gem, walks to the Goblin, drops them. | Repeatedly teleported, yet still gathers one of each and delivers. |

## Requirements

- **Java 17+** (tested with Temurin 17)
- **Gradle** — the build pulls `jason-interpreter:3.2.0` from Maven. If you have the Gradle wrapper you can use `./gradlew`; otherwise use a locally installed `gradle`.

## Running

The environment preset is chosen by the argument on **line 3 of `forest.mas2j`** (`ForestEnv(N)`):

```text
environment: csck504.ForestEnv(0)
```

Then run:

```bash
jason forest.mas2j
```

A Swing window opens showing the 8×8 grid, the Hero (yellow), the Goblin (green) and the items. Agent reasoning is printed to the console.

### Environment presets

| Preset | Highlight |
| -----: | :-------- |
| 0 | All items present |
| 1 | Not all items present |
| 2 | Goblin in a random position |
| 3 | Some duplicate items present |
| 4 | A teleporter is present |
| 5 | A fully random configuration |

In every preset the grid is 8×8, the layout is static once created, and the Hero starts at `(0,0)`.

## How the Hero agent works

The Hero is a BDI agent whose behaviour is one recursive goal, `!search(S)`, where `S` counts the scan steps taken. Jason selects the **first applicable plan in source order**, so plan order encodes the agent's priorities:

1. **Deliver** — once a `have_all` rule confirms it is carrying a gem, a coin *and* a vase, it walks to the Goblin (via an `!at(goblin)` plan that reuses the provided `at/1` rule) and drops all three. The Goblin then stashes them.
2. **Give up (principled)** — if all 64 squares have been inspected and the set is still incomplete, the forest is genuinely missing an item, so the Hero stops **without** bothering the Goblin.
3. **Give up (safety net)** — a bounded effort counter guarantees termination even in a teleporter-scrambled, impossible forest.
4. **Collect** — if the current square holds an item it still needs (guarded by `not hero(...)`, so **duplicates are ignored**), it picks it up.
5. **Search** — otherwise it advances one square with the deterministic `next(slot)` scan (left-to-right, top-to-bottom).

**Teleporter handling:** the environment exposes *no* percept for the teleporter, so the Hero can only learn of it by stepping on it once and noticing the jump. The scan step predicts the next square; if the Hero lands somewhere unexpected it deduces it hit a teleporter and records its location. From then on, when the teleporter is the next square in the scan, the Hero **walks around it** (a short `move_towards` detour off the row and back on) instead of onto it — turning a forest that used to bounce it around randomly into a single discovery teleport followed by a clean, deterministic sweep. The same recorded location is used to **sidestep the teleporter during delivery**, since it sits diagonally next to the Goblin.

The code is heavily commented to explain the reasoning behind each plan.

## The environment interface

The agent interacts with the world through these percepts and actions (defined in `ForestEnv.java`):

**Percepts** — `pos(hero,X,Y)`, `pos(goblin,X,Y)`, `gem(hero)` / `coin(hero)` / `vase(hero)` (an item is on the Hero's square), and `hero(gem)` / `hero(coin)` / `hero(vase)` (the Hero is carrying that item).

**Actions** — `next(slot)` (advance one square in the scan, wrapping around), `move_towards(X,Y)` (one step toward a location), `pick(item)`, and `drop(item)`.

## Lessons learned

Building this agent surfaced a number of insights worth recording — both about BDI/AgentSpeak programming and about the environment itself.

### Agent design

- **Plan order *is* the control logic.** Jason runs the first applicable plan in source order, so listing the plans from highest to lowest priority (deliver → give up → collect → search) replaces an explicit state machine. Getting the *order* right mattered more than any individual plan.
- **Rationality means knowing when to stop.** The hardest part of "collect three items" was the case where an item simply isn't there. The agent must be able to conclude the forest has been *fully searched* and then deliberately *not* visit the Goblin — inaction can be the rational choice.
- **Give up on evidence, not on a timer.** My first version gave up after a fixed number of steps. That was subtly wrong: under the teleporter it could exhaust its step budget *before* reaching the last item and abandon a winnable forest (~13% of teleporter runs). The fix was to give up only once *every* square has genuinely been inspected (`count(visited) >= 64`) — a condition that, by construction, can never fire when all items are actually present. A large step cap remains only as a defensive guarantee of termination, never as the primary decision.
- **Guard against duplicates declaratively.** A single `not hero(item)` guard in the context of each "collect" plan is all it takes to make the agent ignore duplicate items — no counting, no special cases.
- **An agent can only act on what it can perceive.** The teleporter has *no percept*. The agent therefore cannot avoid it on first contact; it must step on it once, *learn* its location from the unexpected position jump, and only then act on that knowledge. This "discover by experience, then exploit the belief" pattern is very much in the spirit of BDI.
- **Turn a hazard into knowledge.** Once the teleporter's location is a belief, re-walking into it is irrational. Detouring around a *known* teleporter converts a random, bouncing search into a single discovery teleport followed by a clean, deterministic sweep — which in turn makes the give-up decision deterministic too.

### Environment & tooling

- **`getAgPos()` returns a live reference.** The provided `nextSlot()` mutates the `Location` it gets back from `getAgPos(0)` *in place*, which means the agent's previous cell is never cleared in the model — a reminder to treat positions as values, not shared references.
- **Verifying a probabilistic bug needs many runs.** The teleporter failure only appeared in a minority of runs, so a single successful demo proved nothing. Reasoning about *why* (the scan-index geometry that makes the lone vase reachable only from a narrow range of teleport landings) was more reliable than hoping to reproduce it.
- **Jason's grid GUI doesn't refresh on macOS.** `GridWorldView` paints moves incrementally via `Canvas.getGraphics()` rather than a full Swing `repaint()` on the EDT, and those direct draws are not flushed on macOS — so the window looks frozen even though the model is updating correctly. A small `javax.swing.Timer` forcing a periodic full `repaint()` is the reliable workaround (rendering only; it changes no agent behaviour).

## Acknowledgements

The forest environment (`ForestEnv.java`) and the Goblin agent (`goblin.asl`) were provided as part of the assignment. The Hero agent (`hero.asl`) is my own work.
