<div align="center">

# Guided

**One clear leveling step at a time for World of Warcraft: Forever.**

[![Release](https://img.shields.io/github/v/release/SoftJazz1/Guided?label=download&color=69A7FF)](https://github.com/SoftJazz1/Guided/releases/latest)
![Game version](https://img.shields.io/badge/WoW%20Forever-1.60.1-F2B85A)
![Status](https://img.shields.io/badge/status-beta-42C993)

</div>

Guided reads your level, class, race and quests, then shows the next thing to do and how to get there. It has written routes from 1 to 60 for Alliance and Horde.

> [!NOTE]
> **This is a beta and playtesters are welcome.** The routes were tested by simulated characters playing from 1 to 60. Nobody has walked a whole route in the game yet.

![Guided's main window, arrow and target buttons](docs/images/targets.png)

| Routes | Dungeon trips | Settings |
|---|---|---|
| ![Choosing a route](docs/images/routes.png) | ![Choosing a dungeon trip](docs/images/dungeons.png) | ![Quest settings](docs/images/settings_quests.png) |

<sub>Pictures are drawn from the addon's code by a test tool. They are not in-game screenshots.</sub>

## Install

1. Close the game.
2. Download the **`Guided`** zip from the [latest Guided release](https://github.com/SoftJazz1/Guided/releases/latest). Want the AI chat too? Take the one ending in **`with-AI`** instead, not both.
3. Download **`QuestieDB-1.1.16-Forever.zip`** from the [QuestieDB release page](https://github.com/Questie/QuestieDB/releases/tag/v1.1.16). Guided reads its quest facts from it. You don't need Questie itself.
4. Unzip both into `World of Warcraft\_forever_\Interface\AddOns`, so you have a `Guided` folder and a `QuestieDB` folder there.
5. Start the game. On the character screen, open AddOns and check that both are ticked.

Close the game fully before you update, too. A `/reload` doesn't load new files.

## Features

- **Start at any level.** Guided finds the chapter that fits you, and catches up after dungeons, breaks or quests done out of order.
- **Planned routes** for each starting area, then shared chapters to 60, including Mount Hyjal and the Riverglades.
- **Dungeon trips** collect a dungeon's quests, lead you to the entrance, then to every hand-in.
- **Journeys:** the Onyxia and Molten Core attunements and the tier 0.5 set, quest by quest. Their quests are labelled wherever you meet one.
- **GuidedAI (optional, separate download):** chat with your own Claude or GPT from Guided's window. It knows your step and progress. [Read this first](#guidedai-optional-windows).
- **Movable arrow** in four sizes, with travel by foot, flight, boat and Hearthstone.
- **Target buttons** that target the monster or person you need and mark it with a star.
- **Flight points and town reminders:** vendor, repair, restock and train.
- **Shopping list:** what to buy at the auction house for the journey you're on, and nothing else.
- **Red dots** on the map and minimap where quest monsters spawn.
- **No mobs? Swap layers:** one click asks for an invite to another layer, then leaves the group again. It also shows which layer you're on.
- **Hunting facts:** your own drop rate and a respawn timer, measured while you play.
- **Play together:** two players in a group get one shared plan: same next step, a zone that suits you both, and it waits for whoever is behind. Turn it on for both, in Settings, Guidance. New, and only tested in simulation so far.
- **Update notices** when someone in your guild or group has a newer version.
- **Optional extras**, off at first: auto-accept for the quests Guided suggests, auto-hand-in, glowing quest goals and nameplate tags. Guided never picks a reward for you.
- **Readable:** compact mode, text sizes, high contrast and three amounts of text.

## GuidedAI (optional, Windows)

GuidedAI is only in the **`with-AI`** zip. The normal Guided zip has none of it: no button, no helper.

> [!IMPORTANT]
> **Read this before you use GuidedAI.** It is a fan project, not made, endorsed or approved by Blizzard, Anthropic or OpenAI. We found no Blizzard rule that names helpers like this one, for or against. Blizzard's license agreement does bar unapproved programs that read information from the game, and Blizzard decides what that covers. We think the risk is low, but action against your account is possible. If that worries you, use the normal version.

| What it does | What it never does |
|---|---|
| Draws your message as tiny, almost black dots in the top-left corner of the game, and reads only that corner | Press keys, move the mouse or play for you |
| Sends your question, level, race, class, place, quest log and progress to your own Claude or GPT | Send your character's name |
| Passes the answer to the game with tiny empty files in `Guided\GuidedAI\signals`. Nothing is added to AddOns outside the Guided folder | Read or change the game's memory or connection |
| When you press **Update**, downloads the newest version from this page, checks it and installs it in `AddOns\Guided` | Install anything on its own. It only checks this page for a newer version every 30 minutes and tells you |
| When you press **Set up Claude**, runs Anthropic's own installer and sign-in in a separate window | See your password |
| Lets the AI search the web and use Guided's quest and item facts | Let the AI run programs, change files, open your other files or use your connected accounts |

**Setup**

1. Install one of these, or both, and sign in with your own plan:
   - **Claude:** Claude Code and a paid Claude plan. The Claude desktop app alone isn't enough. Press **Set up Claude** in GuidedAI's window (step 2), or [install it yourself](https://code.claude.com/docs/en/setup). If you set an `ANTHROPIC_API_KEY` yourself, it bills that instead of your plan.
   - **GPT:** the [Codex](https://openai.com/codex) app or command-line tool, with your ChatGPT account.

   Questions count toward that plan's normal limits.
2. Open `Interface\AddOns\Guided\GuidedAI` and double-click **Start GuidedAI**. Its window shows what's connected; minimize it while you play. It can also start with Windows, if you switch that on. Its **Update** button gets the newest version of both Guided and GuidedAI from this page.
3. Quit the game completely and start it again. Play in windowed or borderless mode.
4. In Guided's Settings, AI Assistant, you can pick who answers. With only one installed, that one does.

**To remove it:** switch off **Start with Windows** if it's on, close GuidedAI, install the normal Guided zip, then delete the `Guided\GuidedAI` folder in AddOns and `%LOCALAPPDATA%\GuidedAI`.

The link is adapted from [WoW AI](https://github.com/chelinho139/wow-ai) by chelinho139 (MIT license, included). Where gear comes from is taken from the [WoWSims Forever](https://github.com/wowsims/forever) database (MIT license, included). Your own QuestieDB adds quest rewards, vendors and more on your PC.

## Commands

`/guided` opens or closes the window. Useful extras:

| Command | What it does |
|---|---|
| `/guided lost` | Works out where you are and what to do |
| `/guided routes` | Choose a route, a dungeon or a journey |
| `/guided skip` | Skip this step |
| `/guided compact` | Switch to the small window |
| `/guided settings` | Open the settings |
| `/guided debug` | Make a report to paste into an issue |
| `/guided help` | Help |

## Report a problem

[Open an issue](https://github.com/SoftJazz1/Guided/issues/new/choose) with the quest name and a screenshot. The `/guided debug` report helps too; it leaves out your name, realm and account. Check your screenshot for character names and chat before you post it.

## Known limits

- **The Horde routes have only been simulated.** Horde feedback is especially useful.
- The arrow is a straight line. It can't see hills, water, walls or floors.
- Routes use quests up to four levels above you. If your class struggles alone, lower the limit in Settings, Quests.
- A few quests in the data may not exist in the game. Use More, then "It isn't here".
- You may have to hunt a little near 60 if quests take fewer fights than planned.
- No routes inside dungeons.
- One gear list so far: rogue, Hemorrhage, for level 60 before raids. Other classes have none yet.
- English only. Quest and character names follow the game's language.

## Credits

- **Quest facts:** [QuestieDB](https://github.com/Questie/QuestieDB) by the Questie team, a separate addon that isn't included here. The routes were planned with its data.
- **Some task places:** player recordings on [foreverdb.net](https://foreverdb.net).
- **Planning references:** the RestedXP guides, for which zones suit which levels, and the player-made "Free Guides" Riverglades pack, which also supplied some map locations. None of their guide text is included.
- **Font:** [Inter](https://github.com/rsms/inter), under the [SIL Open Font License](Guided/Media/Fonts/Inter-LICENSE.txt).

Guided is a fan project. It isn't affiliated with or endorsed by Blizzard Entertainment.

## License

No license has been chosen yet, so all rights are reserved. You're welcome to download Guided, play with it and report problems. The Inter font keeps its own license.

---

<sub>Guided was developed with the help of [Claude Code](https://claude.com/claude-code).</sub>
