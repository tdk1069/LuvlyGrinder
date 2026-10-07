# LuvlyGrinder v0.5

A simple low-level grinding bot for Ashita v4. It scans nearby monsters, pulls the ones you pick, melees them to death, rests, and repeats.

## Install

1. Put the `LuvlyGrinder` folder in `Ashita\addons\` so you have:
   `Ashita\addons\LuvlyGrinder\LuvlyGrinder.lua`
2. In game: `/addon load LuvlyGrinder`
   (Add that line to your Ashita script if you want it to load automatically.)

## Use

1. Type `/lg` to show or hide the window.
2. Stand near the monsters you want to grind.
3. In section 1, tick the names you want to hunt.
4. In section 2, choose your **Pull method**. It starts on Melee, which works for any class.
5. Check the other sections if you like, then tick **Enabled**.

To stop, untick **Enabled**.

## Commands

| Command | What it does |
|---|---|
| `/lg` | Show or hide the window |
| `/lg start` | Turn the bot on |
| `/lg stop` | Turn the bot off |
| `/lg anchor` | Set the home-spot anchor at your position |
| `/lg calibrate` | Re-detect how the bot walks back to the anchor |

## What the bot does

Scan, then run to pull range (or straight up to the monster in Melee mode), stop, pull, melee until dead, rest if low, and repeat.

- It ignores monsters claimed by anyone outside your party.
- If someone steals your target mid-fight, it drops it and moves on.
- Monsters already attacking you or your party are fought first.

## Settings

All settings save automatically for each character. Enabled does not save (the bot always starts off).

- **Scan radius**: how far away to look for monsters.
- **Pull range**: distance to stop and cast the pull.
- **Pull method**: how to start a fight.
  - *Spell / ability*: cast from range. Set the **Pull command**, for example `/ma "Stone" <t>`.
  - *Ranged attack*: pulls with `/ra`.
  - *Melee (run up)*: no pull, it just runs up and attacks. Works for any class.
- **Pull from**: how far away to stop for a spell or ranged pull.
- **Rest below HP%**: don't start a new fight below this.
- **Rest until HP%**: stop resting at this.
- **Also rest on MP**: the same idea for MP.
- **Use weapon skill**: set the WS command, the TP to fire at, and a minimum mob HP% so it doesn't waste TP on a nearly dead mob.
- **Home spot (anchor)**: stand where you want to hunt, tick the option and press **Set anchor here**. After each kill the bot runs back to that spot (roughly, within about 5 yalms) and then hunts only the monsters inside your radius around it. It won't run past a monster that's on the way home. It hunts that one first.

## Tips

- Start with a pull range a little under your spell's range, because the bot checks distance four times a second.
- Don't touch the movement keys while it runs, as manual movement cancels auto-run.
- The first time it heads home, it tries a few ways of walking to a spot (a few seconds each) and remembers the one that works. You'll see a chat line when it finds one. Use **Re-detect walking** or `/lg calibrate` if it ever stops working.
- If the bot can't get back to the anchor (blocked by a wall, say), it tells you in chat and hunts from where it is for a minute before trying again.