# magiteknician

## 0.5.0

### Minor Changes

- ee9d6a9: Recordings can be renamed, exported and deleted from the Replays menu. **Rename** gives a recording a name of your own, which is kept in its file. **Export** writes a copy wherever you choose. **Delete** asks before it deletes. A recording whose file has gone or is read-only says so instead of being changed. A duel that could not be recorded, because the disk was full or the folder could not be written to, now says so on the card at its end, and why.
- 33aed9d: The practice range has a drill. **Drill** casts the spell on the circle ten times over and keeps score as it goes: points for each cast, a streak of casts graded B or better, and how much of it was on the beat. When it ends, a summary says what it came to. It is for learning a spell before it is wanted in a duel.
- 489720f: A recording can be gone through. The slider under it goes to any moment of it: click where to go, or drag it and let it go there. **-10 s** and **+10 s** beside it go ten seconds back or on. Going to a moment fights the duel again up to it at once: nothing cast on the way is heard, the log says what it would have said had the duel been watched to there, and a recording that is paused stays paused.
- 489720f: A recording can be starred in the Replays menu. A starred recording is listed first, keeps its star from one session to the next, and is never thrown away to make room for newer ones. A file among the recordings that cannot be read is now listed too, last, and says why: it is damaged, or it was written by a later or earlier version of the game. A recording that cannot be watched is marked so in the list.

### Patch Changes

- 39c4f7b: Choosing another spell part-way through a cast now gives that cast up, as Esc does. Before, the cast was dropped without a word: a Flinch could still break it, the opponent still saw it coming, and the cadence went on as if it had been finished.
- b889634: A Bulwark cast over a stronger ward is now wasted whole. Before, its ward was wasted but its 30% was still set on the ward that was up, so a Bulwark over an Aegis made the Aegis turn back less, and one over a plain ward made it turn blows back. The same went for an echoed Bulwark, and an NPC would reach for one for that alone. The combat log no longer says a wasted ward was raised or that 0 was healed, and a save that lists a spell twice no longer brings it twice.
- f15d690: A campaign win that could not be saved now says so in the duel's verdict, instead of only in the log. The progress is kept while the game is open and saved again with the next win or choice of spells. A `save.json` mended by hand with something other than a number where a number belongs is no longer taken for no save at all, which let New Game write over it without asking. A best win is read as no better than 100% quality and no faster than 0 seconds.
- a166f2c: A duel fought without choosing spells brings six, the standard six of a duel between players, and not every beginner's spell, which had come to seven. Recordings of duels begun in the same second against the same foe are listed in the order they were fought: the tenth is listed before the ninth, and not after the second.
- c25aab3: The options and the campaign's progress are written whole or not at all, so a game that stops while it saves no longer loses them. A file of either that cannot be read is put aside, as `settings.json.unreadable` or `save.json.unreadable`, rather than written over, and New Game no longer replaces a save that could not be read without a word. Options that could not be saved are saved again when the options are left. A button pressed again while the main menu or the options fade out no longer starts the fade again or goes somewhere else, Continue no longer does nothing when the save has gone since the menu was opened, and Options in the main menu is on one line.
- f120429: A recording with something other than a number where a number belongs, as one mended by hand can have, no longer stops the replays menu or the replay arena with a script error. What is not a number is read as if it were not there: how long the duel lasted, who won it, and the mean quality. A word where the winner belongs no longer makes the duel a victory, and a name that is not text is no longer shown as "<null>". Something done that does not say what it was, whose it was or when, and a stroke that does not say where it was made or by what clock, makes the file one that cannot be read. A duelist whose health or chi is no number above 0 makes the recording one that cannot be watched, and the list says why, where before the duel was fought by a duelist beaten before the first stroke. So does a duelist whose chi comes back at a rate that is not a number of 0 or more, and a recording that leaves either duelist without a name in text.
- a106413: A replay that ends before anybody has won is no longer called a defeat. The card says it is not finished, and when a replay ends differently from the duel, the card says who won when the duel was fought. A recording that cannot be played now says why, in the list and in the arena, and the list says how many files it could not read instead of passing over them or saying nothing was recorded. A recording is written whole or not at all, and two duels against the same foe begun in the same second no longer overwrite each other.

## 0.4.0

### Minor Changes

