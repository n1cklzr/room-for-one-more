# Room for One More: Design

First-person psychological horror for PC. You work the night desk at a roadside motel. Some guests aren't human.

**Contains full spoilers.** Milestones are in [PLAN.md](PLAN.md). Licences are in [CREDITS.md](CREDITS.md).

---

## 1. What the game is

**The feeling:** you are tired, underpaid and alone. Someone is standing at the glass. You have about forty seconds to decide whether they are a person.

**Pillars.** If a feature doesn't serve one of these, cut it.

1. **It looks like footage.** Real scale, real light sources, real wear.
2. **The wrong thing is small.** Monsters never look like monsters. The player catches them with evidence.
3. **Suspicion costs money.** Refusing everyone gets you fired. Trusting everyone gets people killed.
4. **The building lies quietly.** It changes when you aren't looking and never comments on it.
5. **Fair.** After any loss, the player can name the two things they missed.

**Setting:** an unnamed interstate exit in late November, 3 °C, raining all week. The motel was built in 1974 and last renovated in 1991. No real brands, no real US state. IDs come from an invented state, so nothing copies a real document.

---

## 2. The night

| | |
|---|---|
| Nights | 7 |
| In-game time | 11:00 PM to 6:00 AM (420 minutes) |
| Real time | 8 minutes, so 1 in-game minute ≈ 1.14 s |
| Clock | Runs during everything, including check-ins. Pauses only in the menu |

### Loop

```
 arrival ──> look ──> ask for ID ──> compare ──> question ──> KEY or REFUSE
    ^                                                              │
    └──── cameras / phone / walk the hall / fix / deliver <────────┘
                              6 AM: count the cash, pay the rent
```

### Check-in at the glass

Everything passes through a tray under the security glass. Nothing appears as a floating menu: the ID and the registration card are physical objects you pick up and tilt under the desk lamp.

1. **Look.** Posture, breath, blinking, clothes, reflection.
2. **ID card.** Photo, name, birth date, address, expiry, number.
3. **Registration card.** The guest fills it in while you watch. Name, plate, home address, signature.
4. **Questions.** Four topics per guest, about 6 s each. Every guest has patience for two or three.
5. **Decide.** Hand over a key from the board, or slide the ID back.

A normal check-in takes 35 to 50 s. Letting a guest wait costs patience, then the sale.

### Between arrivals

| Job | What you do | Why it's risky |
|---|---|---|
| Cameras | One monitor, one feed at a time | What you watch matters (see The Still) |
| Room calls | Answer, listen, pick a reply, or call a room yourself | Ringing phones matter (see The Caller) |
| Power | Walk to the breaker panel, reset the tripped circuit | Dark hall, dead cameras |
| Towels | Take a stack from the linen closet to a door | You must stand at the door and knock |
| Noises | Find the source, decide whether to open the door | Some doors shouldn't be opened |

Leaving the desk always has a price: the bell may ring while you're gone.

### Money

- A room costs **$48**. Cash carries over between nights.
- At 6 AM the rent comes out of the cash drawer. Short means fired, and you retry that night.
- **Guarantee:** rent can always be met by admitting only humans, with at least one human refusal to spare.

| Night | Rooms | Already taken | Free | Arrivals | Monsters | Humans | Rent | Check-ins needed |
|---|---|---|---|---|---|---|---|---|
| 1 | 6 | 2 | 4 | 5 | 0 | 5 | $144 | 3 |
| 2 | 7 | 2 | 5 | 6 | 1 | 5 | $144 | 3 |
| 3 | 8 | 3 | 5 | 6 | 1 | 5 | $192 | 4 |
| 4 | 9 | 3 | 6 | 6 | 1 | 5 | $192 | 4 |
| 5 | 10 | 4 | 6 | 7 | 2 | 5 | $192 | 4 |
| 6 | 11 | 4 | 7 | 7 | 2 | 5 | $192 | 4 |
| 7 | 12 | 5 (one is yours) | 7 | 7 | 2 | 5 | $192 | 4 |

A room where someone died is sealed the next night. If that would leave fewer than *needed + 1* free rooms, the oldest sealed room goes back into service. The bed has been changed. Nobody says so.

### Losing

