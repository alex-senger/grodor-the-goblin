//STUDENT NAME: Alex Senger
//STUDENT ID: xxx

/* =============================================================================
 * Hero agent - "Escape The Forest"
 *
 * Goal of the agent:
 *   Sweep the 8x8 forest in a systematic (left-to-right, top-to-bottom) manner,
 *   collecting exactly ONE gem, ONE coin and ONE vase. Only if all three have
 *   been gathered does the Hero travel to the Goblin and hand them over. If the
 *   forest does not contain all three items, the Hero must NOT bother the Goblin.
 *
 * Design notes (how the agent is "rational"):
 *   - It never wanders aimlessly: movement during the search is the deterministic
 *     next(slot) scan, which is guaranteed to cover every square of a static grid.
 *   - It only picks an item it actually still needs (the "not hero(..)" guard),
 *     so duplicate items in the forest are simply ignored.
 *   - It knows when to give up: once every square has been inspected and the set
 *     is still incomplete, it stops rather than pestering the Goblin.
 *   - It copes with the teleporter: a teleport is detected and the teleporter
 *     square is recorded as "inspected" so full-grid coverage can still be
 *     concluded, and a bounded effort counter guarantees termination regardless.
 * ========================================================================== */

/* -----------------------------------------------------------------------------
 * Rules (the at/1 rule was provided in the template).
 * Hero is at the position of agent P if P's position is identical to Hero's.
 * -------------------------------------------------------------------------- */
at(P) :- pos(P,X,Y) & pos(hero,X,Y).

// "have_all" succeeds once the Hero is carrying one of each treasure.
have_all :- hero(gem) & hero(coin) & hero(vase).

/* -----------------------------------------------------------------------------
 * Geometry helpers - used to steer one step AROUND a known teleporter when
 * delivering, so the Hero is not flung away just as it reaches the Goblin.
 * (In preset 4 the teleporter sits diagonally next to the Goblin.)
 * -------------------------------------------------------------------------- */
// step(From, Toward, Result): the coordinate after ONE step from From toward Toward.
step(F,T,R) :- F <  T & R == F + 1.
step(F,T,R) :- F >  T & R == F - 1.
step(F,T,R) :- F == T & R == F.
// hits_tele/6: the direct one-step move from (HX,HY) toward (PX,PY) lands on (TX,TY).
hits_tele(HX,HY,PX,PY,TX,TY) :- step(HX,PX,TX) & step(HY,PY,TY).


/* -----------------------------------------------------------------------------
 * Initial goal: announce ourselves, remember that the start square (0,0) has
 * been inspected, then begin the systematic search with 0 steps taken so far.
 * -------------------------------------------------------------------------- */
!started.

+!started : true
   <- .print("I'm not scared of that smelly Goblin!");
      +visited(0,0);          // (0,0) is where we begin, so it is already inspected
      !search(0).             // start sweeping; the argument counts scan steps taken


/* =============================================================================
 * The search loop: !search(S), where S is the number of next(slot) steps taken.
 * Jason tries the plans below in source order and runs the first whose context
 * holds, so the ordering encodes the Hero's priorities.
 * ========================================================================== */

/* (1) SUCCESS - we are carrying all three treasures.
 *     Walk to the Goblin (reusing the at/1 rule via the !at plan) and drop them. */
+!search(_) : have_all
   <- .print("I have the gem, the coin AND the vase - time to find the Goblin!");
      !at(goblin);                      // move, one step at a time, onto the Goblin
      .print("I'm standing right on the Goblin now.");
      drop(gem); drop(coin); drop(vase);// the Goblin perceives these and stashes them
      .print("There you go, Goblin - now hand back my belongings!").

/* (2) GIVE UP (principled) - every one of the 64 squares has been inspected and
 *     we still do not hold all three, so the forest is genuinely missing an item.
 *     A rational agent does not visit the Goblin in this case. Note this can only
 *     fire when an item is truly absent: if all three were present, inspecting all
 *     64 squares would necessarily have collected them, so plan (1) would win first.
 *     The teleporter square is also recorded as inspected (see plan 7), so the
 *     count can still reach 64 when a teleporter is present. */
+!search(_) : .count(visited(_,_), C) & C >= 64
   <- .print("I have inspected every square of the forest and items are still missing - I won't waste the Goblin's time.").

/* (3) GIVE UP (defensive failsafe) - guarantees the agent always halts even under
 *     a pathological teleport sequence that never lets the scan cover the grid.
 *     This is deliberately far higher than any normal search needs (a full sweep
 *     is 64 steps); in practice plan (1) or (2) always fires long before this. */
+!search(S) : S >= 1000
   <- .print("I've roamed the forest far too long and still can't gather everything - I'll head home empty handed.").