- 9c24079: A training sphere stands in the practice range, and a cast that is finished lands on it as it would on a foe in a duel: it is seen, written and heard. The sphere is whole again before every cast, and you are taken to be half hurt, so that a mending always has something to mend.
- 07d61e9: The runes, the spells and the menus each have a volume of their own. In the options, under **Volume**, which is still the volume of everything, they can each be turned up, down or off, and each is heard at its new volume as its slider is let go.
- abfc3cc: The card on which the spells to bring are chosen has the menus' tones: the spells one tone, and Done the one under it. So do the card over a duel, the practice range's Back, the buttons under a recording and the question asked before starting over. Only the spell bar is left silent.
- d956545: Three spells that use φ, Equivalence. Transmute makes your ward into health. Exchange gives you the foe's ward and the foe yours. Echo casts the foe's last spell again as your own. The campaign teaches them and the instructors know them. Players whose games have different spells can still duel, with the spells both have.
- 5eb5320: Versus: a host on the same network is listed in the versus menu, to be joined by pressing it. The port can be chosen, and written after an address. When a duel is over it can be fought again, once both players have asked to.
- c02ad4b: Six spells of the higher ranks, whose rhythms are not even and have to be learned: Sunder, Stillness, Rime Lance, Restoration, Aegis and Cataclysm. The second half of the campaign teaches them. The practice range writes a spell's rhythm as the ticks from each stroke to the next. No two spells have the same rhythm.
- c18a383: Cadence. When a cast is over its beat goes on, and a cast that begins on a beat of it, at the same tempo, follows the one before. Each cast in a row that does is 5% stronger than the last, up to 20%. A fizzle, a cast given up and a cast broken end it. The instructors keep a cadence too.
- 2ed9325: The campaign menu, the list of recordings and the versus menu have the main menu's tones: each button a tone of its own, going down the buttons, and brighter as the cursor comes to it. A button that cannot be pushed is silent. The options menu has them too, a tone a row, and an entry of a list sounds as the button it is the choice for: a duel as Duel, a recording as Watch, a host nearby as Join.
- 9d0de24: The opponents speak. Each greets you before the duel, remarks on it as it goes, and has the last word when it is over. The campaign tells what happens before each duel and after it, won or lost, and has an epilogue. The card over the arena can be read: it no longer lets the runes under it show through, and it stays in the middle of the screen however much is on it.
- d41b747: The keys that choose a spell can be changed in the options, on a page of their own beside the keys of the runes, and a spell can be put on a button of the mouse: the middle one, the wheel, or one of the two on the side. A key that the other page has is refused, and the options say what has it. The slots of the spell bar, and the card on which the spells to bring are chosen, show the key or button of each.
- 9f1d3b4: A recording now notes the rules of the spells that were brought, and the list of recordings says which of them have changed since the duel was fought, as the replay does while it plays. A recording from before says that it is not known. The guest's copy of a versus duel keeps the rules of the spells as the host had them, and says which of them the guest's game has differently.
- eae364a: The guest of a versus duel now keeps a recording of it as well. The host sends it what it writes down as the duel goes, and it plays out as the host's does. Replays says which side of a versus duel you were on. Players on the old version can still duel players on the new one; a guest whose host has the old version has no recording of the duel.
- 7453de5: Replays. Every duel you finish is recorded, against an NPC or as the host of a duel against another player, and the last thirty are kept. Replays in the main menu lists them. A recording can be paused, slowed to a quarter of its speed, hurried to four times it, and begun again.
- 89602a4: Loadouts. Six spells can be brought to a duel, and which six is chosen before it: in the campaign from the spells you have learned, and in versus from every spell there is. Each player in versus is told what the other brings. The practice range has more spells than number keys, and the last slot of its bar turns the page.
- 8d25bc6: The game can be played on the whole screen: turn on **Full screen** under **Window** in the options.
- 49cbf5c: The keys can be chosen in the options: the seven runes, hearing the spell and giving up a cast. A key that is in use changes places with the one it replaces. The runes can be had in seven colours that can be told apart by an eye that does not see red, or green, or blue. As they were painted, two of them are all but one colour to an eye that does not see red.

### Patch Changes

- 82fb1d4: A recording made in another version of the game now says so in the list of recordings, since it plays out by the rules of the version you have now.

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