- **Fired:** short on rent. Retry the night.
- **Taken:** a monster reaches you. Retry the night.
- **Guest deaths don't end the night.** They persist and feed the endings.

---

## 3. The motel

Everything is built to real measurements.

```
        ROAD   ·   neon sign   ·   wet asphalt lot
   ┌──────────── window 2.4 m ───────────┬─ door ─┐
   │  LOBBY, unheated          4.2 × 3.0 m        │
   │  chair · brochure rack · dead heater         │
   ╞═══════ desk 1.07 m high + security glass ════╡
   │  NIGHT DESK, yours        4.2 × 2.4 m        │
   │  monitor · phone · key board · guest book    ├─ door with peephole
   └──────────────────────────────────────────────┘        │
        ┌──────────────────────────────────────────────────┘
        │  linen closet · breaker panel · ice machine
        │  ┌─1─┬─3─┬─5─┬─7─┬─9─┬─11─┐
        └──┤       HALL 1.52 m      ├── fire door
           └─2─┴─4─┴─6─┴─8─┴─10┴─12─┘
```

| Element | Size |
|---|---|
| Office ceiling | 2.60 m |
| Hall | 1.52 m wide, 2.44 m high |
| Guest doors | 0.91 × 2.03 m, peephole at 1.50 m |
| Guest room | 3.7 × 6.1 m |
| Eye height | 1.64 m standing, 1.22 m seated |

- **The hall grows.** Night 1 has doors 1 to 6. Each night adds one door. Every second night the hall is 3.9 m longer than the building allows.
- **The lobby is cold on purpose.** Its heater is broken, so living people show breath and fog the glass. Your side has a small electric heater.
- **The peephole** is in the office's back door. After 2 AM, guests who come to you from the hall knock there.

### Things that change when you aren't looking

Small, authored swaps. A swap fires only if the spot is outside your view, has been for at least 8 s, and isn't on the monitor.

A picture frame flips. The ice machine is on the other wall. Two door numbers use a different typeface. The carpet pattern runs the other way. A door has its hinges on the wrong side. The hall is 60 cm longer. An exit sign points at a wall.

Never more than two per walk, never one that blocks a route, and never during a chase.

---

## 4. Who's human

### Two kinds of tell

This is the fairness system, and it is enforced by tests.

- **Hard tell:** only monsters have it. One is enough to be sure.
- **Soft tell:** anyone can have it. It means nothing alone.

**Rules**

1. Every monster shows **at least 2 hard tells** the player can observe *before* the key is handed over.
2. Those two use **different channels** (for example sight and paper), so missing one place doesn't hide both.
3. Humans never show a hard tell. A human may show 0 to 3 soft tells.
4. A tell carried only by sound always has a visual twin, such as the phone's flashing lamp.
5. Every tell stays visible for at least 4 s, or repeats.

### Shared hard tells

| Tell | Human | Monster | Where to see it |
|---|---|---|---|
| Breath in the cold lobby | Visible puffs, fogs the glass | None | Glass |
| Blink length | 0.10 to 0.25 s | 0.7 s | Glass, close up |
| Reflection | Instant | 0.5 s late | Lobby window, hall mirror |
| Weight shift | Every 6 to 14 s | Never | Anywhere |
| Rain on clothes | Wet, drips | Dry | Glass, lobby floor |

A given monster shows only some of these, so there is no single test that always works.

### Soft tells, shared by humans and monsters

Avoids eye contact. No luggage. Pays cash. Long pauses. Asks which rooms are empty. Expired ID. Wrong plate digit. Gloves indoors. Laughs late. Won't say where they're going.

---

## 5. The five monsters

Each one is a data file: a rule, tells, a threat and a counter. All of them are safe if refused at the desk.

### 1. The Caller (from night 2)
*Moves only while its room phone rings.*

- **At the desk:** before it has a room, it uses yours. Your phone rings and someone walks in. You pick up and nobody is on the line. They have stopped mid-step.
- **Tells:** moves only during ringing. No weight shift. First question is "Is there a phone in the room?"
- **If admitted:** calls come in for its room all night. Each second of ringing moves it closer to another guest, or to you.
- **Counter:** pick up fast, divert the line, or go and unplug its phone. Don't ring its room.
- **Kills when:** total ringing reaches the length of its path, about 22 s.

