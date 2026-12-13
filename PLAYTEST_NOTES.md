# Playtest report – 2026-12-13

Tested with Godot 4.7.2 on the code at commit 2747cc3. Each scene was run headless, plus a play-test bot that walks through rooms and doors, gets hit, dies, throws the torso, carries parts from floor to floor and fights the boss.

## Bugs fixed

| # | Bug | What happened | Fix |
|---|-----|---------------|-----|
| 1 | **You couldn't die** | At 0 hearts the game just carried on. | `health.gd`: at 0 hearts the game pauses and shows "You fell apart!" with **Try again** (new run on Floor 1) and **Main menu**. |
| 2 | **Hands were lost on the next floor** | You arrived on Floor 2 as a plain torso-head, so pin form was gone. | `Charmovement.gd` remembers both hands between scenes, like it already did for the torso. |
| 3 | **Torso was lost in the boss fight** | Bossfight had no torso node, so the carried torso disappeared. With no torso, the log bots the boss spawns can't be killed. | Added a torso to `Bossfight.tscn`. Carrying it in works even in scenes without one. |
| 4 | **Health refilled on every floor** | Each floor started you at full hearts. | Health now carries over between floors. A new game resets it. |
| 5 | **Boss was close to unkillable** | It ran away at 1000 px/s, faster than your dash (900), and a thrown torso didn't hurt it. A bot ramming it 12 times did no damage. | It now flees at 600 (faster than walking, slower than dashing), and the thrown torso hurts it. The bot killed it in about 40 s. |
| 6 | **Softlock in log-bot rooms** | Log bots (Cylinderbot) only break from a thrown torso. If you walked into a new room without the torso (for example, you left it in the start room), the doors locked and you could never get out. | A torso lying on the floor now follows you through doors (`isaac_rooms.gd` `_bring_torso`). |
| 7 | **Throwing with no keys held dropped the torso at your feet** | You were standing inside it, so you couldn't pick it back up until you walked away and back. | It's now thrown the way you last moved. |
| 8 | **A new game kept body parts from the last run** | Starting from the menu could begin with the old torso. Dying and retrying kept it too. | The main menu and Try again reset hearts and body parts. Parts are saved when they change, not when the scene closes. |
| 9 | **Bullets flew through walls** | — | Bullets now stop at walls. They find the player by group instead of by the name "Char". |
| 10 | **"Couldn't load GitPlugin" popup for every teammate** | `project.godot` told the editor to load the old godot-git-plugin, which isn't in the repo. | Removed that setting. Pull/Push comes from `addons/mfg_git`. |
| 11 | Debug spam | Prints such as "bullet touched", "group members", "cylinder touched" and the hand count flooded the output. | Removed. |

## Checked and fine
- Every room door has a matching door on the other side.
- Enemies don't escape through doorways.
- You can't walk out of a locked room.
- A thrown torso bounces off doors.
- Killing everything unlocks the doors, and walking into an open door takes you to the linked room.
- Floor 1 → Floor 2 → Bossfight → Ending all load.

## Not fixed / not checked
- Runs log `ERROR: The Image width specified (0 pixels)...` once when a scene with the player and a tilemap loads (Start, floors, boss fight). Nothing seems broken by it, but I didn't find which texture causes it. It wasn't introduced by these fixes.
- I couldn't take in-game screenshots in this session, so the death screen hasn't been checked by eye. Open it once with the editor's Run button and lose all your hearts.
- `Assets/Scripts/` holds three copies of the WhatsApp music files (also in `Assets/Sounds/`), and there are leftovers: `node_2d.tscn` (340 KB), `Room1/Room2.tscn`, `roomgenattempt.gd`, `__MACOSX/`. They're safe to delete once you're sure nothing uses them; I left them alone.

## Ideas for new players (tutorial / directions)
1. **Start room:** the how-to panel lists everything at once. Show one hint at a time instead: "WASD to move" → "Hold SPACE to dash" → "Stand on the box, press SPACE".
2. **Floor 1 first room:** a floating label over the torso ("Your torso! Walk into it") and over each hand. Most players won't know the parts are pickups.
3. **Throw hint:** when you first pick up the torso, show "Release SPACE to throw – log bots only break from a thrown torso".
4. **Locked doors:** the red bar is easy to miss. Add a short text such as "Defeat all bots to open the doors" the first time a room locks.
5. **Finding the exit:** a small minimap (rooms are already a grid in `isaac_rooms.gd`), or an arrow pointing to the exit room once the current room is clear.
6. **Pin form:** show "PIN FORM! Speed drains – you split when it runs out" plus a speed bar, since the forced split surprises people.
7. **Shield bots:** flash the bubble briefly before it appears, so players learn to back off.
8. **Damage feedback:** a short red flash or shake when you lose a heart, and about 0.5 s of invincibility after a hit, so a bullet and a shield touch don't land at once.
9. **Boss:** show its health bar on screen.
