# Magiteknician

A rhythm game about casting spells, set in the world of *Another Sorcerer's Root*.

You cast a spell by striking its runes in order, in rhythm. The rhythm is fixed; the tempo is yours. Cast as fast or as slowly as you like, and the closer you keep to the spell's rhythm at the tempo you chose, the stronger the spell. You duel other casters in real time, so finishing a spell sooner is its own reward, and a clean slow cast can still lose to a rough fast one.

Built with Godot 4.7 and GDScript.

![A duel against Rizzle Dram, part-way through a Fire Bolt](docs/images/duel.png)

## Playing

| | |
| :- | :- |
| **Strike a rune** | Hold the cursor over it and press the key for that rune |
| δ Development | `A` |
| θ Refraction | `S` |
| κ Persistence | `D` |
| λ Decay | `Q` |
| ρ Flow | `W` |
| φ Equivalence | `E` |
| σ Variability | `X` |
| **Choose a spell** | `1` to `9`, or click its slot. A duel's six spells are on `1` to `6`; in the practice range `9` turns the page |
| **Hear the spell** | `Space` |
| **Give up a cast** | `Esc` or the right mouse button |

Those are the keys the game comes with. Any of them can be changed in the options, and a spell can be put on a button of the mouse. Keys are known by where they are on the keyboard and not by what is printed on them, so the runes are under the same fingers on any layout.

**Keys** in the options has two pages: the runes, with hearing the spell and giving up a cast, and the nine slots of the spell bar. Press the button beside one and then the key it is to be. A spell can be given a button of the mouse in the same way: the middle one, the wheel turned any way, or one of the two on the side. The left button is what everything is clicked with, and a click leaves the key as it was; the right one gives up a cast. A key in use on the same page changes places with the one it replaces. A key from the other page is refused, and the options say what has it, so nothing is left without a key and no rune ends up on the mouse. The slots of the spell bar, and the card on which the spells to bring are chosen, show the key or button of each. A button of the mouse chooses a spell wherever the cursor is, the slots of the spell bar included, except over another button or a panel, which keep the click for themselves.

Every button has the main menu's tones: every menu, the card on which the spells to bring are chosen, the card over a duel, the buttons under a recording and the question asked before starting over. An entry of a list sounds as the button it is the choice for: a duel of the campaign as Duel, a recording as Watch, a host nearby as Join. The spell bar has them too, in the practice range as in a duel. Choosing another spell, with a click or its key or button, plays the highest tone, as the spells do on the card on which they are chosen, and turning the page plays the one under it. They are heard at the volume of the menus, not of the runes. Nothing sounds as the cursor comes to a slot, when the bar chooses a spell by itself as a duel or the practice range opens, or when a press changes nothing, such as choosing the spell that is already chosen. A tone heard while casting is always a choice you made, and never a rune.

A spell is laid out as ghosts of its runes, joined in order by flow lines. The rune to strike next is ringed. Each pip on a flow line is a tick of rest: no pip means the next rune falls on the next tick, one pip means wait a tick.

Your first two strokes set the tempo. From the third, a ring closes on the next rune and meets its edge when the rune falls due *at the tempo you set*. Strike each rune as its ring closes and the cast is perfect, however fast or slow the first gap was.

Once a cast has begun, pressing a rune's key anywhere but on the rune that is next is a stray, and strays weaken the cast. Before its first rune is struck, such a key does nothing.

When a cast is over its beat goes on: the ring on the first rune of the next spell closes once a beat. Begin the next cast as the ring closes, at the tempo of the last, and it is **in cadence**, and stronger for it. See *Cadence* below.

A rune is known by its letter and by its colour. As they were painted, two of the runes are green and two are blue, and to an eye that does not see red the green of ρ and the yellow of σ are all but one colour. **Colours** in the options has seven that can be told apart by any eye.

While there is a rune to strike, the cursor is a ring that aims with its centre. It draws in when you strike, and trails ink in the colour of the rune that is next. The brush the game began with can be had back in the options, which is also where the game is made louder or quieter, as a whole or the runes, the spells and the menus each by themselves, and put on the whole screen. **Difficulty** there makes the timing of a cast more or less forgiving: see *Difficulty* under *How a cast is judged*.

The options and the campaign's progress are kept in the game's user folder, as `settings.json` and `save.json`, and so is the best drill of each spell in the practice range, as `drill_bests.json` (see *Drills*). Each is JSON, and can be mended in a text editor. Each is written whole or not at all, so a game that stops while it writes one leaves the last one as it was, or, where the last one had already been removed to make way, the new one beside it as `settings.json.writing` or `save.json.writing`, which is taken up the next time it is read. One that cannot be read is put aside beside it, as `settings.json.unreadable` or `save.json.unreadable`, rather than written over, and the game goes on as if there were none. Something in `save.json` that is not what belongs there, such as a word where a number belongs, is read as if it were not there, and a best win is read as no better than 100% quality and no faster than 0 seconds. If a campaign win cannot be saved, the duel's verdict says so. The progress is kept while the game is open and saved again with the next win or choice of spells.

### Modes

- **New Game / Continue**: the campaign. Nine duels, from the academy's training sphere to the Arch-Magus. You start with three spells and learn the rest by winning.
- **Practice**: cast any spell with nothing at stake, see how each stroke was judged, and watch the spell land on a training sphere. There are more spells than number keys, so the last slot turns the page. **Drill** casts one spell ten times over and keeps score, to learn it before a duel.
- **Versus**: duel another player. One of you hosts, and the other joins: from the list of hosts nearby, or by address.
- **Replays**: watch a duel again. Every duel you finish is recorded, and the last thirty are kept, along with every one you star. A recording can be renamed, exported or deleted there.

### The end of a duel

When a duel is over, a card says who won, how long the duel lasted and how much health was left, and beside it a table says what each side did:

| | |
| :- | :- |
| **Casts finished** | Every cast that was finished, and how many of them fizzled. A cast given up or broken was not finished |
| **Mean quality** | Of the casts finished, the fizzles among them |
| **Flawless** | The casts graded S |
| **Damage dealt** | What got through the foe's ward |
| **Warded** | What the side's own ward soaked up, and what it turned back |
| **Healed** | Health that came back, by mending or by making a ward health |
| **Casts broken** | The foe's casts that were broken part-way |
| **Longest cadence** | The most casts in a row that were in cadence |

