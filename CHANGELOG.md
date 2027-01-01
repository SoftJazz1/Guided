# Changelog

## 1.10.0 (beta)

### Added
- **Play together.** Two players, one plan. Turn it on for both of you in the settings, under Guidance, then group up. If only one has it on, the other gets asked.
  - **Same next step for both**, with each other's quest counts on it.
  - **Goes where it suits the lower level.** An easier zone wins as long as the higher level hasn't finished it.
  - **Waits and helps:** if one of you still needs kills or hasn't handed in yet, both stay until it's done.
  - **Catches up:** if one of you is behind in a quest chain, those steps come first when they're worth the trip.
  - **Sharing:** tells you when a quest can be shared. You press the button.
  - **Elite quests** that aren't above either of you are included.
  - Skips, picked quests and picked zones count for both. The group leader's Guided decides the rest.
  - Leave the group and you're each back on your own route, where you left it.
- It shares your level, class, zone and quests with your group, in hidden messages. Off by default.
- **Restart the game after this update**, both of you. It adds a file the game only finds when it starts.

### Known limits
- Tested with two simulated players only, not in the game yet.
- For two players. With a third one who has it on, it pauses.
- It plans step by step from what you both have open. The written routes are for one player and wait while you play together.
- Not at level 60, and not inside dungeons.

## 1.9.0 (beta)

### Added
- **Guided rests at level 60.** With no quest, journey, dungeon trip or route picked, it stops suggesting quests and waits as a small icon on the minimap.
  - **Left-click:** GuidedAI. In the version without AI it opens Guided.
  - **Right-click:** pick a quest, journeys, settings. While Guided is leading you, there's also Stop guiding.
  - Pick something and Guided comes back. When it's finished, it rests again. Drag the icon to move it.
- To keep Guided suggesting quests at 60, turn off **Rest at level 60** in the settings, under On-Screen Help.

### Known limits
- Tested outside the game only so far.

## 1.8.13 (beta)

### Fixed
- **No more "come back a level later" at level 60.** After several deaths on the same step, the tip now says to bring a friend or do something else.
- **Quests set aside after two deaths come back at level 60.** They used to wait for level 61. Now Guided suggests them again after five other steps.

### Known limits
- Tested outside the game only so far.

## 1.8.12 (beta)

### Fixed
- **New enchants are saved right away.** Guided only read your gear again when you swapped a piece, so an enchant on something you were already wearing showed up in the saved gear one `/reload` late.

### Known limits
- Tested outside the game only so far.

## 1.8.11 (beta)

### Added
- **Your Tarnished Undermine Reals are saved** with your character's Guided settings on your PC, with the time they were counted, so the number is there after a `/reload`.

### Known limits
- Tested outside the game only so far.

## 1.8.10 (beta)

### Fixed
- **Tarnished Undermine Reals are counted.** Forever keeps them as a currency, but Guided looked for the old bag item, so it always said you had 0. It now knows when you can afford a piece from Pix Xizzix, and so does GuidedAI.

### Known limits
- The currency's number comes from the game's own tables. Not tested in game yet.

## 1.8.9 (beta)

### Added
- **GuidedAI knows what you're wearing.** It gets every piece you have on, your weapon enchants by name, and which slots have no enchant. Ask "what should I upgrade first" without listing your gear.
- What you wear is also saved with your character's Guided settings on your PC, so it's there after a `/reload`.

### Known limits
- Tested outside the game only so far.
- Weapon poisons and oils aren't included. Armor enchants only show as "enchanted", without the name.

## 1.8.8 (beta)

### Fixed
- **GuidedAI gets your whole gear list.** It was cut off partway for anyone with a lot going on, so answers about dungeons missed pieces.

### Changed
- **The gear list is sorted by where each piece comes from,** so "how much gear do I need in LBRS" has a straight answer. Ask about a dungeon, and it also hears the second choices from there.
- **Fewer tokens.** Follow-up questions send only what changed, not everything again.
- **If something doesn't fit, whole lines are left out and GuidedAI is told which.** It no longer takes half a list for a whole one.

### Known limits
- The new questions were tried with the real Claude outside the game. Not tested in game yet, and not with GPT.
- After GuidedAI restarts, the first question sends everything once more.

## 1.8.7 (beta)

