# 🐉 Dragon Nest Tycoon

A Roblox tycoon about building your own dragon nest. Claim one of eight floating islands, hatch and breed dragons, and send your troops into the arena to fight mobs, mini bosses and a world boss with players from the whole server.

> 🚧 **In development.** This repository is public as a **portfolio** piece. See [License](#-license).

## 🎮 The game

The map is an **octagon** with eight player islands on its edges and the arena in the middle.

- **Your island.** Pick a free island from the menu. It is yours for the whole session, and you always respawn at its checkpoint.
- **Hatch and breed.** Eggs hatch into dragons of four basic elements: fire, water, air and earth. Breeding two dragons can produce hybrids (steam, lava, storm, mud...) and, rarely, light and dark dragons.
- **Elements matter.** Water beats fire, fire beats air, air beats earth, and earth beats water. Strong hits deal 1.5× damage and weak ones deal 0.75×.
- **Nest and troops.** Your nest keeps producing dragon troops. Troops attack the nearest target, or you can focus them on one target for a short time.
- **The arena.** Mobs spawn in front of every owned island, and other players can steal them. Mini bosses guard the vertices of the octagon, and a **world boss** appears in the center every 15–20 minutes. Rewards are split by each player's contribution.
- **Play together.** Parties of up to 4 players. Every friend in the server gives +5% gold, and every party member gives +1%.
- **Progress.** Gold comes in passively from your island and your dragons, and you spend it on upgrades. Progress is saved, including offline earnings (up to 8 hours).

## 🧱 Tech

| | |
|---|---|
| Language | Luau (strict-friendly, typed where it helps) |
| Tooling | [Rojo](https://rojo.space) to sync code into Roblox Studio, Git |
| Saving | [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (session locking), with separate **dev / prod / mock** databases |

### Architecture

- **The server decides everything.** The client only sends requests, such as "claim plot 3" or "save my settings". The server validates the type, range and rate of every request before applying it. Player data lives on the server and the client only reads it.
- **Services and controllers.** Server `Services` and client `Controllers` are loaded by a single bootstrap on each side, with an `Init` step (wiring) followed by a `Start` step (running).
- **OOP entity hierarchy.** It uses metatables: `Entity → Troop / Mob / MiniBoss → WorldBoss`. Damage, elements and boss contribution tracking live in the classes.
- **Data-driven design.** Species, breeding odds, mobs, economy and upgrades are plain tables in `src/shared/Data`. Balancing means editing numbers, not logic.
- **Layered save system:**
  - `DataConfig` chooses the environment.
  - `DataSource` opens the store.
  - `DataService` handles the player's session lifecycle.
  - `PlayerData` provides in-memory get/set/increment with change events.
  - Old saves are upgraded by migrations.
- **Code is logic, Studio is visuals.** Maps, islands and UI are built in the Studio editor. Code only finds pieces by name and applies rules. For example, a single island template is cloned onto every plot marker.

```
src/
├── first/      ReplicatedFirst: custom loading screen
├── shared/     Shared data tables (species, elements, economy...)
├── server/     Services, classes (Entity, Plot...), save system
└── client/     Controllers (menu, settings, input, rendering)
```

## 🗺️ Roadmap

- [x] Islands: claim, ownership, respawn at checkpoint
- [x] Main menu, island picker, settings (saved per player), loading screen
- [ ] Basic island: nest, first free egg, incubator, passive gold
- [ ] Island mobs and troops
- [ ] Economy and upgrades
- [ ] Arena: mini bosses and world boss
- [ ] Breeding
- [ ] Parties and social bonuses
- [ ] Monetization
- [ ] Onboarding and analytics

## 🙏 Credits

- **ProfileStore** by loleris, used for saving (Apache 2.0)
- **Realistic Sky** skybox by Xeksworld08 (Roblox Creator Store)

## 📜 License

**Copyright © 2026 Édimo Augusto. All rights reserved.**

This code is published so people can **see** it, as a portfolio piece. It is **not** open source.

- You may read and study the code here on GitHub.
- You may **not** copy, reuse, modify, redistribute or publish this code or game, in whole or in part, without written permission.
- **Pull requests are welcome.** They will be reviewed, and by submitting one you agree that your contribution can be used in this project.
- **Want to use some of the code?** Get in touch by opening an issue or contacting [@Edimarf09](https://github.com/Edimarf09). Permission may be granted case by case.

See [LICENSE](LICENSE) for the full terms. Third-party code keeps its own license: ProfileStore is under Apache 2.0, in [LICENSES/](LICENSES/).