/* (4-6) COLLECT - if the current square holds an item we still need, pick it up.
 *       The "not hero(..)" guard means a second item of a type we already carry
 *       (a duplicate) is left untouched. Picking does not move us, so we re-enter
 *       !search with the SAME step count S to re-examine this square. */
+!search(S) : gem(hero)  & not hero(gem)
   <- .print("A gem here - picking it up.");  pick(gem);  !search(S).
+!search(S) : coin(hero) & not hero(coin)
   <- .print("A coin here - picking it up."); pick(coin); !search(S).
+!search(S) : vase(hero) & not hero(vase)
   <- .print("A vase here - picking it up."); pick(vase); !search(S).

/* (7) AVOID A KNOWN TELEPORTER - there is no percept for the teleporter, so the
 *     Hero must step on it once to learn it exists (plan 8 detects that). Once its
 *     location is known, a rational agent should not keep walking into the trap.
 *     If the very next scan square is the known teleporter and it sits in the
 *     middle of a row, step one square OFF the row and back ON (a detour around
 *     it) rather than onto it, then resume the scan just past it. This replaces
 *     the random re-teleporting with a single discovery teleport followed by a
 *     clean, deterministic sweep. (Edge-of-grid teleporters fall through to plan 8.) */
+!search(S) : pos(hero,HX,HY) & teleporter(TX,TY) & TY == HY & TX == HX + 1 & TX > 0 & TX < 7
   <- .print("I remember a teleporter at ",TX,",",TY," - walking around it.");
      if (TY > 0) { IY = TY - 1; } else { IY = TY + 1; }; // a row neighbouring the teleporter
      move_towards(TX, IY);              // step diagonally off the teleporter's row
      move_towards(TX + 1, TY);          // step back onto the row, just past the teleporter
      +visited(TX,IY); +visited(TX,TY); +visited(TX + 1,TY); // account for the squares involved
      !search(S + 1).

/* (8) DEFAULT - nothing to collect here, so advance one square in the scan.
 *     pos(hero,X,Y) is always available, so this acts as the fall-through plan. */
+!search(S) : pos(hero,X,Y)
   <- // Index (0..63) of the square the scan SHOULD move to next.
      EI = ((X + (Y * 8) + 1) mod 64);
      next(slot);                       // systematic left-to-right, top-to-bottom step
      ?pos(hero,NX,NY);                 // where we actually ended up after the step
      +visited(NX,NY);                  // record this square as inspected
      AI = (NX + (NY * 8));             // index we actually arrived at
      // If we did not land on the expected square we must have stepped on a
      // teleporter. Record the teleporter square (the one we aimed for) as
      // inspected too, otherwise it would never be perceived and full-grid
      // coverage could never be detected.
      if (AI \== EI) {
         TX = (EI mod 8); TY = (EI div 8);
         +visited(TX,TY);
         -+teleporter(TX,TY);           // remember where the teleporter is, for safe delivery
         .print("A teleporter whisked me from square ",EI," to ",NX,",",NY,"!")
      };
      !search(S + 1).                   // one more step taken, keep searching


/* =============================================================================
 * Movement helper: !at(P) walks the Hero, one step at a time, onto agent P's
 * square. This is the "applicable plan" required to make use of the at/1 rule.
 * ========================================================================== */

// Base case: we already share P's square - nothing more to do.
+!at(P) : at(P)
   <- .print("Arrived at ",P,"'s square.").

// Teleporter-aware case: a direct step towards P would land on the known
// teleporter. Sidestep along the axis that keeps us off the teleporter square -
// moving horizontally is safe whenever we are not already on its row (HY \== TY),
// otherwise we move vertically. At least one axis is always safe, because being
// blocked on both would mean we are standing on the teleporter itself.
+!at(P) : pos(hero,HX,HY) & pos(P,PX,PY) & teleporter(TX,TY)
          & hits_tele(HX,HY,PX,PY,TX,TY) & HY \== TY
   <- .print("The teleporter is on my direct path to ",P," - stepping around it.");
      move_towards(PX,HY);              // horizontal-only step (stays off the teleporter's row)
      !at(P).
+!at(P) : pos(hero,HX,HY) & pos(P,PX,PY) & teleporter(TX,TY)
          & hits_tele(HX,HY,PX,PY,TX,TY)
   <- .print("The teleporter is on my direct path to ",P," - stepping around it.");
      move_towards(HX,PY);              // vertical-only step (stays off the teleporter's column)
      !at(P).

// Normal recursive case: take one step straight towards P, then check again. This
// also re-aims if the Goblin's position is re-read after, e.g., a teleport en route.
+!at(P) : pos(P,X,Y)
   <- move_towards(X,Y);
      !at(P).