### Added
- **GuidedAI knows where items come from in WoW: Forever.** About 4,100 pieces of gear with their boss, dungeon, profession, reputation or PvP source come with Guided, from the WoWSims Forever database. Your own QuestieDB adds about 11,400 lines on this PC: quest rewards, vendors, recipes, potions and materials.
- **Half a name or a typo is enough.** "who derops heart of wyrm" finds Heart of Wyrmthalak. You can also ask what a boss drops.

### Changed
- **GuidedAI looks before it answers.** Forever data first, then the web, and no more answers from Classic memory.
- **Drop chances come with the site they're from.** If there's only a Classic number, it says so.

### Known limits
- Tested outside the game only so far.
- The item lists have no drop chances, so GuidedAI searches the web for those. Numbers on the web can be wrong.
- Some boss drops in the WoWSims list come from older AtlasLoot lists, so a few may not match Forever.
- The part from QuestieDB arrives after you open GuidedAI's chat in game once and then /reload.

## 1.8.6 (beta)

### Added
- **GuidedAI tells you when there's an update.** It checks this page a minute after it opens, then every 30 minutes, and shows "Update available" next to the Update button. Nothing is installed until you press it.

### Changed
- **GuidedAI reads its own version at the start and after you press Update**, no longer every few seconds.

### Known limits
- Tested outside the game only so far.

## 1.8.5 (beta)

### Fixed
- **GuidedAI shows the right version.** The number in its window was read once at the start, so it stayed old after an update made while it was open.

### Known limits
- Tested outside the game only so far.

## 1.8.4 (beta)

### Changed
- **Joining late or skipping quests means fewer long trips.** When a stop was planned for several quests and only one is left for you, Guided no longer sends you to another zone for it, unless it opens other quests. You can still pick it yourself.
- **Nothing changes if you follow the whole route.**

### Known limits
- Tested in the simulator only so far.
- Some short stops remain, mostly hand-ins and quests that open others.

## 1.8.3 (beta)

### Fixed
- **Demon Dogs now leads to the Frenzied Plaguehounds.** When one enemy's name is part of another's, Guided stayed on the wrong one, in the step, the arrow and the target list. Three more quests had the same problem: 564 (Hulking Mountain Lions), 4501 (Frenzied Pterrordax) and 99128 (Murloc Streamrunners).

### Known limits
- Tested outside the game only so far.

## 1.8.2 (beta)

### Fixed
- **Skipping quests no longer sends you all over the world.** Skipped steps still counted as work left, so Guided stayed in a finished chapter and filled in with single quests from everywhere. It now goes on with the route.
- **The route continues by itself.** The next part of the written route starts without a question you could overlook. "Zone changes: Ask first" now only asks about zones outside the route. "Stay here" works as before.
- **Jungle Secrets (Stranglethorn) is never a step any more**, because it's only offered during a patrol. You see a line about it while you're at the camp. If you catch it, Guided takes you through the quests it opens; if not, nothing waits for it.

### Known limits
- Found with a player's report and fixed in the simulator, not confirmed in the game yet.
- Without the Jungle Secrets chain, Alliance characters do 6 fewer quests and meet about 7 more that are 3 levels above them. Earlier numbers assumed everyone gets that quest.

## 1.8.1 (beta)

### Fixed
- **Stranglethorn is no longer interrupted by Desolace and Theramore** (Alliance). Both now come before the jungle's main part, which is played in one go. A later visit at a higher level stays.
- **Guided finishes the zone you're in.** If you skipped quests elsewhere, it no longer sends you back for them while you still have quests to do here. Both factions.

### Known limits
- Found with a player's report and fixed in the simulator, not confirmed in the game yet.
- Alliance characters meet about 3 more quests that are 3 levels above them than in 1.8.0, still fewer than in 1.7.5.

## 1.8.0 (beta)

### Changed
- **Less back and forth from level 20 to Mount Hyjal**, for Alliance and Horde. The same quests in a better order. In simulated runs of all 56 race and class pairs, the whole way from 1 to 60 takes about an hour less travel (Alliance 43.6 to 42.6 hours, Horde 48.4 to 47.0), with 13 to 16 fewer zone changes, and no more hard quests on average than before.
- **Mount Hyjal is unchanged.**
- **Half way through already?** Just go on. Finished quests stay finished, and Guided continues with what's left.

### Known limits
- The new order was only played by the simulator, not walked in the game yet. Travel times are estimates.
- A few quests come one level earlier than before, others later.

## 1.7.5 (beta)

