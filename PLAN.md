# Milestone plan

**Rules for every milestone**

- It isn't done until it runs with zero errors and zero warnings in the log, and all tests pass.
- Work stops at every 🛑 until you've looked at it.
- Nothing is downloaded before you approve it in [ASSETS.md](ASSETS.md).
- A missing asset stays a plain gray placeholder and is listed. It never becomes a cheap-looking stand-in.

| | Milestone | Status |
|---|---|---|
| 0 | Design and plan | ✅ Done, waiting for your answers below |
| 1 | Front office at final quality 🛑 | ✅ Done |
| 2 | Night 1 playable 🛑 | ✅ Built, waiting for your review |
| 3 | Five monsters, one at a time | Next |
| 4 | Nights 2 to 7 | |
| 5 | Three endings | |
| 6 | Performance, polish, release build | |

---

## 0. Design and plan

- [x] Design document, plan, credits log
- [x] Godot 4.8 installed in the build container, checksum verified
- [x] Proved that Forward+ renders here without a GPU, so I can take my own screenshots
- [x] Compared lighting methods and chose VoxelGI
- [x] Asset list with checked sizes and licences
- [x] Your approval of batch A

## 1. Front office 🛑

Only the office, lobby and the view through its window. No gameplay.

1. Project setup: text formats, strict typing, `tuning.cfg`, screenshot tool, quality presets.
2. Room shell at real scale, then materials, then lights, then wear, then props.
3. Rain, wet asphalt, neon, drops on the window.
4. Camera feel: height, sway, exposure, grain.
5. CCTV monitor showing the lobby.
6. **At least 5 review rounds.** Six fixed camera angles each time. I look at the pictures, write down what looks fake, fix it, and shoot again. Every round is kept in `docs/office_review/`.

**Done when:** five rounds are logged, every item on the last list is fixed or explained, and you can walk around it.

**You check:** does it pass for a photo? What's the frame rate on your card?

## 2. Night 1 🛑

1. **Face test first.** One guest at the glass, reviewed like the office. If faces don't hold up, we decide what to do before building on them.
2. Clock, economy, save, night director.
3. Check-in: tray, ID, registration card, questions, keys.
4. Hall, linen closet, breaker, ice machine, rooms 1 to 6.
5. Phones, cameras, towels, power, noises.
6. Five human guests and the full script from the design document.
7. Sound pass, debug menu, tests for guests and economy.

**Done when:** Night 1 runs from 11 PM to 6 AM, can be won and lost, and the tests pass.

**Moved to milestone 3:** visible breath and fogged glass. It is the first shared monster tell, so it is built together with the first guest who doesn't have it.

## 3. Monsters

One at a time, each fully finished before the next: data, rule, tells, threat, counter, tests, debug spawn, screenshots.

| | Monster | Also needs |
|---|---|---|
| 3a | The Caller | Late reflection, breath and blink tells, threat director |
| 3b | The Named | Name choices in every dialogue |
| 3c | The Neighbor | The door that isn't there |
| 3d | The Copy | Mirrored guests, returning guests |
| 3e | The Still | Camera "watching" rule |

## 4. Nights 2 to 7

Growing hall, quiet changes, story beats, guest pool, difficulty from the money table. Simulated nights check that the balance holds.

## 5. Endings

Room 12, three endings, ending logic tests, full playthrough of each.

## 6. Release

Optimise on real hardware, settings menu, accessibility, Windows and Linux builds, final licence check.

---

## Testing while you're away from your PC

| What | On an iPhone | How |
|---|---|---|
| How it looks | Yes | Full-size screenshots and short walkthrough videos, rendered here with the real Forward+ renderer |
| Walking around the office | Yes | [The browser version](https://n1cklzr.github.io/room-for-one-more/), with touch controls. Its light is baked, so it comes close to the PC version, but reflections, rain and shadows outside are simpler. Judge the final look from the PC pictures |
| How Night 1 plays | Yes | The same page. Guests, hall and events are the same game as on the PC. It is tested in Chromium set up like an iPhone, not yet on a real one |
| Frame rate | No | Benchmark on the RX 6600, once you're home |

Until that benchmark has run, performance is **unconfirmed** in every milestone.

---

## Biggest risks

| Risk | What I'm doing about it |
|---|---|
| **Faces don't pass as real.** The avatars date from about 2010 | Staging is designed around it. Tested first in milestone 2, before anything depends on it |
| **I can't measure frame rate.** This container has no graphics card; one 1080p frame takes about 1.5 s | A benchmark tool you run on your PC. I tune from its report |
| **Free libraries lack motel-specific props** | Listed honestly as placeholders in ASSETS.md, with options |
| **Software rendering may differ slightly from a real card** | You confirm the look at both 🛑 stops |

---

## Decisions I need from you

| | Question | If you say nothing |
|---|---|---|
| 1 | ~~Approve batch A in ASSETS.md?~~ | Answered: approved and downloaded |
| 2 | Where may the desk phone and other missing props come from? | They stay gray |
| 3 | ~~Which graphics card do you have?~~ | Answered: RX 6600 (ASRock Challenger). High must hold 60 fps on it at 1080p |
| 4 | Night 1 has no monster, only humans who seem wrong. OK? | I build it that way |
| 5 | Voices: subtitles only for now? | Yes, with room to add recordings later |
| 6 | Sounds: you didn't name a source. CC0 recordings from Freesound? | I generate hums, rain and rings myself, and list the rest as missing |