### 2. The Named (from night 3)
*Harmless until you say its name.*

- **At the desk:** its ID has a perfectly ordinary name. Using a guest's name is the polite choice, and it earns tips from humans.
- **Tells:** the signature line is blank although you watched it write. It asks you not to read the name aloud. One hard physical tell.
- **If admitted:** other guests phone and ask for it by name. Every polite reply contains the trap.
- **Counter:** "sir", "ma'am", "your room", "that guest".
- **Kills when:** its name has been said. It visits a room every 90 s, nearest first, until it is dawn.

### 3. The Neighbor (from night 4)
*Complains about a room that doesn't exist.*

- **At the desk:** asks to be kept away from a room number you don't have.
- **Tells:** its home address on the card is this motel. It names the missing room before you've said how many there are. One hard physical tell.
- **If admitted:** it calls about noise from that room. If you go to look, there is a door.
- **Counter:** be a good clerk. Log it, apologise, stay at your desk. Never deny the room exists, never go.
- **Kills when:** you open the door, or you ignore or contradict it three times and it goes to complain in person.
- **Link:** the room it complains about is the one that appears the next night.

### 4. The Copy (from night 5)
*Looks like a guest already checked in.*

- **At the desk:** the same face, clothes and ID as someone you admitted earlier.
- **Tells:** it is mirrored, so the hair parting, watch and scar are on the wrong side. The original answers if you ring their room, or is visible on camera. It has no key.
- **Human trap:** guests do step out for cigarettes and return. They have their key.
- **If admitted:** by 6 AM only one of them is left.
- **Counter:** check the book, ring the room, compare the ID photo.
- **Conflict:** ringing a room is dangerous on a night with a Caller.

### 5. The Still (from night 6)
*Moves only when no camera is watching it.*

- **"Watching"** means exactly one thing: it is in frame on the feed your monitor is showing. Your own eyes don't count.
- **At the desk:** put the lobby camera on the monitor and it stops mid-word. Rain keeps dripping off its sleeve.
- **Tells:** freezes on camera. No breath while frozen. The camera's clock keeps running.
- **If admitted:** it walks the hall whenever you watch something else.
- **Counter:** find it, then leave the monitor on it. If you must walk the hall, choose the feed before you go. A power cut blinds every camera.
- **Kills when:** it reaches an occupied door, or you.

### Threat director

- One system tracks every active monster and decides what the player hears and sees.
- **At most one jumpscare per night,** as a token the director spends or keeps. Some nights it keeps it.
- Never two lethal threats within 30 s of each other.

---

## 6. Story

You took this job because you needed somewhere to be at night. The motel always has room for one more. You checked in years ago, to room 12. You never checked out.

It is never explained. It is planted:

- The player has no visible breath in the hall, ever.
- Guests sometimes answer a question you haven't asked yet.
- Nobody uses your name, although you typed it on your first timecard.
- On night 7, your reflection in the office window is half a second late.

| Night | Opens on | New | Story beat |
|---|---|---|---|
| 1 | Your name on a new timecard | Learn the job | There's a key on hook 7. There is no room 7 |
| 2 | Room 7 is there | The Caller | The day clerk's notes say "7 rooms, same as ever" |
| 3 | Cash short by one night, dated 1991 | The Named | A guest thanks you for last time |
| 4 | The hall mirror is new | The Neighbor | Complaints about room 10 |
| 5 | Room 10 exists | The Copy | **Your name in the guest book.** Room 12, checked in years ago, never checked out |
| 6 | Your timecard is already punched | The Still | The camera at the far end shows a door past 11 |
| 7 | Room 12, your key on the hook | Any two | You may open it, or not |

### Endings

Checked in this order, so every playthrough gets exactly one.

| # | Ending | Condition | What happens |
|---|---|---|---|
| 1 | **No Vacancy** | 5 or more monsters housed, or 4 or more guests dead | The hall is full. The bell rings. A new clerk asks for your ID |
| 2 | **Checkout** | Otherwise, and you opened room 12 | You find what's in the bed, sign the book, and leave the key. The only daylight in the game |
| 3 | **Night Shift** | Otherwise | You're paid. You sleep. It's 11 PM. There are six rooms |

---

## 7. Night 1 script