### Changed
- **Settings are easier to read:** clearer names and descriptions, new tab names, and headings that group what belongs together. The map settings have their own part under On-Screen Help. Your choices are kept.

### Known limits
- Tested outside the game only so far.

## 1.7.4 (beta)

### Changed
- **Quest pins only show on zone maps** now, no longer on the maps of a continent or the world.

### Fixed
- **Cards take a click anywhere on them** in the gear list, Pick Quest, routes and settings. The words on a card used to catch it.

### Known limits
- Tested outside the game only so far.

## 1.7.3 (beta)

### Fixed
- **Class quests get finished:** pets, totems, demons, stances and other class rewards. Guided used to let you pick them up and then follow the written route past them. Now it picks them up when they open and finishes them when you're in the zone or a short trip away. The routes themselves are unchanged.
- **GuidedAI** knows your XP, what's left to the next level, and what the quests in your log pay.

### Checked
- All 56 race and class pairs of Forever played 1 to 60 in a simulator: no dead ends. Class quests left unfinished went from 269 to 25, for about 15 more minutes of travel per character.

### Known limits
- Simulated only; none of this has been confirmed in the game yet.
- A class quest you skipped more than 10 levels ago isn't brought up again unless you pass by.

## 1.7.2 (beta)

### Added
- **Right-click a quest on the map** and choose "Pick this quest": Guided leads you there. Right-click it again to stop following it. Works on Guided's blue pins.

### Known limits
- Tested outside the game only so far.
- If you reload in the middle of a fight, the pins take right-clicks once the fight is over.

## 1.7.1 (beta)

### Changed
- **GuidedAI** no longer just says "Looking it up" while you wait. It tells you what it's up to, such as "Bribing a goblin", with a new line every few seconds.

### Known limits
- Tested outside the game only so far.

## 1.7.0 (beta)

### Added
- **Rogue pre-BiS (Hemorrhage):** a gear list for level 60 before raids, under Choose a route, Journeys. Rogues only, both factions.
  - **Your choice:** every slot has other pieces to pick from, with where each one comes from. A slot can also be left out.
  - **Guided leads the way:** quests from start to hand-in, dungeons with the boss for each piece, and the trader in Booty Bay once you have enough Tarnished Undermine Reals. "Get this one first" puts a piece at the top.
  - **Shopping list:** the pieces to buy, what a crafter needs for the main ones, and what the quests ask for.
  - Pieces are ticked off once they are in your bags or bank. Guided never buys, equips or picks a reward for you.

### Fixed
- **Red dots:** animals that never attack first, such as Rustleaf Foxes, had no dots. That was about 50 quest goals for each side.
- **Red dots** stay when your current step is a pickup or a hand-in: they show the monsters of quests on your way, or of any unfinished quest in the zone.
- **The Left Piece of Lord Valthalak's Amulet** (Tier 0.5) now leads to the bosses the quest itself names.

### Known limits
- Tested outside the game only so far, including the gear list.
- Nobody has recorded handing in quests 17 and 29 of the Darkmantle chain yet, so those rewards come from the game's own data.
- Persuader: the smith seems to need Master Hammersmith. Ask before you buy materials.

## 1.6.8 (beta)

### Changed
- **Target list:** enemies under "On your way", and the people under "While you're there", can now be clicked in the target window too. The current step's names stay on top.

### Known limits
- Tested outside the game only so far.

## 1.6.7 (beta)

### Changed
- **Mount Hyjal:** Fenwick's quests by the burrow (Branch Out, Tree Free, Supply Drop, Contents Under Pressure) are now done in one visit. Before, the route came back for the last three later.

### Known limits
- Tested outside the game only so far.

## 1.6.6 (beta)

### Added
- **From spot to spot:** near a quest goal, the arrow now leads you through the nearby places where its monsters or objects appear, and ticks each one off as you reach it. With all of them done it goes back to the one that has had the longest to refill. It waits for a fight to end before moving on.
- **Reputation:** quests that need a certain standing now follow your real reputation. Before, Guided left out all of them (about 150 for each side).

### Fixed
- **Barkskin Burrow** (Mount Hyjal): the elders, Fennar and Dala hold eight quests back until you're Neutral. The route now does the quests that earn reputation first, and says when Deadwood beads help.
- **Barkskin Beginnings** comes right after Of Friend and Fur, when it is offered.
- **Failed quests** are no longer a step. Guided says so once and suggests the quest again after you abandon it.
- **GuidedAI:** answers get through at a low frame rate and when a file is busy, no more needless "Close WoW and start it again", a clear message when the game's sound is off, more than 300 questions in one session, and no freezing while you sign in to Claude.

