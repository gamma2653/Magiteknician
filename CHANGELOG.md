# magiteknician

## 0.4.0

### Minor Changes

- d956545: Three spells that use φ, Equivalence. Transmute makes your ward into health. Exchange gives you the foe's ward and the foe yours. Echo casts the foe's last spell again as your own. The campaign teaches them and the instructors know them. Players whose games have different spells can still duel, with the spells both have.
- 5eb5320: Versus: a host on the same network is listed in the versus menu, to be joined by pressing it. The port can be chosen, and written after an address. When a duel is over it can be fought again, once both players have asked to.
- c02ad4b: Six spells of the higher ranks, whose rhythms are not even and have to be learned: Sunder, Stillness, Rime Lance, Restoration, Aegis and Cataclysm. The second half of the campaign teaches them. The practice range writes a spell's rhythm as the ticks from each stroke to the next. No two spells have the same rhythm.
- c18a383: Cadence. When a cast is over its beat goes on, and a cast that begins on a beat of it, at the same tempo, follows the one before. Each cast in a row that does is 5% stronger than the last, up to 20%. A fizzle, a cast given up and a cast broken end it. The instructors keep a cadence too.
- 9d0de24: The opponents speak. Each greets you before the duel, remarks on it as it goes, and has the last word when it is over. The campaign tells what happens before each duel and after it, won or lost, and has an epilogue. The card over the arena can be read: it no longer lets the runes under it show through, and it stays in the middle of the screen however much is on it.
- 7453de5: Replays. Every duel you finish is recorded, against an NPC or as the host of a duel against another player, and the last thirty are kept. Replays in the main menu lists them. A recording can be paused, slowed to a quarter of its speed, hurried to four times it, and begun again.
- 89602a4: Loadouts. Six spells can be brought to a duel, and which six is chosen before it: in the campaign from the spells you have learned, and in versus from every spell there is. Each player in versus is told what the other brings. The practice range has more spells than number keys, and the last slot of its bar turns the page.
- 49cbf5c: The keys can be chosen in the options: the seven runes, hearing the spell and giving up a cast. A key that is in use changes places with the one it replaces. The runes can be had in seven colours that can be told apart by an eye that does not see red, or green, or blue. As they were painted, two of them are all but one colour to an eye that does not see red.

## 0.3.0

### Minor Changes

- 707c5d3: The game can be played on a Mac. The download is for Macs with Apple silicon (M1 and later) on macOS 13 or later.

## 0.2.1

### Patch Changes

- a3caa57: Version 0.2.0 was never given out: its release could not be made. Everything listed under 0.2.0 comes with this version, and nothing else has changed.

## 0.2.0

### Minor Changes

- 903419e: A new cursor. While you cast it is a ring that aims with its centre and draws in when you strike, and it trails ink in the colour of the rune to strike next. In menus it is a drop of sap that points with its tip. The brush the game began with can be had back in the options, and the choice is kept.
- 93e35a0: A spell can be heard to land. A blow, a ward going up, taking a blow and breaking, mending, a chill, a broken cast and a fizzle each have a sound, heard as the thing is seen. A harder blow is louder and lower. A recording put in `magiteknician/assets/audio/spells/` takes the place of any of them.
- 7355f4a: In a duel between two players, a spell is shown landing on both screens. The host says what each cast did, and the guest shows it. Players on this version and the one before can still duel each other; the one on the older version sees the duel as they did.
- c72f199: A spell can be seen to land. It crosses to the foe as a streak in the colours of its runes, bursts where it gets through, and flares on a ward that stops it. The grade of a cast is written beside its caster. A ward is a ring round its caster that runs down with the ward's time, and a chill is icicles round the rim. How much a spell did is how big it is drawn.
- 5db36d3: While there is a rune to strike, the keys are read 500 times a second and not once a frame. A fast cast had been judged as less steady than it was: a hand good enough for the best grade every time got it little more than half the time at 60 frames a second. This works the machine harder, and can be turned off in the options.
- cc1d4e7: The options have a volume. It is heard as the slider moves, a rune chimes when the slider is let go, and the choice is kept.

### Patch Changes

- 8833d7e: Every button in the main menu has a tone of its own, and the tones go down the menu a semitone at a time. Continue and Practice had been sharing one, and Versus and Options another.

## 0.1.0

### Minor Changes

- 5c12127: The first playable build.
  
  - Cast spells by striking their runes in rhythm, at whatever tempo you choose.
  - A campaign of nine duels, from the academy's training sphere to the Arch-Magus.
  - A practice range that shows how each stroke was judged.
  - Duels against another player over a network.
  - Nine spells to learn.
- f29bf79: The main menu shows which version of the game you are playing, and each release comes with the game built for Windows and Linux.
