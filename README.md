# LuvlyGrinder v2.3

A simple low-level grinding bot for Ashita v4. It scans nearby monsters, pulls the ones you pick, melees them to death, rests, and repeats.

## Install

1. Put the `LuvlyGrinder` folder in `Ashita\addons\` so you have:
   `Ashita\addons\LuvlyGrinder\LuvlyGrinder.lua`
2. In game: `/addon load LuvlyGrinder`
   (Add that line to your Ashita script if you want it to load automatically.)

## Use

1. Type `/lg` to show or hide the window.
2. Stand near the monsters you want to grind.
3. The window has a menu down the left: **Monsters**, **Attack**, **Resting**, **Combat**, **Camp & Home**, **Routes**, **Pet**, **Tank** and **Window**. Pick a page and its settings appear on the right.
4. On **Monsters**, tick the names you want to hunt. Ticked names stay in the list even when they're out of range, so you can untick them. **Clear all ticks** empties the list, and **Add by name** ticks a monster before it's in range.
5. On **Attack**, choose **Melee** or **Ranged**. Melee starts with the pull method set to Melee (just run up), which works for any class.
6. Look at the other pages if you like, then tick **Enabled** at the top. Enabled, the state and the current target are always visible there.

To stop, untick **Enabled**.

## Commands

| Command | What it does |
|---|---|
| `/lg` | Show or hide the window |
| `/lg start` | Turn the bot on |
| `/lg stop` | Turn the bot off |
| `/lg resetpos` | Move the window to the top-left corner (0,0) |
| `/lg buffs` | Print your status effect ids and whether the bot sees a DoT, Protect, Shell or Silence on you |
| `/lg pet` | Print what the bot sees for your pet (job ids, pet name, HP) - useful for reporting problems |
| `/lg tank` | Print your jobs and, for each tank buff, the status it watches and whether it is on you |
| `/lg compact` | Switch between the full window and the small status window |
| `/lg anchor` | Set the home-spot anchor at your position |
| `/lg calibrate` | Re-detect how the bot walks to a spot |
| `/lg axes` | Show the ground axis the bot is using. `/lg axes reset` makes it learn the axis again from your movement |
| `/lg route rec <name>` | Start recording a route |
| `/lg route point` | Add a point to the route being recorded |
| `/lg route stop` | Stop recording and save the route |
| `/lg route cancel` | Throw the recording away |

## What the bot does

Scan, then run to pull range (or straight up to the monster in Melee mode), stop, pull, melee until dead, rest if low, and repeat.

- It ignores monsters claimed by anyone outside your party.
- If someone steals your target mid-fight, it drops it and moves on.
- Monsters already attacking you or your party are fought first, even ones you didn't tick.
- If something attacks you while you're resting, the bot stands up and defends.
- It notices ranged attackers (casters and archers) from outside your scan radius: anything that has claimed you, is targeting you or a party member, or is engaged while you're losing HP. It runs up to the attacker and fights it.

## Settings

All settings save automatically for each character. Enabled does not save (the bot always starts off).

- **Scan radius**: how far away to look for monsters.
- **Pull range**: distance to stop and cast the pull.
- **Fighting style**: Melee or Ranged. Ranged is described below.
- **Pull method** (Melee style): how to start a fight.
  - *Spell / ability*: cast from range. Set the **Pull command**, for example `/ma "Stone" <t>`.
  - *Ranged attack*: pulls with `/ra`.
  - *Melee (run up)*: no pull, it just runs up and attacks. Works for any class.
- **Pull from**: how far away to stop for a spell or ranged pull.
- **Let it come to me** (spell and ranged pulls): after the pull, the bot stays where it is and fights the mob when it arrives, instead of running out to meet it. If the mob hasn't arrived after **Go to it after** seconds (10 by default), or it stops a few yalms away (big mobs), the bot walks to it.
  Before a spell or ranged pull, and before ranged shots, the bot turns to face the monster. It takes a short step toward it first (about 0.8 seconds, set by `TURN_HOLD` in the script), so you don't get "Unable to see" when the monster is behind you.
- **Ranged style**: the bot walks to your chosen distance, then shoots or casts on repeat and never melees. **Attack with** is either a ranged attack (`/ra`) or a spell or ability command such as `/ma "Stone" <t>`. **Attack from** is the distance it stands at, and **Seconds between attacks** is the gap between shots (raise it for slow casts).
- **Ammo** (ranged attacks, and the *Ranged attack* pull method): tick **Re-equip ammo when it runs out**. When the ammo slot empties, the bot equips more with `/equip ammo "Name"`, using the ammo that was equipped before, or the name you type. It looks in your inventory and wardrobes. If there's none left, it says so in chat and stops. Ammo in a Mog Satchel or Sack can't be equipped, so keep it in your inventory or a wardrobe.
- **Routes**: record a path, then let the bot patrol it and fight what it meets, instead of running mob to mob. See the next section.
- **Rest below HP%**: don't start a new fight below this.
- **Rest until HP%**: stop resting at this.
- **Also rest on MP**: the same idea for MP.
- **Wait while a party member is low on MP**: pick your healer from the list. When their MP drops below the first number, the bot sits and starts no new fights until they're back above the second number.
- **Use weapon skill**: set the WS command, the TP to fire at, and a minimum mob HP% so it doesn't waste TP on a nearly dead mob.
- **Anchor vs Hold my spot**: the anchor is only where the bot goes back to *between* fights; in a fight it still runs to the mob. To stay put during fights as well, tick **Hold my spot** on the Tank page.
- **Home spot (anchor)**: stand where you want to hunt, tick the option and press **Set anchor here**. After each kill the bot runs back to that spot (roughly, within about 5 yalms) and then hunts only the monsters inside your radius around it. It won't run past a monster that's on the way home. It hunts that one first.
- **Camp mode: let someone else pull**: the bot never pulls. It stays at the camp (use the anchor to hold a spot) and fights only monsters that a party member has pulled, or that attack you.
- **Combat abilities**: type a command such as `/ja "Berserk" <me>` or `/ma "Haste" <me>` and press **Add**. While fighting, the bot uses each one once it is off cooldown, after a random delay of up to the number of seconds you set. "At least this many s apart" is a safety floor, useful for commands the bot can't read a cooldown for (items, for example). Untick an ability to switch it off, or press **remove**.

## Tips

- Start with a pull range a little under your spell's range, because the bot checks distance four times a second.
- Don't touch the movement keys while it runs, as manual movement cancels auto-run.
- The first time it heads home, it tries a few ways of walking to a spot (a few seconds each) and remembers the one that works. You'll see a chat line when it finds one. Use **Re-detect walking** or `/lg calibrate` if it ever stops working.
- If you used an older version, press **Set anchor here** again. Anchors saved by versions before 0.6 are ignored.
- If the bot can't get back to the anchor (blocked by a wall, say), it tells you in chat and hunts from where it is for a minute before trying again.

## What's new in 2.3

- **Let it come to me**: a new option for the *Spell / ability* and *Ranged attack* pull methods. After pulling, the bot stays put and lets the mob walk to it, rather than running toward it.

## What's new in 2.2

- **Ammo for ranged pulls**: with the Melee style and *Pull method: Ranged attack*, the Attack page now has the **Ammo** options too. When the ammo slot empties, the bot equips more of the same before the next pull. If none is left, it says so in chat and stops, as the Ranged style already did.
- The last ammo you had equipped is remembered across addon reloads, so *Blank = the same ammo* still works after a reload with an empty slot.

## What's new in 2.1

- **No more walking into the mob mid-fight**: the bot stops running the moment your first swing goes off, so a big mob you can hit from further away isn't walked into. It used to keep going until it reached **Melee range**. The facing nudge only happens when no swing has gone off for a few seconds, rather than every 4 seconds.
- **Casting isn't interrupted by movement**: while you're casting a spell, shooting or using an item (yours or the bot's, typed or from a macro), the bot doesn't move. That covers fights, pulling, walking a route and heading back to the anchor. It carries on once the game says the action finished or was interrupted.
- Weapon skills now fire at any distance your swings reach, not only within Melee range.

## What's new in 2.0

- **Tank page**: tick **Tank mode** to tank with PLD, NIN, RUN, WAR or a tank sub job. Press **Add suggested skills for my jobs** to fill the lists for your main and sub job (Provoke, Flash, Shield Bash, Sentinel, Rampart, Invincible, the best Cure or Curing Waltz you have, Utsusemi, Phalanx, Reprisal, Crusade, Third Eye...). Skills you don't have are left out where the game can tell, so check the lists and remove anything your level can't use yet. Each list takes any command, and **up** moves an entry higher (higher goes first).
  - **Hold hate**: the hate tools are used on your target once off cooldown. If your target turns to someone else, they go first to take it back. With **Pull mobs off party members**, a mob attacking someone else in the party (not your pet) within the set range gets a hate tool ticked *Also on loose mobs* (Provoke, Flash), then the bot goes back to its own target. It fights the loose mob next, because it is now on you. **Only when my target turns away from me** saves the hate tools for when they're needed.
  - **Low HP: self cure and defensive abilities**: each entry fires mid-fight when your HP is below its number, first in the list first. Spells need the MP% you set. Nothing is cast while silenced, asleep, stunned and so on, and job abilities aren't used under Amnesia.
  - **Keep these buffs up**: recast when the status is missing, in fights and (if ticked) between fights before pulling. The status comes from the spell name (Utsusemi gives Copy Image, Crusade gives Enmity Boost). Type it in **Status name** if the page says it wasn't found. If 3 casts don't make the status appear, the bot skips that buff for 5 minutes and says so in chat.
  - The bot stands still for a moment after a tank spell so the cast isn't interrupted.
  - **Hold my spot** (Stay in place): the bot doesn't chase mobs in a fight, so your damage dealers can stay back. Mobs are brought to you with the hate tools ticked *Also on loose mobs* (Provoke, Flash), and you fight them when they arrive. The spot is the anchor if you use one, otherwise wherever you start the bot (**Hold here** moves it). Knocked or pulled more than 3 yalms off it, the bot walks back and the mob follows. Free mobs are only pulled from where you stand, so set a spell or ranged pull on the Attack page (e.g. `/ja "Provoke" <t>`). With the Melee pull it only fights what the party pulls or what attacks you. A caster or archer hitting you from out of reach is chased after the number of seconds you set (0 = never), and then the bot walks back.
  - Melee-range hate tools (Shield Bash) are only used when the mob is next to you.
  - Tip: on the Attack page, use `/ja "Provoke" <t>` or `/ma "Flash" <t>` as the pull command.
- Status effects with ids above 255 (Reprisal, Copy Image (2) and up, and others) are now seen. This affects `/lg buffs` too.

## What's new in 1.9

- **DoT rest fix**: *Don't rest while poisoned...* now skips resting completely (HP and MP) while a DoT is on you, and a ticking DoT is no longer mistaken for an unseen attacker (that was making the bot stand up from rests). Below 30% HP it still rests, and carries on resting until 45% so it can't flip back and forth.
- **Cure with a DoT**: if you have the cure / Protect / Shell options on and your HP is below the rest level while a DoT stops the rest, it now casts them anyway before carrying on hunting. After that it leaves it alone for 30 seconds rather than casting on repeat.

## What's new in 1.8

- **Routes page, Respawn wait**: tick *Rest when the route has no mobs left*. A pass is once along a route (or one lap of a loop). After the set number of passes with no kill, the bot stops, sits, and waits at least the time you set (and, if ticked, until HP and MP are full) so mobs can respawn. Then it carries on from the point it was heading for, and the count starts again. Any kill resets the count. A mob appearing, or something attacking you, ends the wait early.

## What's new in 1.7

- **Resting page, Damage over time**: tick *Don't rest for HP while poisoned / Dia / Bio / burned etc.* to stop the sit / stand cycle. While a DoT (Poison, Burn, Frost, Choke, Rasp, Shock, Drown, Dia, Bio) is on you, low HP no longer sends you to rest and a rest doesn't wait for HP to recover. MP resting works as before, and below 30% HP the bot rests anyway.
- **Resting page, Before resting**: when HP is low enough to rest, the bot can first recast **Protect** and/or **Shell** if they have worn off, then cast your **cure command** until HP reaches the level you set (or the cast limit or MP% minimum is hit), then sit down for whatever is left. Use the spell your job has, e.g. `/ma "Cure III" <me>`. If two casts don't raise your HP, it skips the cure for a few minutes and says so in chat. It won't cast while silenced. Run `/lg buffs` if it doesn't seem to see your Protect or a DoT.

## What's new in 1.6

- **Pet page** for Summoner, Beastmaster and Puppetmaster. Tick **Use pet support**; the job is picked from your main (then sub) job, or choose one. It summons or calls your pet when there is none, can wait for it before hunting, sends it in when a fight starts (Assault / Fight / Deploy) and looks after it. Mobs claimed by your pet count as yours.
  - **Summoner**: choose the avatar or spirit (or type a custom command), the minimum MP% to summon, whether to send the avatar away before resting on MP (it is summoned again after the rest), and an optional HP% to release a hurt avatar. Add Blood Pacts on the Combat page, e.g. `/pet "Thunderspark" <t>`.
  - **Beastmaster** (jug pets only): set the jug for Call Beast, and optionally pet food and an HP% for Reward. Jug and food are swapped into the ammo slot when needed.
  - **Puppetmaster**: Activate, Deploy, and optional Repair with your oil at a chosen HP%. Add Maneuvers on the Combat page.
- The compact window shows your pet and its HP.
- **Pet only fighting style**: on the Attack page, set **Fighting style** to *Pet only*. You hunt as normal, walk to the **Send the pet from** distance, stop, and send the pet in (Assault / Fight / Deploy). You never melee. Summoning and pet care use the Pet page, and Blood Pacts or Maneuvers can go on the Combat page. If the pet dies or is released mid-fight, you fight the mob yourself.
- **Window page**: an opacity slider (affects both windows) and a button to move the window to the top-left. Same as `/lg resetpos`.

## What's new in 1.5

- **Compact view**: press **Compact view** at the top of the window (or `/lg compact`) to swap it for a small status window you can park at the side of the screen. It shows Start/Stop, what the bot is doing and which step, the current target with its HP bar, ticked monsters in range, kills, kills per hour, running time, and your HP/MP. Press **Full view** to go back. The choice is saved. Kills count targets the bot killed this session; **Reset** clears the stats.

## What's new in 1.4

- Fixed route walking twitching left and right. The bot now steers by the correct ground axis (X + Y), which is built in, so there is nothing to learn. If it ever seems wrong, `/lg axes reset` re-learns it from your movement.
- Routes and the anchor now store full positions. **Record your routes again and press Set anchor here again.** Old routes are refused with a chat message.
- Closely spaced route points are skipped when you're already standing on them.
- The turn before a spell or ranged pull is held a little longer, so monsters behind you no longer give "Unable to see".

## Routes

1. Go to the **Routes** page. Stand where the route begins, type a name, and press **Start recording**.
2. Walk the route yourself. A point is added every few yalms (set it with **Add a point every**). Press **Add point here** to drop an extra point at a corner.
3. Press **Stop & save**. You can record as many routes as you like.
4. Tick **Follow a route**, choose it in the **Route** list, and pick **At the end**:
   - **Run it backwards**: at the last point, walk the route in reverse, and so on.
   - **Loop**: at the last point, walk straight back to the first.
5. Turn the bot on. It walks the route. If a monster you ticked comes within **Fight monsters within** of you, it breaks off, fights it, rests if needed, and then carries on to the point it was heading for.

Notes:
- A route belongs to the zone where you recorded it.
- Routes replace the home spot while **Follow a route** is on.
- Walking a route uses the same walking method as returning to the anchor. The first time, it tries a few ways and remembers the one that works.
- A point counts as reached when you get close to it, or when the bot runs past it. If it can't reach a point (blocked, or stuck on it for about 25 seconds), it says so in chat and skips to the next one. After 3 skips in a row, it pauses the route for a minute.
