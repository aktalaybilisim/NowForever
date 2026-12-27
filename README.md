<p align="center"><img src="media/NowForever_logo-400.png" width="320" alt="Now Forever"></p>

# Now Forever

Version 0.1.0 (not released)

What did I earn this session? A small window for the open world of **WoW Forever** (1.60) and **Classic Era** (1.15).

- **Time, XP, money** in one row. Point at them for XP per hour, the time to the next level, gold per hour, and where it came
  from: looted, from quests, the vendor value of the loot. Repairs and purchases are listed apart and never lower the earnings.
- **Rares killed**, as round portraits. The tooltip has the name, the place, the time and what dropped.
- **Gathered**: herbs, ore and stone, leather, fish, cloth and reagents, as icons with a count.
- **Wanted**: a player of the other faction who attacks you goes on a list, with class, race, level, place, time and how often.
  A new session does not empty it; each entry can be removed by hand.
- **Warnings**: when a player of the other faction takes you as the target, and when one hides near you (Stealth, Prowl,
  Vanish, Shadowmeld, invisibility potions). On the screen, in the chat and with a sound; each can be switched off.
- **Quests** finished, with the XP and money they gave.
- **Sessions**: the round arrow starts a new one at any time. `/reload` changes nothing, and after a break of more than half an
  hour a new one starts by itself (a setting). The last 50 of each character are kept in a list.
- In a dungeon it hides when **Dungeon Book Forever** is there, which has a window of its own; it goes on counting.

The window folds to its top row, or shrinks to a round clock that a click opens again. It can hide in combat (a setting, off at
first). It is moved, sized and told when to show in the game's Edit Mode. English and Turkish; it follows the game's language.

| Command | |
| --- | --- |
| `/now` | open / close the window (also the minimap button) |
| `/now sessions` | older sessions (also a right click on the minimap button) |
| `/now wanted` | who attacked you |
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
on), or the enemy as your target, focus or under your mouse. A hidden enemy is heard in the combat log on **Classic Era**, seen
or not, as far as the combat log reaches. On **WoW Forever** only one you can already make out is caught, by the buff on it: a
rogue you cannot see at all stays unseen for the addon too. No warnings in battlegrounds and sanctuaries, or while you are dead.

## Tests

`cd tools/test; npm install; npm test`: a syntax check, the rules, and a run in a fake game on both clients. They check the
logic, not the look.

## Credits

[LibEditMode](https://github.com/p3lim-wow/LibEditMode) by Adrian L Lange, shipped unmodified with its license. Everything drawn
in the game is the game's own art; the logo is ours. World of Warcraft belongs to Blizzard Entertainment.