Under it, **Duel again** fights the same foe again, or **Continue** after a campaign duel that was won, **Rematch** asks the other player to fight again, **Watch again** plays a recording from its beginning, and **Leave** goes back to where you came from.

When neither side finished a cast, the table says so. In versus both players see the same figures: the host counts its own duel, and the guest counts what the host says each cast did. A guest whose host is from before the host said that has no table. A versus duel that the other player leaves part-way says how long it had lasted and how it stood when they left, and the end of a recording that stops before either side has won shows how it stood too.

### Versus

| | |
| :- | :- |
| **Hosting** | **Host a duel** waits for a challenger on the port beside it, and calls out to the network that it is there |
| **Opening the port on the router** | Tick **Ask my router to open the port** before hosting, and hosting asks the router to send the port on to this machine. The choice is kept for next time. See *Playing over the internet* |
| **Joining a host nearby** | A host on the same network is listed under **Hosting nearby** within a second or two. Press it |
| **Joining a host further off** | Write the host's address or name and press **Join**, or `Enter`. A port can be written after it, as `192.168.1.20:24700`. The last address written is kept for next time |
| **Fighting again** | When the duel is over, **Rematch** asks to. It is fought again when both have asked |

A host further off has to be reachable: on most home networks that means the host's router sends the port on to the host's machine. The game uses one port for the duel, 24653 unless another is chosen, and one for calling out, 24654, which goes no further than the network the host is on and cannot be hosted on. While a host waits, the menu says which port has to be sent on, or, if the router was asked to open it, what the router said.

#### Playing over the internet

A host on the same network is listed by itself. One further off is joined by address, and the guest's game has to be able to reach the host's. There are three ways to make it reachable.

**Let the game ask the router.** Tick **Ask my router to open the port**, under **Host a duel**, before hosting. It is off until you turn it on, and the choice is kept. Hosting then asks the router, by UPnP, to send the duel's UDP port on to your machine. That takes a second or two, and the menu can be used meanwhile. Once the router has, the menu shows the address a challenger on another network joins at, such as `203.0.113.7:24653`, with **Copy** beside it. That address is your router's on the internet, and anyone who can see the screen can see it: if you stream, hide the menu or forward the port by hand instead.

- The port is closed again on the router when hosting ends: on **Back**, when a challenger is turned away, when the duel is left, and when the game is closed. If hosting ends while the router is still being asked, the port is closed as soon as the router has opened it.
- Not every router will. When no router answers (UPnP is turned off in it, or there is none that has it), when it refuses, or when it already sends the port to another machine, the menu says so, and the port can still be forwarded by hand as below.
- A router that is itself behind another, or behind a provider that shares one address among many (carrier-grade NAT), can open the port and still not be reached. The menu says so when the address the router gives is not one the internet can reach.
- If the game crashes, or the router does not answer when it is asked to close the port, the port is not closed: the router goes on sending it on until it is removed in the router's settings, where it is listed as *Magiteknician duel*, or the router restarts.

**Forward the port.** The host's router is told to send the duel's port on to the host's machine.

1. Find the host machine's address on the home network: `ipconfig` on Windows, `ip addr` on Linux, *System Settings > Network* on a Mac. It is usually like `192.168.1.20`.
2. In the router's settings, under *Port forwarding* (or *Virtual servers*, or *NAT*), send **UDP** port 24653, or whichever port is beside **Host a duel**, to that address. The duel is UDP and nothing else.
3. Let the game through the host machine's firewall if it asks.
4. Give the guest the address the internet sees the router at. Searching for "what is my IP" on the host's machine shows it.

A router can send a different port from outside on to the port inside. The guest then writes the outside one, as `203.0.113.7:30000`. Any port from 1 to 65535 can be joined.

Some connections have no port of their own to forward, because the provider shares one address among many customers (carrier-grade NAT, common on mobile networks). A VPN gets round that.