No monsters. All five guests are human and two of them act badly. The player isn't told, so the first night teaches doubt and proves that suspicion can be wrong.

Taken: **room 2**, Doreen Pruitt, pays weekly. **Room 5**, Walt Sobczak, falls asleep with the TV on. Free: 1, 3, 4, 6.

| Time | Event |
|---|---|
| 11:00 | Sign the timecard with your name. The day clerk's note covers the basics |
| 11:12 | **Dale Heflin**, trucker, knows the routine. Teaches check-in |
| 11:50 | **Tessa Quill**, soaked, cash, keeps watching the lot. *Soft tells: 3* |
| 12:25 | Room 2 calls: the TV in 5 is too loud. Ring room 5 |
| 1:05 | **Ray Castellano**, salesman, too friendly, ID expired three weeks ago |
| 1:40 | A room wants towels. First walk down the hall |
| 2:20 | **Gordon Ames**, gloves, no luggage, asks which rooms are empty. *Soft tells: 3* |
| 2:50 | The breaker trips. Dark hall. Footsteps that stop when you stop |
| 3:45 | **Irene Voss**, car broken down, exhausted. If you've filled four rooms: "You don't have room for one more?" |
| 4:30 | Knocking from inside an empty room. It stops when you arrive |
| 5:20 | A key is hanging on hook 7 |
| 6:00 | Count the drawer. Pay the rent |

---

## 8. Picture

### Light

Every light in the scene has a visible fixture. No fill lights, no ambient light.

| Source | Type | Colour | Notes |
|---|---|---|---|
| Fluorescent troffer, 2 tubes | Area | 4100 K, slightly green | One tube is dying: flicker plus dark ends |
| Desk lamp | Spot + bulb | 2700 K | Lights guests from one side through the glass |
| Neon sign | Area ×2 | Red, dirty white | Reaches the lobby through wet glass |
| CCTV monitor | Textured area | From the picture itself | Changes when the feed changes |
| Heater coil | Area | About 1200 K | Your side only |
| Sodium lot light | Spot | 2000 K | Shows the rain |
| Vending glow, TV under doors | Textured area | Mixed | Hall |

### Rendering choices

Tested on Godot 4.8 with a throwaway scene the size of the office.

| Need | Choice | Reason |
|---|---|---|
| Global illumination | **VoxelGI**, one per zone, baked at load | In a quick test room it raised picture brightness by 16 to 19% over no GI. SDFGI managed 0 to 3%, most likely because its cells are coarse next to 12 cm walls. Lights stay fully dynamic, so power cuts work |
| Windows, tubes, screens | `AreaLight3D` | Real soft shadows, and it accepts a live texture |
| Wet ground, desk, floor | Screen-space reflections, plus reflection probes | Probes cover what is off screen |
| Mirror and lobby window | Mirrored second camera | Needed for the late reflection |
| Fog | Volumetric, very low density | Visible only near lights |
| Tone | AgX, auto-exposure | Holds highlights like a camera |
| Anti-aliasing | TAA, or FSR 2 when upscaling | |

**Engine limits to work around**

- Any visible area light adds cost to every object on screen. At most 4 are shadowed in view. Distant ones become spots.
- Area light shadows need subdivided meshes close to the light.
- Reflections don't see transparent surfaces, so wet glass gets its own shader.
- VoxelGI needs thick, closed walls. No single-sided planes.

### Camera

58° vertical field of view (adjustable 50 to 80). Slight handheld sway and breathing, both adjustable down to zero. Grain follows exposure, stronger in the dark. Bloom only on real sources. Almost no vignette, no chromatic aberration.

### CCTV

352 × 240, 6 frames per second, one feed rendered at a time. Block compression, smeared motion, burned-in clock, slightly wrong colour by day mode and grey infrared at night. Eyes shine in infrared. Lens dirt and a spider web on camera 3.

### Wear

Every surface tells what happened there: a ring where a cup always sits, cigarette burns by the ashtray, carpet worn along the path people walk, tape holding the glass, wallpaper lifting at the damp seam, fingerprints at hand height and nowhere else.

### People

Rocketbox avatars are detailed for 2010, not for 2026. They hold up at two metres in side light through dirty glass. They won't hold up at 50 cm in even light, so the game never shows that.

