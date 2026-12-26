# Changelog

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