**Or share a VPN.** On a VPN such as [Tailscale](https://tailscale.com) or ZeroTier, the two machines are on one private network wherever they are, and nothing has to be forwarded. Both players install it and join the same network, and the guest joins at the address the VPN gives the host's machine (with Tailscale, one beginning `100.`, or the machine's name). Most VPNs do not carry the call a host makes, so a host on one may not be listed under **Hosting nearby**. Join it by address.

What can be written in **Host's address**:

| Written | Joins |
| :- | :- |
| `192.168.1.20` | That machine, at the port beside **Host a duel** |
| `192.168.1.20:24700` | That machine, at port 24700 |
| `duel.example.net`, `hanas-machine:24700` | The machine of that name, which is looked up first. If the name has both an IPv4 and an IPv6 address, the IPv4 one is joined |
| `2001:db8::1` | An address of the long kind (IPv6), at the port beside **Host a duel** |
| `[2001:db8::1]:24700` | An address of the long kind, at port 24700. With a port, it goes in brackets |

When a host cannot be joined, the menu says why: what was written is not an address or not a port, no machine could be found by the name, the host could not be reached, or nobody answered within six seconds. Nobody answering is what a port that has not been forwarded looks like.

Once the two are joined, each game says who its player is. One that has another version of the game, says it in a way this one cannot read, or has none of the spells this one has, is let go, and the menu says which. So is one that says nothing within ten seconds: a host takes one challenger at a time, and something that is not this game would otherwise keep the place taken. A host is then free to host again, and a guest to join another. A player who leaves while the two are on their way to the arena is shown as gone there, and a host whose challenger has left, on the way to the arena or in a duel, takes nobody else until it hosts again. A guest whose arena opens only after the host's countdown has run out, as on a slower machine, joins the duel as it stands. It missed what was sent before, so it keeps no recording of that duel and has no table at its end.

Two players of one name are told apart in the duel, the guest as *Sam II*, and a player who wrote no name goes by *Host* or *Guest*. The menu keeps the name that was written for next time, not the one the duel gave.

### Replays

A duel you finish is recorded, against an NPC or against another player, whether you hosted it or joined it. **Replays** in the main menu lists the recordings, the starred ones first and then the rest, each newest first, and says of a duel against another player which side of it you were on: *Victory against Hana, as the guest*. A recording can be paused, played at a quarter of its speed or at four times it, and begun again. The slider under it goes to any moment of it: click where to go, or drag it and let it go there. **-10 s** and **+10 s** beside it go ten seconds back or on. Going to a moment fights the duel again up to it at once. Nothing cast on the way is heard, the log says what it would say had the duel been watched to there, and what had only just been cast is still shown, as far through as it would be. A recording that is paused stays paused.

**Star** beside **Watch** stars the recording shown. A starred recording is listed before the rest, keeps its star from one session to the next, and is never thrown away to make room for newer ones: the last thirty are kept, and every starred one besides. The star is written into the recording's file, so it goes with the file when the file is copied. **Unstar** takes it away.

**Rename**, **Export** and **Delete** sit above them.

- **Rename** gives the recording a name of your own, of up to sixty characters. It is listed and headed by that name in place of its title, and its title is then said under it. Keep an empty name to give it back its title. Like the star, the name is written into the recording's file and goes with it. Its place in the list does not change, since that is by its age and its star.
- **Export** writes a copy of the file wherever you choose, under the name it is kept by, or the name you gave it. The copy is written whole or not at all, and the next export is offered the same folder.
- **Delete** asks first. Only **Delete** said a second time deletes the file; **Keep it** leaves it be. A deleted recording does not come back: a `.json.writing` left beside it is deleted with it.

A file that cannot be read can be exported or deleted, but not renamed or starred. If a recording's file has gone since the list was opened, renaming or starring it says so and makes no new file, and deleting it just takes it off the list. A read-only file is neither written again nor deleted, and the game says it is read-only. Whenever a name, a star, a copy or a deletion cannot be made, the line above the list says why, and nothing else changes.

A duel that cannot be recorded, because the disk is full or the folder cannot be written to, says so on the card at its end, and why. The guest of a duel against another player is told the same when part of what the host sent did not arrive whole, which means its copy was not kept.

A recording is of what was done, and not of what came of it: the two duelists as they began, and each spell laid out, stroke made and cast given up, with its time. Watching one is fighting the duel again with the same strokes. So it is also the record of how well each stroke was timed, which the duel itself only showed for a moment.

The guest of a duel cannot record it from what it saw. Its strokes reach the host a little after they were made, and the host's reach it a little after, so the duel it watched is not quite the one the host decided. So the host records the duel, and sends the guest each thing it writes down as it writes it. The guest keeps a copy, turned round so that the guest is the player in it, and it plays out as the host's does. A guest whose host has a version of the game from before this has no recording of the duel. A duel that is left before it is over is recorded on neither side, as one against an NPC is not.

A recording keeps the spells that were brought, as they were when the duel was fought: each one's runes, its rhythm, where each rune sits, what it costs and what it does, and its name. It is played with those, so tuning a spell since does not change how the duel goes. Its description, its school and its rank change nothing in a duel, and changing them is no change. When the list is opened each recording is held up against the spells as they are, and of one whose spells have changed it says which, beside the version it was fought in: *Fire Bolt has changed since this duel was fought, and is played as it was then.* A spell the game no longer has is played as it was kept: *Old Bolt is no longer in the game, and is played as it was then.* While a recording plays, the same is said above the buttons under it. The rules of the game itself, how damage, wards, chill and the rest work, are this version's, and only the spells' own numbers are kept.

The guest's copy of a versus duel notes the spells as the host had them, since the duel was decided by the host's. The host sends it the spells themselves too, and the copy is played with them as the host had them, whatever the guest's own game has. Each spell is checked as everything else the host sends is: one that cannot be cast, has a name longer than 32 characters, more than 32 strokes or more than 8 effects, or is not the spell whose rules the host noted, is not kept. A host from before it sent its spells sends only their rules. The copy then keeps each spell its own game has just as the host had it, and one its game has otherwise is played as it is now, and the list says so: *Ward has changed since this duel was fought, and is played as it is now.* A guest from before passes the spells over, and duels as it did. A recording made before spells were kept plays them as they are now, and says the same of any that has changed. One made before spells were even noted still plays, with them as they are now, and the list says that whether its spells have changed is not known. So does one whose notes of its spells are not written properly, which says that instead; starring or renaming it writes those notes back as they were. A recording whose kept spells are not written properly cannot be watched, and says which spell: it is not played with the spell as it is now in its place, which would not be the duel that was fought.

If a recording ends differently from the duel, the card at its end says who won when the duel was fought. A recording that ends before either side has won says so, and does not call it a defeat.

The recordings are files of JSON in `replays` in the game's user folder, and can be copied from one machine to another. Each is written whole or not at all, and never over another: two duels against the same foe begun in the same second are kept as two. A recording is written again when it is starred, unstarred or renamed, whole or not at all as well; one left only as `.json.writing` by a game that stopped as it wrote it is taken up the next time the recordings are listed. A file there that cannot be read is listed last, as *Cannot be read*, and says why: it is damaged, or it was written by a later or an earlier version of the game, which writes recordings otherwise. A later version names itself when the file says which it was. Such a file cannot be watched or starred, and still counts among the thirty, unless a version that could read it starred it. A recording that can be read but not played, because it casts a spell the game no longer has and did not keep it, or because a spell it kept is not written properly, is listed as *Cannot be watched*, and says why.

Something in a recording that is not what belongs there, such as a word where a number belongs, is read as if it were not there, as it is in `save.json`. A file in which that leaves something done without saying what kind of thing it was, when, or on whose circle, or a stroke without saying which rune it was, where on the circle it was made or by what clock, cannot be read. The kind of thing, the circle and the rune are each a whole number: 0.5 says none of them. A recording that leaves either duelist without a name in text, or that gives one of them a health or a chi that is not a number above 0, or chi that comes back at a rate that is not a number of 0 or more, cannot be watched, and says which. A duelist whose health, chi or chi rate is not written at all begins with what any duelist begins with.

### What you bring

You know more spells than you can bring to a duel. **Six** can be brought, and which six is decided before the first stroke. They are under the keys `1` to `6`, in the order you chose them, which are the number keys the hand on the runes can reach. Other keys, or buttons of the mouse, can be chosen for them in the options.

- In the campaign, **Spells** in the campaign menu chooses from what you have learned. A spell you win is brought to the next duel if there is room for it.
- In versus, **Spells** in the versus menu chooses from every spell there is. Each player is told what the other brings before the duel begins, and the host will not let a spell be cast that was not brought.
- Two versions of the game with different spells can still duel. Each says which spells it has, and only the spells both have are brought.

### The practice range

![The practice range after a cast of Lightning](docs/images/practice.png)

The panel on the right shows the cast as a raster: the spell's train above, yours below, rescaled to the tempo you chose. A stroke directly under its tick was on the beat, and one to the right of it was late.

Below the circle, to its left, stands a training sphere of the kind the academy's students spar with first, and a cast that is finished lands on it as it would on a foe in a duel. It crosses as a streak, bursts, and is written and heard as *What a spell looks like* says, and its grade is written beside your circle. So the range shows what a spell does as well as how it goes.

Nothing is at stake all the same. The sphere is made whole before every cast, and takes the hardest blow there is as often as it is given one. You are taken to be half hurt when a cast lands, so that a mending always has something to mend. A ward goes up round your circle and runs down as it would in a duel, and a ward that Exchange gives the sphere takes the blows that follow until it is spent or lapses.

The sphere casts nothing of its own. A Flinch or a Stillness crosses to it and finds nothing to break, and an Echo has nothing to echo.

A cast that fizzles puffs grey where it was cast and goes no further, and a cast that is given up shows nothing at all. The next cast can be begun while the last is still landing, and both land. They are as loud as the options have the spells.

#### Drills

**Drill**, beside **Back**, is for learning one spell before it is wanted in a duel. It drills the spell on the circle: its rhythm is played once, as `Space` plays it, and then it is cast ten times over, laid out again after each cast as always. Above the circle the range keeps count as you go: which cast this is, the score, the streak, and how much of it was on the beat.

| | |
| :- | :- |
| **Score** | Each cast is worth its potency: a flawless cast 100, a cast in cadence more, and a fizzle or a cast given up nothing |
| **Streak** | Casts in a row graded B or better. A worse cast, a fizzle or a cast given up ends it |
| **On the beat** | The share of the strokes judged Perfect or Great. A spell too short to have its rhythm judged counts none |

A drill begins with no beat to follow: its first cast is never in cadence with a cast made before it, so only the drill's own casts earn each other the cadence bonus. A cast given up counts as one of the ten. After the tenth a summary says what the drill came to: the score, the grades, the best streak, how much was on the beat and the mean quality. The button under it drills the spell on the circle again, and **Close** goes back to casting freely. The casts land on the sphere while drilling, as they always do.

**Stop drill** ends a drill early, and so does choosing another spell. Either way a cast part-way through is given up without counting, and the summary says what was done before it, if anything was. Choosing the drilled spell again does not end the drill: it lays the spell out again, and a cast part-way through counts as given up, as `Esc` gives it up. Leaving the range drops the drill.

The range keeps the **best drill** of each spell from one run of the game to the next, so you can tell whether you are getting better at it.

- **What sets a best.** Only a drill that runs all ten casts. One that is stopped, ended by choosing another spell, or dropped by leaving does not.
- **Which drill is better.** The one with the higher score, then the longer best streak, then more of it on the beat.
- **Where it is shown:**
  - with a spell on the circle and no drill under way, the line above the circle shows its best, or says there is none yet;
  - while drilling, the first line ends with the score to beat, or says there is none yet, or none of the spell as it is now;
  - the summary says whether the drill set a new best and what the old one was, or how far short of the best it fell.

Two drills are compared only when their scores mean the same thing:

- **Difficulty.** Easy judges the same strokes more gently than Hard, so a best is kept for each difficulty. A drill is compared only with bests made at the difficulty it is judged at.
- **A changed spell.** A best is kept with the spell's rules, as a recording keeps them: its rhythm, its cost and its effects. If any of these change, the best from before is not compared with the spell as it is now. The range says so, and the next drill run to its end takes its place.

The bests are kept in `drill_bests.json` and written like the options. A file that cannot be read is set aside and the range starts with no bests. If a new best cannot be saved, the summary says so, and it is kept only until you leave the range.

### Spells

| Spell | Runes | Chi | Does |
| :- | :- | :- | :- |
| Spark | ρ σ | 6 | 5 damage |
| Gust | ρ σ | 8 | Wears a ward down by 16, and 3 damage |
| Flinch | ρ σ | 10 | Breaks the cast the foe is part-way through |
| Ward | κ ρ σ | 14 | Soaks up 12 damage for 8 s |
| Fire Bolt | δ ρ λ | 16 | 16 damage |
| Frost Bolt | λ ρ | 16 | 12 damage, and chills for 6 s |
| Mend | δ ρ σ | 20 | Heals 12 |
| Bulwark | κ ρ θ σ | 26 | Soaks up 26 for 10 s and turns 30% of it back |
| Lightning | λ ρ σ | 28 | 32 damage |
| Transmute | κ φ δ | 8 | Makes up to 20 of your ward into health |
| Exchange | κ φ θ | 18 | You and the foe have each other's wards |
| Echo | φ θ ρ σ | 18 | Casts the foe's last spell again, as yours, at 75% |
| Sunder | ρ δ σ | 16 | Wears a ward down by 30, and 8 damage |
| Stillness | λ θ σ κ | 18 | Breaks the foe's cast, and chills for 8 s |
| Rime Lance | λ κ ρ σ | 24 | 22 damage, and chills harder for 8 s |
| Restoration | δ κ σ | 34 | Heals 30 |
| Aegis | κ θ σ ρ | 36 | Soaks up 40 for 12 s and turns half of it back |
| Cataclysm | δ ρ λ σ | 44 | 50 damage |

Those are the amounts for a flawless cast. What a cast delivers is scaled by how well it was cast.

- Chi is paid when a cast begins and is not returned if the cast fizzles, is broken or is given up.
- A ward keeps an interruption out.
- Wards do not stack. A ward is wasted on a stronger one, and so is any share of blows it would have turned back: the ward that is up turns back what it did before.
- While you are chilled, your strokes are judged more strictly. A flawless cast is untouched.
- A duel escalates after its first minute: damage climbs, and wards and mending do not.
- Transmute, Exchange and Echo use φ, Equivalence, which reads a state or rewrites one. Each takes something that is already there and has it be something else, or somebody else's.
- **Exchange** does not mind which caster has which ward. Cast it with the better ward of the two and you are the worse for it.
- **Echo** echoes the last spell of the foe's that took effect. What was the foe's own, a ward or a mending, is your own. An echo of an echo is of nothing, but what an echo echoed counts as what you cast, so two casters can send one spell back and forth.

### What a spell looks like

![A flawless Lightning landing on Rizzle Dram](docs/images/spell.png)

A spell that is aimed at the foe crosses to them as a streak. It sets out from the last rune you struck and is banded in the colours of the spell's runes, so a spell can be told by its streak. How much a spell did is how big it is drawn.

| You see | It means |
| :- | :- |
| A letter beside the caster | The grade of the cast |
| A wider streak | A cast of more potency |
| A burst, and a number | Damage that got through, and how much |
| A gold ring round the burst | The cast was flawless |
| A ring round a circle | A ward. It is as thick as the ward is strong, and runs down clockwise as the ward's time does |
| A second, thin ring outside it | The ward turns blows back |
| An arc flaring on a ward | The ward took a blow on that side |
| A streak that stops at a ward | Nothing got past it |
| A pale streak coming back | What the ward turned back |
| A ring flying to pieces | The ward was used up |
| Motes rising | Health coming back |
| Icicles round the rim of a circle | Its caster is chilled |
| Cracks across a circle | The cast on it was broken |
| A puff of grey | The cast fizzled |

What is shown is heard as it is seen, and a harder blow is louder and lower. The sounds are worked out by the game, from notes of the scale the runes chime in. A recording takes the place of any of them: put a file called `blow`, `ward_blow`, `ward_up`, `ward_break`, `mend`, `chill`, `break` or `fizzle`, as `.ogg`, `.wav` or `.mp3`, in `magiteknician/assets/audio/spells/`.

### Rhythms

The first spells are nearly even: a stroke a tick, with a rest here and there. The spells of the higher ranks are not, and their rhythms have to be learned. The practice range writes a spell's rhythm as the ticks from each stroke to the next, and `Space` plays it.

| Spell | Rhythm | Which is |
| :- | :- | :- |
| Sunder | 1 1 2 1 1 2 | A gallop: short, short, long |
| Stillness | 1 2 1 2 1 | A limp: short, long |
| Rime Lance | 3 3 2 3 | Three, three, two |
| Restoration | 1 1 5 1 1 | Three strokes, a silence, and three more |
| Aegis | 3 3 4 2 2 1 1 | The clave, and three to close |
| Cataclysm | 2 3 2 3 2 1 1 2 | Twos and threes, and a run |

Three against two is the hard part. A spell in threes and twos has no tick that every stroke falls on, so there is nothing to count but the rhythm itself.

No two spells have the same rhythm, so a spell can be told by ear.

## How a cast is judged

A spell's rhythm is written in **unscaled ticks**. "Strike at 0, 1 and 3" says the second gap is twice the first and nothing about how long either is.

1. **Find the tempo.** The least-squares line through (tick, time of stroke) gives the length of one tick at the tempo the caster was evidently casting at.
2. **Measure the deviation.** Each stroke's distance from that line, divided by the length of a tick, is how far off the beat it was, in ticks. It is a ratio, so it reads the same at any speed.
3. **Score each stroke** on a gaussian centred on the beat.
4. **Modify by aim.** Striking a rune off-centre takes a little off. Aim cannot rescue a cast with no rhythm.
5. **Subtract for strays.**

```
quality = rhythm × aim_factor − strays × penalty
```

Quality gives a grade (S, A, B, C, D or Fizzle) and the **potency** the spell takes effect at. Every number involved is in `CastTuning`.

In spike-train terms this is an edit distance in the manner of Victor and Purpura, taken after rescaling time to the caster's own tempo. Moving a spike costs more the further it moved, an extra spike has a fixed cost, and a missing spike costs the whole cast.

Rushing or dragging the *whole* cast is a tempo, not a mistake. Speed is harder only because the same error in milliseconds is a larger share of a shorter beat.

### Difficulty

**Difficulty** in the options decides how forgiving the timing is. On **Easy** every timing window is half as wide again: the gaussian a stroke is scored on, the windows for Perfect, Great, Good and Poor, and the window for beginning a cast in cadence. On **Hard** each is 30% narrower. **Normal** is the game as it was tuned, and the numbers in this README are Normal's. Aim, strays, the grades, potency, the tempo a cadence allows and the longest rest are the same at every difficulty. A chill narrows the windows from wherever the difficulty put them.

It holds in the practice range, which says so under **Back**, and for you in duels against NPCs, the campaign's included, where the card before the duel says so. An NPC is always judged at Normal: how well it casts follows from the hands it is given, and a gentler judge would only make it stronger. In versus both players are judged at Normal whatever their options say, since the host judges both sides. A recording notes the difficulty each side was judged at and is played back at it, and the list of recordings says when yours was not Normal.

### Cadence

A cast is judged on its own. Cadence is what joins one cast to the next.

A cast follows the one before it if it goes on in the same beat:

| | It follows if |
| :- | :- |
| **It begins on a beat** | within 0.15 of a tick of one, at Normal (see *Difficulty*) |
| **At the same tempo** | within a tenth of it |
| **Without too long a rest** | at most 8 beats after the last stroke of the cast before |

Each cast in a row that follows the one before it is 5% stronger than the last, up to 20%. That is on top of what the cast earned by its rhythm, and multiplies it, so a poor cast in cadence is still a poor cast. It makes a blow, a ward and a mending stronger alike.

A fizzle ends the cadence. So does giving up a cast, and having one broken, which is one more use for Flinch. Choosing another spell between casts does not: the beat belongs to the caster and not to the spell. Choosing one part-way through a cast gives that cast up, and ends the cadence as giving it up does.

The beat that is carried forward is the one that was fitted to the cast, and not the time of any one stroke. So a first stroke that is late, in a cast that is otherwise on the beat, is one stroke off.

As spike trains go, the casts are bursts, and this asks whether the bursts are locked to one oscillation or each to its own.

Keeping a cadence is a choice. The beat will not wait while you decide whether to ward, and the blow you have seen coming may land between beats.

That goes for the game's errors as well as the caster's. The game hears of a stroke when it next comes round, and how long that is differs from stroke to stroke, which looks like unsteadiness in the hand. So while there is a rune to strike the game comes round 500 times a second and not once a frame. This is what it is worth to a hand that is off the beat by a fiftieth of a tick, casting Lightning:

| A tick lasts | Graded S, keys read 60 times a second | 144 times | 500 times |
| :- | :- | :- | :- |
| 330 ms | 97% | 99% | 100% |
| 250 ms | 90% | 99% | 100% |
| 150 ms | 59% | 98% | 100% |
| 100 ms | 66% | 91% | 100% |
| 80 ms | 0% | 84% | 100% |

## Running it

Open the project in Godot 4.7 and press play.

### Tests

```sh
GODOT=/path/to/godot tests/run.sh
GODOT=/path/to/godot tests/run.sh --only=casting
```

```powershell
$env:GODOT = 'C:\path\to\godot.exe'
tests\run.ps1
```

There are two parts, and both run headless.

- **The tests** live under `tests/`, in files named `test_*.gd` that extend `TestCase`. Each checks one thing on its own. A script error during a test fails the test, and one while a test script is set up or let go fails the script. They take under half a minute. A test still running after two minutes fails, and the run stops there, so a test that waits for something that never comes is named rather than holding the suite until CI gives up.
- **The play-through** (`tests/play_through.tscn`) starts at the main menu and plays: a new game, a duel won, progress saved, and a visit to every other screen. It follows the game through real changes of scene, which the tests cannot. It takes about as long again, most of it spent waiting for fades. An engine or script error on the way fails it. It stops at the first screen it does not reach, and fails if it has not finished within four minutes.

With `--only`, the play-through is left out.

Before a change is merged, `./scripts/ci.ps1` runs both on your own computer, along with the tests of the release tooling and a build of the game. Nothing is tested on GitHub. The jobs are in `ci.json`. When every job passes, it signs the commit: it adds the line `CI-Passed: <hash>` to the message, where the hash is the id of the commit's tree. A commit that was already pushed gets an empty signed commit on top instead. `./scripts/ci.ps1 -Verify` checks the line. It needs PowerShell 7 and Docker.

### The balance report

The balance report plays duels of the campaign with nobody at the keyboard and says how they went. A change to a spell, an opponent or a number in `CastTuning` can be seen in figures before anyone plays it.

```sh
godot --headless --path . res://scripts/balance/balance_report.tscn
godot --headless --path . res://scripts/balance/balance_report.tscn -- --stage=3 --duels=100
```

```powershell
& $env:GODOT --headless --path . res://scripts/balance/balance_report.tscn -- --stage=3 | Out-Host
```

Run it from the project's folder. On a fresh clone, run the tests once first, or `godot --headless --path . --import`, so that Godot knows the game's classes.

Three challengers are sent against each stage's opponent: a **beginner**, a **practised** player and an **adept**. They are NPCs with a player's health and chi, and hands that are steadier and quicker from one to the next. Each brings the spells a player who has never chosen brings to that stage: the ones they began with, and each spell won after them while there was room. After the stages, **the climb** sets each stage's opponent against the one before it, which says whether each stage is harder than the last.

Each matchup is a row:

| | |
| :- | :- |
| **Won**, **Lost**, **Undecided** | The share of the duels, from the side of the one named first, and how many. A duel nobody has won by `DuelSimulation`'s time limit is undecided |
| **Length** | The mean length of a duel |
| **Escalated** | The share that went on past the first minute, after which blows land harder |
| **Casts** | Casts finished in a duel, the challenger's and then the opponent's |
| **Quality** | The mean quality of those casts, fizzles included |
| **Winner kept** | The share of their health the winner had left. Near 0% is a close duel |

| Option | |
| :- | :- |
| `--duels=N` | Duels for each matchup, from 1 to 1000. 20 if not given |
| `--seed=N` | The seed of the first duel of each matchup, from 0 to 2147483647. Each next duel takes the next seed. 1 if not given |
| `--stage=S` | Only these stages: a number from 1, the id of the stage's opponent (`mary_farwell`), or several joined by commas. `all`, the default, is every stage |
| `--challenger=C` | Only these challengers: `beginner`, `practised` or `adept`, in any case, or several joined by commas. `all`, the default, is every one |
| `--brings=known` | The challengers bring every spell known by the stage, as the campaign's tests have them do, though that can be more than six |
| `--no-climb` | Leave the climb out |
| `--help` | Say what the options are, and play nothing |

The same options give the same report. Every matchup is played with the same seeds, so a stage reports the same alone as among the rest, and what changes after a change to the game is the change and not luck.

The report is printed as each stage is done, and what is being played goes to the error output, so `> report.txt` keeps the report. An option it cannot read is named, and it stops with 2 having played nothing. A campaign that cannot be played stops it with 1.

With the defaults it plays 700 duels, which takes a while: `--stage` and `--duels` make it shorter. It is in `scripts/`, which a build of the game leaves out.

## Releases

The game's version is kept by [Changesets](https://changesets.dev). Versions are `major.minor.patch`.

### When you change the game

Add a changeset to the pull request that makes the change:

```sh
npx changeset
```

It asks how big the change is and what to tell players about it, and writes a small file under `.changeset/`. Commit it with the change. The file can also be written by hand; `.changeset/README.md` shows what goes in it.

| Bump | When | 1.4.2 becomes |
| :- | :- | :- |
| `patch` | A fix. Nothing new. | 1.4.3 |
| `minor` | Something new: a spell, an opponent, a mode. | 1.5.0 |
| `major` | Something that breaks what came before: old saves no longer load, or the two versions can no longer duel each other. | 2.0.0 |

A change players would never notice, to the tests or to this file, needs no changeset. Every pull request gets a comment saying whether it has one.

### When you want to release

1. While changesets are waiting on `main`, a pull request called **Release: promote the changes that are waiting** is kept open and up to date. It raises the version by the biggest bump among the changesets, in `package.json` and in `project.godot`, writes `CHANGELOG.md`, and removes the changesets.
2. **Merge it.** That is the release.
3. The version is tagged (`v0.1.0`) and a GitHub release is written from the changelog.
4. The game is built for Windows, Linux and macOS from that tag, each build is run to see that it is whole, and all three are attached to the release. This takes a few minutes, so the release is there a little before its downloads are.

Nothing is released until that pull request is merged, so changes can gather on `main` for as long as you like.

The main menu shows the version in its corner.

### Setting it up

Two things, once:

- **The tooling needs Node 22.11 or later.** `nvm use 24` if you have it, then `npm install`.
- **GitHub has to be allowed to open the pull request.** In the repository's settings, under *Actions > General > Workflow permissions*, tick *Allow GitHub Actions to create and approve pull requests*.

### What to know

- **GitHub does not run workflows on a pull request that a workflow opened.** The release pull request will show no checks. Check out its branch and run `./scripts/ci.ps1` before merging it.
- **The version is in two files and Changesets only knows about one.** `scripts/release/sync_version.mjs` copies it from `package.json` to `project.godot`. If you ever raise the version by hand, run it. A test fails while the two differ, and nothing will be tagged.
- **If a release is missing its downloads**, because the build failed or was made before there were builds, run the **Build** workflow by hand from the Actions tab and give it the release's tag. It builds from that tag and attaches what it builds, replacing anything already there.

### Builds

| Platform | Download | Holds |
| :- | :- | :- |
| Windows, 64-bit | `Magiteknician-v0.1.0-windows-x86_64.zip` | `Magiteknician.exe` |
| macOS 13 or later, Apple silicon | `Magiteknician-v0.1.0-macos-universal.zip` | `Magiteknician.app` |

Each is one file with the whole game inside it, or on a Mac one app. There is nothing to install.

The Mac build is universal, so it also holds a build for Intel Macs (macOS 11 or later). Only the Apple silicon one is run before a release.

The CI builds the game for every platform and runs the Linux build. The Windows and macOS builds are run on GitHub when a release is made. To try a build without releasing it, run the **Build** workflow by hand from the Actions tab without a tag: the builds are kept for a week under *Artifacts* on the run's page.

To build on your own machine, with the export templates for your version of Godot installed:

```sh
GODOT=/path/to/godot scripts/release/export.sh
```

The builds are written to `build/`, which git ignores.

**A build can be asked whether it is whole:**

```sh
Magiteknician.exe --headless -- --self-check
Magiteknician.app/Contents/MacOS/Magiteknician --headless -- --self-check
```

It looks for every spell, opponent and scene the game needs, says what it could not find, and exits with 0 or 1. The tests cannot answer this, because they are left out of a build, and a build finds its files differently from the editor.

**The builds are not signed.** Windows will say the publisher is unknown the first time the game is run, and offer *More info > Run anyway*.

On a Mac the game is signed ad hoc, which lets it run but does not say who made it, so macOS will refuse to open it the first time. Try to open it, then go to *System Settings > Privacy & Security*, find the game named near the bottom, and choose *Open Anyway*. Or, in Terminal:

```sh
xattr -dr com.apple.quarantine Magiteknician.app
```

To be rid of this the game would have to be signed and notarized, which needs a paid Apple Developer account.

## How the code is laid out

```
magiteknician/
  engine/
    input/        KeyBindings, by which the keys and buttons are chosen
    components/   Rune, and the trains: ExpectedTrain (the ghosts to follow)
                  and ActualTrain (the marks where strokes landed)
    casting/      RhythmFit, CastScorer, CastResult, CastTuning, SpellCircle;
                  Cadence, which joins one cast to the next;
                  StrokePace, which says how often the keys are read
    cursor/       CursorArt, which draws the cursors; GameCursor, which shows
                  them; InkTrail
    replay/       DuelRecording, DuelRecorder, GuestRecorder, ReplayPlayer
    show/         SpellShow, which shows a spell landing; SpellMark;
                  SpellVoice, which sounds it; SpellSounds
    spells/       Spell, RuneStroke, SpellEffect, Spellbook, SpellLibrary,
                  Loadout
    combat/       Duelist, Duel, SpellResolver, Opponent, and the casters:
                  Caster, NpcCaster, NpcBrain, CasterProfile, CastPlan;
                  DuelStats, which counts what each side did
    campaign/     Campaign, CampaignStage, SaveGame
    net/          DuelProtocol, NetLink, StrokeSender, RemoteCaster,
                  DuelHost, DuelGuest, DuelMirror; HostBeacon and
                  HostFinder, by which a host nearby is found;
                  HostAddress, which reads where one further off is;
                  RouterPort and UpnpRouter, by which the host's router
                  is asked to open the port
  hud/            The duel's HUD and its parts
  levels/         The practice range; PracticeTarget, the training sphere
                  in it; PracticeDrill, which keeps the score of a drill;
                  DrillBests, which keeps the best drill of each spell;
                  the duel arena, the versus arena, the replay arena
  menus/          The main, campaign, versus, replays and options menus
  spells/         One .tres for each spell
  opponents/      One .tres for each opponent
  campaigns/      One .tres for each campaign
  session.gd      What one scene tells the next, and the player's progress
  settings.gd     What the player has chosen in the options
  kept_file.gd    KeptFile, by which the options, the save, the best drills and the
                  recordings are written whole or not at all
  self_check.gd   Lets a build be asked whether it is whole
tests/
scripts/balance/  The balance report, which plays the campaign's duels
scripts/release/  Copies the version into project.godot; tags a release;
                  builds the game
.changeset/       The changes waiting to be released
package.json      Where Changesets keeps the version
export_presets.cfg  What a build of the game is made of
```

Five ideas hold it together.

**Every stroke goes through `SpellCircle.strike()`.** The keyboard, an NPC, a test and a player on another machine all make strokes the same way and are judged by the same code.

**Spells, opponents and campaigns are data.** Each is a resource in a file. Nothing about a particular spell is written in code.

**The cursor belongs to the operating system.** The game draws the picture and the system moves it, so the cursor is where the hand is and never a frame behind. What the game draws for itself, the ink trail and the splash of a stroke, is decoration that nobody aims with.

**What is shown changes nothing.** The same goes for what is said: `DuelBanter` listens to a duel and has no say in it. `SpellShow` is told what a cast did and draws it. It has no say in what happens, so a duel comes out the same with it as without it, and the rules can still be played out with nothing on the screen.

**The rules have no nodes behind them.** `Duelist`, `CastScorer` and `SpellResolver` are plain objects and pure functions. Time passes only when `advance()` is called, so a whole duel can be played out in a test, or simulated thirty times to try the balance of an opponent. It is also why a duel can be recorded as its strokes and nothing else: the same strokes at the same times give the same duel.

### Adding a spell

In the editor:

1. Add a node with the `ExpectedTrain` script to a scene. Its origin is the centre of the spell circle.
2. Add runes under it (`engine/components/runes/*.tscn`), place them, and set each one's **Unscaled Ticks**. The first is on tick 0 and each later one on a later tick. A rune whose ticks are not set is not part of the spell; the train shows a warning until every rune has them.
3. Set **Spell Path** to `res://magiteknician/spells/<id>.tres` and press **Save runes to spell file**.
4. Open the new `.tres` and give it a name, a description, a school, a rank, a chi cost and its effects.

The spell is now in the library and shows up in the practice range. To put it in the campaign, add its id to a stage's rewards or to an opponent's spells.

A spell wants at least three strokes. Any two points fit a line, so a spell of two strokes cannot be off the beat.

### Giving an opponent a voice

An opponent's file has four things they say, under **Voice**:

| | Said |
| :- | :- |
| **Greeting** | On the card before the duel |
| **On Winning**, **On Losing** | On the card after it, before anything else |
| **Remarks** | In the course of the duel, by the moment |

The moments an opponent can remark on are `began`, `hurt`, `winning`, `ward_broken`, `cast_broken`, `struck_hard`, `flawless`, `in_cadence` and `escalated`. `DuelBanter` says what each is. An opponent with nothing to say of a moment says nothing, each thing is said once in a duel, and an opponent draws breath for six seconds between one remark and the next.

A stage of the campaign has a **Prologue**, which is told before the duel, and a **Victory Text** and a **Defeat Text**, one of which is told after it. The campaign has an **Epilogue**.

In what anybody says, a member of the Lucky 8 goes by their number name, written out: Five, and never 5. A test holds the campaign to it.

### Adding an opponent

Duplicate a file in `magiteknician/opponents/` and change it. What makes an opponent hard is mostly two numbers in its profile: **Timing Error**, the jitter of its strokes around the beat in ticks, and **Usec Per Tick**, its tempo. An opponent is never told how well to cast. It is given hands, and how well it casts follows.

**Cadence** is the chance that they go on in the beat of their last cast. The students do not, and the Arch-Magus nearly always does. An opponent who thinks for longer than eight of their own beats cannot, whatever it says.

| Timing error | Fire Bolt most often comes out | Mean potency |
| :- | :- | :- |
| 0.02 | S (85% of casts) | 97% |
| 0.06 | A (58%) | 91% |
| 0.10 | B (42%) | 82% |
| 0.16 | C (40%) | 67% |

`DuelSimulation` plays duels between two opponents with nobody at the keyboard. Use it to see how a new opponent fares before anyone has to play them.

![The campaign menu](docs/images/campaign.png)

## The world

The runes, the spells and the people are from *Another Sorcerer's Root*. The campaign is the sparring match of its fifth chapter, seen from the visitors' side: every few years the rune crafters of Ännerung Academy send a delegation to spar with the mages of Gratiswiesel, and they have never won.

The instructors are as their character notes have them: Derek is hard to pin down, Mint is tougher than what bends is taken to be, Morel is in no hurry, Rizzy casts small and hits hard, Mary is always calm, and Five would like you to learn something. **What they say is not from the notes.** The notes have no dialogue for any of them but Five, so every line in the game is a guess at a voice, and is there to be changed.

| Rune | Name | In a spell it |
| :- | :- | :- |
| ρ | Flow | pushes, throws, gives a direction |
| δ | Development | builds up, combines |
| λ | Decay | breaks down, chills |
| θ | Refraction | turns aside, bends light |
| κ | Persistence | makes an effect last |
| σ | Variability | evaluates a gaussian, centred on intention |
| φ | Equivalence | reads or rewrites a state |

## What is not done

- The best drill of a spell is kept apart for each difficulty and is set aside when the spell changes, but not when the game's own judging numbers in `CastTuning` change. A best from before such a change is still compared with drills judged by the new numbers.

- The numbers have been tuned by simulation and not yet by people.
- The keys are read 500 times a second while there is a rune to strike, so a stroke is timed to within 2 ms. The engine does not say when a key was struck, so this is done by coming round more often, which works the machine harder. It can be turned off in the options.
- The sounds of a spell landing were worked out and measured, and have not been listened to by whoever made them.
- Hosts are found on the network the player is on, and no further. There is no list of hosts on the internet. The game can ask a host's router to open the port, when the host chooses it, but a router that will not, or one behind another, still needs the port forwarded by hand or a VPN shared. Asking a real router cannot be tried in CI: the tests use a router that stands in for one.
- A recording keeps its spells, but is played by the rules of the game as they are now: a change to how damage, wards or chill work changes how an older duel goes. There is no way to watch a recording with the spells as they are now in place of those it kept.