### Known limits
- Tested outside the game only so far.
- That Neutral opens those eight quests follows from what a player saw and the reputation the others give. No source confirms it yet.
- The arrow doesn't know about height: in caves and on cliffs a spot can be above or below you.

## 1.6.5 (beta)

### Changed
- **Quests that aren't offered yet:** when you talk to someone Guided sent you to and the quest isn't on their list, Guided now notices, tells you in chat and moves on by itself. It suggests the quest again after a new level, a hand-in right there, or five hand-ins elsewhere. No need to skip it, and it isn't lost.
- **Timed quests:** once you carry a quest with a running clock, finishing it comes before everything else. This was only so for Crate Expectations.
- **Barkskin Breakout** (Mount Hyjal) also waits for Meet the Elders.

### Known limits
- Tested outside the game only so far.

## 1.6.4 (beta)

### Fixed
- **Barkskin Burrow** (Mount Hyjal): Guided sent you to Elder Mistpaw, Elder Pinespeaker and Fennar Mossmane before they had quests for you. The route now does the burrow's own chain first, from Balance Through Strength to Meet the Elders, and that part is in a new order. If you skipped those quests, they come back by themselves.

### Known limits
- When exactly each of these quests opens isn't recorded anywhere, so this follows what a player saw and what guides describe. If someone offers one earlier, Guided notices.

## 1.6.3 (beta)

### Added
- **Set up Claude** button in GuidedAI's window, shown when neither Claude nor GPT is ready. It installs Claude Code with Anthropic's own installer and opens the sign-in. The Claude desktop app alone isn't enough, and GuidedAI now says so. You need a paid Claude plan.

### Changed
- **Auto-accept never takes escorts**, or any other quest that starts for the whole group at once, so nobody misses it because one player was faster. That covers about 180 quests: the ones the game marks itself, and Forever's new escorts. Guided says so in chat, and you accept it when everyone is ready.
- **The shopping list is only for the journey you're on**, and says which one at the top. Items for other quests, or for later parts of the route, are no longer on it.

### Known limits
- These changes are only tested outside the game so far. The setup button was tested with a stand-in for Anthropic's installer.
- Forever's new escorts were picked out by their descriptions, so one may be missing. Please report it if Guided accepts one.

## 1.6.2 (beta)

### Changed
- **Flying to another zone** is now the rule once you know both flight points. Guided only sends you on foot when the place is just over the border, or when flying would mean a lot more running.
- **Crate Expectations** (Winterspring): Guided now has you take the crate last, then sends you straight to Hyjal with it. Before, it could send you to Moonglade and back while the crate kept exploding. Auto-accept no longer takes it early.
- **GuidedAI no longer adds folders to AddOns.** Everything it needs is now inside `Guided\GuidedAI`, and it removes the 61 `GuidedAI_` folders older versions made. Close WoW and start it again once after updating, with GuidedAI open. If an answer doesn't get through, a reload shows it.
- **GuidedAI needs the game's sound switched on.** The volume can be zero.

### Known limits
- The new GuidedAI has worked in the game. The flying and Crate Expectations changes are only tested outside the game so far.

## 1.6.1 (beta)

### Changed
- **Jungle Secrets** (Stranglethorn): a note explains that Private Thorsen only offers it during his patrol. If you click Next, the quest comes back later when you're near the camp again.
- **Auto-accept only takes quests Guided suggests**, no longer everything someone offers.
- **Swap layers reaches more players:** it now also asks players in your zone who use LayerSwap or an addon that works with it. You don't need any other addon.
- **Which layer you're on** is shown under the swap button, as a letter. Guided gives the letters itself and remembers them for two hours, so you can tell when you're back on the same one. Hover for the game's own number to compare with a friend.
- **Where's the Key?** (Stranglethorn): hover over the quest in Guided's window or on the map for a short note about the cage, the key and the escort that follows. The Alliance route now collects the shipments in the ruins before starting the escort.
- **Flight masters:** in towns with one for each side, such as Everlook, Guided now always points to your own.
- **Stranglethorn & Dustwallow** (levels 32 to 41): each zone is finished before the next, starting with the one you're in. No more trip to Badlands in the middle. Pearl Diving is no longer part of the route, because it needed one.