- Skin with subsurface scattering, wet eyes with a real highlight, roughness rebuilt from the old specular maps.
- Layered motion: base idle, breathing, weight shift, blinks, small eye movements, look-at.
- Eye contact is held for 2 to 4 s, then broken. Monsters hold it too long, as a soft tell.
- Specular, wrinkle and blend-shape data from the library drive talking and blinking.

---

## 9. Sound

Quiet, close and specific. No music until the endings. Silence is used on purpose.

- **Beds:** rain on the roof, rain on glass, 120 Hz ballast buzz, heater tick, ice machine cycle.
- **Events:** pipes, muffled TV through a wall, a car passing on wet road, the ice drop.
- **Footsteps:** a second set follows about 0.4 s behind you in the hall and stops when you stop. Human guests never cause it.
- **Rooms:** each space has its own reverb, and doors and walls muffle by material.
- **Speech:** subtitles only for now, with breath and small mouth sounds. Every line has an ID so recorded voices can be added later.

---

## 10. How it's built

Godot 4.8, Forward+, typed GDScript with untyped code treated as an error. Scenes `.tscn`, resources `.tres`, models `.gltf`, all text. Only images, audio and mesh buffers are binary.

```
config/tuning.cfg        every tuning number in the game
data/monsters/*.tres     rule, tells, threat, counter
data/guests/*.tres       people, looks, answers
data/nights/*.tres       schedule and story beats
src/core/                clock, night director, economy, save, tuning
src/guests/              generator, tells, behaviour
src/monsters/            one rule script each
src/building/            rooms, hall growth, quiet changes, power, phones
src/desk/                ID, cards, tray, key board, monitor
src/render/              CCTV, mirror, quality presets, camera feel
src/debug/               debug menu
tests/                   headless tests
tools/                   screenshots, benchmark
```

**Principles**

- **Rules don't touch pictures.** Economy, guest generation, monster rules and endings are plain classes that run without a scene. That is what makes thousands of test nights possible.
- **Seeded.** A night is reproducible from its seed, which the debug menu shows.
- **One config file.** `tuning.cfg` allows comments and reloads while the game runs. An unknown or missing key fails the tests.

**Late reflection:** the mirror camera sees a second copy of the monster, posed from half a second ago. The real one is hidden from that camera. It costs one extra skeleton.

**Debug menu (F1):** skip to a night or hour, spawn any monster, force a guest, trigger any event, show active tells, free camera, force an ending, switch quality. Not included in release builds.

### Quality presets

Target: 1080p at 60 fps on **High** with an RTX 3060 or RX 6600 class card.

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Render scale | 67% FSR 2 | 77% FSR 2 | 100% | 100% |
| Global illumination | Half res | Half res | Full, low quality | Full, high quality |
| Reflections | Probes | Half res | Half res | Full |
| Shadowed area lights | 1 | 2 | 4 | 6 |
| Fog volume | 48 | 64 | 96 | 128 |
| Mirror | Half res | Half res | Full | Full |
| Textures | 1K | 2K | 2K | 4K on hero surfaces |

Budget on High, in milliseconds of 16.6: geometry and lights 6.0, shadows 2.5, GI 2.0, reflections 1.2, fog 0.8, occlusion 0.7, post 1.2, CCTV or mirror 1.2. That leaves 1.0 spare.

These are planning numbers. Real ones come from the benchmark on a real card.

### Tests

| Area | Checks |
|---|---|
| Guest generation | 10,000 seeded nights: tells follow every rule in section 4, no duplicate faces except a Copy, names and IDs consistent |
| Economy | Rent is always payable with humans only, including with sealed rooms |
| Monster rules | Each one moves only when its rule allows, kills only when stated, and its counter works |
| Endings | Every combination of inputs gives exactly one ending, and all three are reachable |
| Building | Quiet changes never happen in view and never block a route |
| Config | No missing, unknown or out-of-range values |
| Smoke | Every night boots and runs to 6 AM at high speed with no errors |

---

## 11. Accessibility

Subtitles with speaker and sound captions. Sway, flicker, grain and field of view can be reduced to zero or normal. A flicker-safe mode replaces strobing with slow dimming. Remappable keys. Hold or toggle for every hold action. An option for longer nights (12 minutes).

**Content warning at start:** death, being watched, flickering light, references to missing people.
