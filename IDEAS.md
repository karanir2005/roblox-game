# Runner game: ideas and roadmap

## Your ideas

Coins become the game's currency: players earn them by running and spend them between runs.

- **Timed powerups:** spend coins before a run. Examples: more green pads for a set time, or immunity to red hazards for a set time.
- **Permanent upgrades:** higher max health, slower drain, stronger green-pad regen.
- **Skins:** cosmetic characters and trails bought with coins.
- **Training area:** a separate place to practice or build stats without risking a run.
- **Robux purchases:** buy coin packs or upgrade boosts.

## More ideas

The ideas below fit the current game, which is a single-player runner with health, coins and green pads. Effort is a rough guess for one developer.

| Idea | What it does | Effort |
| --- | --- | --- |
| Coin magnet | Powerup that pulls nearby coins toward you for 10 seconds | Small |
| Double coins | Powerup that doubles coin pickup for one run | Small |
| Shield | One free hit absorbed, then it breaks | Small |
| Second chance | Spend coins to revive once at the spot you died | Medium |
| Daily reward | Coins for logging in each day, with a streak bonus | Medium |
| Daily challenges | Goals like 'collect 50 coins' or 'run 500 m' that pay coins | Medium |
| Saved progress | Save coins, best score and upgrades between sessions with DataStores | Medium |
| Global leaderboard | Best distance across all players | Medium |
| Themed zones | Track changes look and hazards every 1000 m (desert, ice, night) | Medium |
| New hazards | Moving blocks, swinging walls, ice floor, wind | Medium |
| Boss or chase | A wall or monster that chases you and speeds up if you slow down | Medium |
| Pets | A small follower that gives a perk, like auto-collecting coins | Medium |
| Multiplayer lanes | Each player gets their own track so friends can race | Large |
| Trails and effects | Cosmetic trails and death effects, bought or earned | Small |
| Sound and music | Coin ping, hit sound, jump sound, background music | Small |
| Mobile controls | Tap or swipe to steer, since touch steering is not built yet | Medium |

**Robux design notes:** sell coin packs and cosmetics, and keep powerups earnable with coins too. If Robux players clearly beat everyone else, free players leave. Roblox has rules for paid random rewards (loot boxes), so avoid them or check the policy first.

## Suggested build order

Save progress first, because the shop, upgrades and Robux purchases all need coins that persist between sessions.

1. **Saved progress:** save coins, best score and upgrades per player with DataStores.
2. **Coin shop screen:** a menu between runs that lists powerups and upgrades with prices.
3. **Permanent upgrades:** max health, drain and regen levels that cost more each level.
4. **Timed powerups:** magnet, shield, red-hazard immunity, extra green pads.
5. **Sound and polish:** audio and effects, since they make the game feel finished.
6. **Skins and trails:** cosmetics that use the same shop.
7. **Mobile controls:** tap or swipe steering before sharing the game widely.
8. **Robux purchases:** coin packs and cosmetics, added last once the economy is balanced.
9. **Training area:** a separate place or mode, after the main loop is solid.

**Already built:** auto-running, holes and solid or floor hazards, health that drains, green regen pads that get rarer over time, coins, speed that rises to 60, game-over screen, and a camera and UI that scale with the window.

**Open question:** should falling into a hole stay instant death, or cost health like the other hazards?