### Known limits
- Layer swapping has worked in the game. The layer letter, the new Stranglethorn order, the hover notes, the auto-accept change and the flight master fix are only tested outside the game so far.

## 1.6.0 (beta)

### Added
- **Shopping list** for the auction house. It lists what the journey you follow asks for, such as the crafted items of the tier 0.5 set, and quests on your route you can hand in right away once you have their items. It opens by itself at the auction house, and one click searches for an item. Guided never buys anything and doesn't know prices. Also under Journeys, and you can switch it off under Settings, Guide.

### Known limits
- Only tested outside the game so far.

## 1.5.0 (beta)

### Added
- **"No mobs? Swap layers"**, a button at the bottom of Guided's window. One click asks other Guided players and the public layer chat channel for an invite, joins who answers, waits until your layer changes, and leaves the group again. Click it again to stop. You can hide it under Settings, Windows.
- **Red dots where quest monsters spawn**, on the map and the minimap, for the quest whose area is showing and any quest you hover on the map. They mark spawn points, not whether one is alive. Two switches under Settings, Guide.
- **Update button in GuidedAI:** one click updates the addon and the app, then reopens the app. Your settings and progress stay. It looks online only when you press it.
- **Help others swap layers**, off by default: Guided invites Guided players from other layers who ask, while you're alone.

### Changed
- **GuidedAI's message box is almost invisible:** a thin, nearly black line in the top-left corner, for about a second, instead of bright colored squares. If it can't be read on your screen, the old squares show up as a backup. Reopen GuidedAI after updating.

### Known limits
- Layer swapping, the red dots and the smaller message box are only tested outside the game so far.
- The game allows a limited number of layer swaps in a zone.

## 1.4.0 (beta)

### Added
- **Two downloads:** the normal Guided, and one ending in `with-AI`. Everything about AI below is only in the `with-AI` one; the normal one has none of it.
- **GuidedAI:** the gnome's **AI** button in Guided's window opens a chat with your own Claude or GPT. Close it and keep playing: your chat stays, and a tab tells you when the answer is there. **New chat** starts over.
- **Claude or GPT:** Settings, AI shows which are ready on your PC and how to add them. Pick one, or leave it on Automatic.
- It knows Guided's current step, your route, and how far along your attunements and tier 0.5 are.
- **"Guide me to...":** ask to be guided, and Guided switches to that quest or zone route at once. Other suggestions get a **Lead me there** button.
- **A small helper program comes with it**, in the `Guided/GuidedAI` folder. The AI can search the web and use Guided's quest facts, nothing else on your PC. The README has the setup and what to know first.
- **GuidedAI has its own window** in Guided's style, instead of a console. It shows what's connected, minimizes to the taskbar or the tray, and can start with Windows. That is off unless you switch it on.
- **Ask where something is and be led there:** when GuidedAI gives a spot, "Lead me there" points the arrow and a map pin at it. "Done here" goes back to the quest you were on. If you're standing on the spot, it says you're already here.
- GuidedAI knows the way to your step, with warnings such as elites, and always answers in words.
- Being led to a quest by GuidedAI no longer locks Guided onto it once you've picked it up. When you do stay with one quest, the step says so and has a "Back to the route" button, and flight points beside you still show.

