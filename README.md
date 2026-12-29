<p align="center"><img src="media/NowForever_logo-400.png" width="320" alt="Now Forever"></p>

# Now Forever

Version 0.1.0

What did I earn this session? A small window for the open world of **WoW Forever** (1.60) and **Classic Era** (1.15).

<p align="center"><img src="media/shot_hud.png" alt="The window: time, XP and money of this session"></p>

- **Time, XP, money** in one row. Point at them for XP per hour, the time to the next level, gold per hour, and where it came
  from: looted, from quests, from trades (a tip, a sale by hand), the vendor value of the loot. Repairs and purchases are
  listed apart and never lower the earnings.
- **Rares killed**, as round portraits. The tooltip has the name, the place, the time and what dropped. A rare that comes
  into view is announced, with the sound of an alarm clock.
- **Gathered**: herbs, ore and stone, leather, fish, cloth and reagents, as icons with a count. The row above them hides
  the list with a click, and its small button empties the list alone: time, XP and money go on counting, and the session's
  record keeps everything.
- **Wanted**: a player of the other faction who attacks you goes on a list, with class, race, level, place, time and how often.
  A new session does not empty it; each entry can be removed by hand. Your target can be added by hand too, and a click on a
  row writes a note for it.
- **What happened**: after every fight that hurt you, who hit you and for how much. After a death, the last ten blows before
  it, written as the game's own Death Recap writes them: the damage in red, the spell's icon, the spell and who cast it, the
  one that killed you first. One fight is shown at a time, the latest first; the arrows step through the last 30 fights of
  the character.
- **Warnings**: when a player of the other faction takes you as the target, when that player starts casting a spell (with
  the spell's name), when one hides near you (Stealth, Prowl, Vanish, Shadowmeld, invisibility potions), and when somebody on
  the Wanted list is seen near you. On the screen, in the chat and with a sound; each can be switched off.
- **Quests** finished, with the XP and money they gave.
- **Sessions**: the round arrow starts a new one at any time. `/reload` changes nothing, and after a break of more than half an
  hour a new one starts by itself (a setting). The last 50 of each character are kept in a list; each shows its time, XP and
  money with what came per hour, the rares it killed and what it gathered.
- In a dungeon it hides when **Dungeon Book Forever** is there, which has a window of its own; it goes on counting.

<p align="center"><img src="media/shot_xp.png" alt="Pointing at XP: where it came from, per hour, and the time to the next level"></p>

<p align="center"><img src="media/shot_sessions.png" alt="Sessions: this one and the older ones, with what each earned and gathered"></p>

<p align="center"><img src="media/shot_wanted.png" alt="Wanted: the players who attacked you (their names are blurred here)"></p>

<p align="center"><img src="media/shot_recap.png" alt="What happened, after a death: the last ten blows, the one that killed you first (the casters' names are blurred here)"></p>

The window folds to its top row, or shrinks to a round clock that a click opens again. It can hide in combat (a setting, off at
first). It is moved, sized and told when to show in the game's Edit Mode. English and Turkish; it follows the game's language.

<p align="center"><img src="media/shot_settings.png" alt="Settings"></p>

| Command | |
| --- | --- |
| `/now` | open / close the window (also the minimap button) |
| `/now sessions` | older sessions (also a right click on the minimap button) |
| `/now wanted` | who attacked you |
| `/now wanted add` | put your target on that list |
| `/now recap` | what happened: the last fights and deaths |
| `/now new` | start a new session |
| `/now settings` | settings |
| `/now minimap` | show / hide the minimap button (Shift + left click hides it) |
| `/now place` | put the window back in its first place |
| `/now lang en`, `tr`, `auto` | language |
| `/now rare` | print what the game says about your target, for a bug report |

## What it cannot know

WoW Forever does not let addons read the combat log. A rare is recognised while it is your target, under your mouse or has a
nameplate, and its kill by the game's own kill message, its death in front of you, or its corpse being looted. One that is none
of these is missed. The drops are read from the loot window, so a rare you did not loot shows none.

Attackers, for the same reason, are known in two ways. On **WoW Forever** the game's own damage meter says after the fight whose
damage you took, and the death recap who killed you. An attack that did no damage (a sap, a miss) is not seen. With the damage
meter off (Options > Advanced Options > Damage Meter) an enemy who was fighting and had you as the target while you were being hit
is listed as "not certain". On **Classic Era** the combat log is read: every blow, miss and curse on you or your pet, but not one by
an enemy's pet alone. Being near you or only targeting you never lists anybody. Somebody you attacked first and who hits back is
listed too, and nobody is in a battleground. Duels with your own faction are left out.

The warnings see what you could see yourself. "Targets you" needs the enemy's nameplate on the screen (turn enemy nameplates
on), or the enemy as your target, focus or under your mouse. A spell is announced the same way, as the cast starts: "targets
you, casting Fireball". What is known is the caster's target, not the spell's, so an enemy who has you as the target and
heals themself is announced too, and a spell without a cast time gives no warning. **Classic Era** tells addons the
spell. **WoW Forever** lets them show another player's spell but not read it: there the name is on a line of the addon's
own, right under the game's warnings and looking like them, while the chat says "casting a spell". A fight is one piece of
news: the next spells of the same player are not announced until 20 seconds have passed without one. A hidden enemy is heard
in the combat log on **Classic Era**, seen or not, as far as the combat log reaches. On **WoW Forever** only one you can
already make out is caught, by the buff on it: a rogue you cannot see at all stays unseen for the addon too. No warnings in battlegrounds and sanctuaries, or while you are dead.
Somebody on the Wanted list is noticed the same way, and on Classic Era also by whatever they do within the combat log's reach.
A rare is announced when the game shows it to you: as your target, under your mouse or by its nameplate, so with nameplates
off it is found late.

"What happened" is read blow by blow from the combat log on **Classic Era**. On **WoW Forever** the game's damage meter gives
the fight's sums once it is over, and the game's death recap the last blows: as many as the game kept, ten at most. With the
damage meter off only deaths are listed there, and their sum is that of the last blows.

## Tests

`cd tools/test; npm install; npm test`: a syntax check, the rules, and a run in a fake game on both clients. They check the
logic, not the look.

## Credits

[LibEditMode](https://github.com/p3lim-wow/LibEditMode) by Adrian L Lange, shipped unmodified with its license. Everything drawn
in the game is the game's own art; the logo is ours. World of Warcraft belongs to Blizzard Entertainment.
