# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Stack
Flutter for Android and iOS, as the brief requires. Android is the first test target.

## Users
Someone doing holds and counted reps (stretches, planks, rehab-style isometrics, slow tempo work) at home or in a gym, alone. The phone is on the floor or a bench about two metres away. Their hands are busy and often their head is turned, so they listen first and glance second.

## Product Purpose
Guides an exercise by voice, counting every rep and every second of a hold, so the user never has to look at the phone or count. Success is a whole workout finished without touching or reading the screen, except to say "next".

## Positioning
It waits. In manual mode the coach counts a hold, says relax, and stays silent until the user is ready for the next rep. Interval timers push the user along a fixed clock.

## Operating Context
- Set up an exercise once, then start it many times.
- Screen may be locked; headphones may be in; other music may be playing and is lowered while the coach speaks.
- Fully offline.

## Capabilities and Constraints
- An exercise has a name, sets (1 to 20), reps per set (1 to 50), rest (0 to 600 s) and a rep type: hold (1 to 120 s; advance manually or after a gap) or tempo (one rep every 1 to 30 s).
- During a workout: next, pause, resume, repeat rep, skip rest, stop (always confirmed).
- History lists date, exercise, sets and reps completed.
- Interface language and voice language are separate settings. English ships first; Malayalam follows, so layouts must survive longer words and a taller script.
- Not in this version: voice commands, accounts, sync, social, camera or motion detection.

## Brand Commitments
- Name: "Holdfast" is a working title chosen during the build, not confirmed by the owner.
- Coach voice: calm, encouraging, human. Never a robot, never a drill sergeant.
- The owner asked for: readable from 2 metres; huge current number; clear state; large controls; light and dark; simple and distinctive rather than a default template; fluid and animated like a modern app.

## Evidence on Hand
None. There are no users, testimonials or results to cite.

## Product Principles
1. The voice leads; the screen confirms.
2. The current moment outranks everything else on the workout screen.
3. Never rush the user: waiting is a first-class state, not an idle one.
4. A mistaken touch must never cost a workout.

## Accessibility & Inclusion
Readable at 2 metres, state never shown by colour alone, reduced motion honoured, text scaling supported.

<!-- Source: the owner's written brief, which asked for work to continue without approval. Users and Positioning are inferred from it and have not been confirmed separately. -->