### New in both downloads
- **Quest pins on the map:** blue pins show where all your quests happen, with a bigger one for your current step. Hover one for the quest and your progress. On by default; turn them off in Settings, Guide.
- **On your way:** the step card lists quest monsters and items you pass before the next stop, with your count.
- **Buy ahead:** in town, Guided reminds you to buy something a later quest on your route needs, when it isn't sold where that quest is.
- Fixed the level badge overlapping the quest list button in a narrow window.
- "It isn't here" only works at the spot, and a quest comes back when someone offers it. Old marks are cleared once, because some hid quests by mistake.
- The Hyjal route no longer asks for Fine Feathered Friend, which isn't offered once you've met the Curious Crow.
- Guided sends you to the flight master for trips to the zone next door and across a big zone too, when you know both stops and it saves walking. A quest just over the border is still walked to.
- Auto-accept and auto-hand-in try again when the game misses the first click on a quest in someone's list.
- The target window says "No live one close by" for every creature you hunt, not only when killing is the current goal.
- **Quest items to use:** items a quest wants you to use get a gold button with their icon in the target window, and the step names them. Click it to use the item. On by default, with a switch under Settings, Windows. Not yet tested in the game.
- **Arrow over quest objects:** a blue arrow bounces over the closest quest object around you, so small things on the ground are easy to spot. It uses the game's own Interact Key feature, so that has to be on in the game's Controls options; Guided doesn't switch it on. While a quest in the zone has things to find, Guided makes the game look farther and all around you; in fights and afterwards your own settings are back.
- **Quest item sparkles:** Guided keeps the game's own sparkle on quest items switched on, also after you change graphics settings. On by default, with a switch under Settings, Windows. Idea from [Forever Loot Sparkles](https://www.curseforge.com/projects/1729017) by Ashtar Senior; the code is Guided's own.
- **Hide the game's quest list:** a new switch under Settings, Windows, and a question on the setup screen. Off by default. It hides the game's quest buttons on the map too. Guided's own pins show hand-ins with a gold question mark. The shaded quest areas stay: your current quest's shows, and hovering any blue pin adds that quest's. Guided tells the game which quest to track, so its area shows on the minimap too.
- In a narrow window, "Pick Quest" keeps its words and the level makes room.
- **Hearthstone steps:** when a route wants your Hearthstone at an inn, that is now a step of its own until it's set. So far: Goldshire and Everlook.
- **Show on Map** uses Guided's blue pin instead of the game's yellow one.

### Fixed
- **Directions between continents:** Guided could send you to a flight master for a flight that doesn't exist, such as Ironforge to Mount Hyjal. It now gives the real trip: tram, boat, then a flight.
- A step in another zone now says "Far away" and names your first stop, instead of showing the distance to that stop as if it were the quest's.
- The target button stays away until you're near the person or monster.

### Changed
- **Mount Hyjal route:** Winterspring's solo quests are now woven in, on trips the route makes anyway. By the planner's estimate that saves about 25 minutes of travel over doing the zones one after the other. "Rocket Gnomes" is now picked up too, not only handed in.
- Buttons that clear something are red, and all the Settings tabs fit on one row. This is in both downloads.

### Known limits
- GuidedAI answers in the game with both Claude and GPT. Map pins and being led to a place you ask about work in the game too. Switching routes by asking is only tested outside the game so far.

## 1.3.1 (beta)

### Fixed
- Guided could not tell which monster a nameplate belonged to, so nearby quest monsters and overhead tags could be missed.

## 1.3.0 (beta)

### Added
- **Journeys**, a new tab next to Zones and Dungeons: the Onyxia attunement, the Molten Core attunement and the tier 0.5 set, for both sides and every class. Guided leads you from the first quest to the last.
- **A label on every quest that belongs to one**, such as "Onyxia attunement, quest 3 of 16", wherever the quest shows up.
- A chat message when you reach the level for one. It can be turned off in Settings.

### Changed
- Quests that trade set pieces are never handed in automatically.

### Fixed
- A quest whose goals were still loading could be shown as ready to hand in.
- People inside Blackrock Mountain are now marked at the way in. The old marker was wrong.

### Known limits
- Journeys are tested in simulation, not yet in the game. Molten Core may not be open yet.

## 1.2.0 (beta)

### Added
- **Your drop rate** on quests that need items, once you've made five kills alone, with a guess at how many are left.
- **Respawn timer**, measured from the monsters you see die and come back. It takes a while to appear.
- **Update notices:** a chat line when someone in your guild or group has a newer Guided. It shares only the version number.
- All three can be turned off in Settings.

### Changed
- Outside the written routes, quests in the same area are done in one loop with one trip back to hand them in. Travel is about 5 to 9% shorter in simulation.
- The zone bar at the top looks like the button it is.

### Fixed
- The zone bar counted another zone's quests when your chosen route was somewhere else.
- `/guided debug` showed the wrong version number.

## 1.1.0 (beta)

First public release.

### Added
- Written Horde routes from 1 to 60 for every Horde starting area.
- Horde dungeon trips, flights, zeppelins and boats.

### Changed
- Alliance routes planned again from 1 to 60, with about a third less travel in simulation.
- Experience from fights is estimated from how many monsters a quest needs.
- Characters who join late start at a chapter that fits their level. From 55, those who joined at 50 or later get the Mount Hyjal route.

### Fixed
- A class quest you've started is finished before the route moves on.
- Two follow-up quests were listed before the quests that unlock them.
- Quests whose goal has no known place are no longer suggested.

### Known
- The routes have been tested in simulation only.
