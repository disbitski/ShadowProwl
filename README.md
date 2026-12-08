<div align="center">

# ShadowProwl

**Your own stealth bar for feral druids in World of Warcraft: Forever, guarded by black lion statues.**

![The Watchers of the Dusk Trail](docs/lions.png)

Prowl in Cat Form and your main action bar switches to a dedicated stealth page. The bar sinks into a cold black shadow, and the lion statues at either end of the bar open glowing red eyes.
Leave stealth and everything snaps back instantly, **even in combat**.

</div>

---

## The Legend of the Dusk Trail

> *"Walk where the light forgets to look, little one. The Mane will walk beside you."*
> — Grandmother Dawnhoof

**Our Hero** of the Dawnhoof clan was born on a moonless night in Mulgore. The elders still argue about it. No stars were out, and the only light in the birthing tent came from an ember that would not go out. When the shaman painted the newborn calf with red ochre, the paint didn't stay as one mark. It ran into three slashes across his cheek, like the swipe of a great claw.

The elders called it an omen. His grandmother called it a name.

When Our Hero came of age, he went to Moonglade to seek the Earth Mother's blessing and learn the forms of the wild. Most young druids come home with the spirit of a tawny plains cat. Our Hero came home with **Shadowmane**: an ancient black lion with a silver mane and horns like a bull of the high plains. It is a hunting spirit older than Thunder Bluff, and it walks only with those who are willing to disappear.

Shadowmane gave him two gifts. The first was the shape of a black lion with a silver mane and blood-red war paint. The second was a warning: *"Every hunter who walks unseen is also unwatched. I will be your watchers."*

So the elders of the Dawnhoof clan carved two guardians from obsidian taken from the old volcanic beds near Stonetalon. They called them **the Watchers of the Dusk Trail**. They are snarling lions with silver stone manes, maroon horns and the three red slashes on their cheeks. One claw of each is hooked over the edge of the path, as if to say *this far, and no further.* Wherever Our Hero goes, the Watchers stand at the edges of his hunt.

Most days they are only stone.

When Our Hero drops low and slips into the shadows, the Watchers wake up. The world around his hands goes dark and cold. Red light burns in the Watchers' eyes as Shadowmane looks out through them. They stay watchful until the moment his claws find their mark. Then the shadow breaks, the light comes back, and the Watchers go back to being stone. They keep waiting for the next hunt.

*Hunt unseen. You are never unwatched.*

---

## Features

- **A real stealth bar for druids.** Going into Prowl switches your main action bar to a page you choose (bar 3 by default). Your keybinds stay the same, but they fire your stealth abilities (Pounce, Ravage, Shred, Dash...).
- **Instant return, even in combat.** As soon as stealth breaks, including when your opener pulls you into combat, the bar snaps back to your normal cat bar. The swap runs in Blizzard's secure environment, so the game never blocks it.
- **The Shadow:** while you prowl, the bar gets
  - a cool, blue-black shadow around it
  - icons dimmed with a shadow that is darker at the bottom
  - blood-red button rims
  - crimson "war-paint" glow lines that slowly pulse
  - a dark bar frame
- **The Watchers:** your action bar's end caps are replaced with black lion statues. While you prowl they fall into shadow and their eyes glow red.
- **Blizzard's own paging still works.** The addon only adds its override while you are stealthed. Cat, Bear and other form bars keep working normally underneath.
- No libraries, no dependencies, a single Lua file. Settings are saved per character.

## Screenshots

### Stone at rest
*Out of stealth, the Watchers are just obsidian and silver, keeping their vigil at either end of the bar.*

![Normal](docs/normal.jpg)

### The Watchers wake
*Our Hero drops into Prowl. The bar sinks into shadow, the stealth page takes over (note the **3**), and Shadowmane looks out through the Watchers' burning red eyes.*

![Prowling](docs/prowl.jpg)

| Stone at rest | The Watchers wake |
|---|---|
| ![Watcher at rest](docs/watcher-normal.jpg) | ![Watcher awake](docs/watcher-prowl.jpg) |

## Installation

1. Download the latest zip from the [**Releases**](../../releases) page, or click **Code → Download ZIP**.
2. Extract it into the `Interface\AddOns` folder of your WoW: Forever install. The folder must be named exactly **`ShadowProwl`**. If you used *Download ZIP*, rename `ShadowProwl-main` to `ShadowProwl`.
3. Restart the game or type `/reload`, and make sure **ShadowProwl** is enabled in your AddOns list.

## Setting up your stealth bar

1. Shift into Cat Form and **Prowl**.
2. Your main bar now shows bar 3 and the page number next to it reads **3**.
3. Drag your stealth abilities onto the bar. Anything you place while prowling goes into bar 3.
4. Leave stealth and your normal cat bar comes back. That's it.

> **Heads-up:** bar 3 uses the same slots as Blizzard's right-side bar (*Action Bar 4* in Edit Mode). If you have that bar turned on, your stealth abilities will show up there too. You can pick a different page with `/sprowl page <n>`.

## Commands

| Command | What it does |
|---|---|
| `/sprowl` | Lists all commands |
| `/sprowl test` | Shows the prowl look for 6 seconds (the bar doesn't swap) |
| `/sprowl page <1-10>` | Picks which page to show while prowling (default **3**) |
| `/sprowl swap` | Turns the bar swap on or off |
| `/sprowl fx` | Turns the shadow look on or off |
| `/sprowl shade <0-80>` | Sets how dark the icons get (default **40**) |
| `/sprowl pulse` | Turns the breathing crimson glow on or off |
| `/sprowl label` | Shows or hides a small "PROWLING" tag above the bar |
| `/sprowl lions` | Turns the Watchers on or off (off brings back Blizzard's end caps) |
| `/sprowl lionsize <50-300>` | Sets the lion size as a % of the original end caps (default **140**) |
| `/sprowl lionpos <x> <y>` | Nudges both lions (x+ moves them toward the bar; `0 0` resets) |
| `/sprowl status` | Shows your current settings |

`/shadowprowl` works too.

## Compatibility

- **Game:** World of Warcraft: Forever (Interface `16001`).
- **Class:** Druid. The addon stays dormant on other characters (rogues already get a stealth bar from Blizzard).
- **Action bars:** made for Blizzard's default main action bar. It works fine alongside frame movers like **MoveAny**. Addons that *replace* the main bar entirely (Bartender, Dominos, ElvUI action bars) use their own buttons, so the swap and visuals won't attach to them. Use their built-in stance paging instead.

## How it works (for the curious)

Blizzard's main action buttons check for an `actionpage` attribute **on the button itself** before using the page their bar sets. That page is where Blizzard puts your cat-form bar. ShadowProwl registers a secure state driver on the condition

```
[overridebar][vehicleui][possessbar] off; [stealth,form] on; off
```

While the driver reports `on`, a secure snippet sets `actionpage` on `ActionButton1-12`. When it reports `off`, the snippet clears it. Because this runs in the restricted secure environment, it isn't blocked in combat. Clearing the attribute hands control straight back to Blizzard's own paging. The visuals are plain, non-secure textures. The secure handler triggers them through `CallMethod`, so they always match the bar.

## Art

The lion statues and other textures are generated by code. See [tools/](tools/README.md) to re-render or tweak them.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Credits

Created by [Dave Isbitski](https://github.com/disbitski) in collaboration with Claude Opus 5.5 and Cowork.

- **Dave:** addon concept, gameplay requirements, art direction, and in-game testing and review.
- **Claude:** AI-assisted Lua implementation, procedural artwork, and documentation.

## License

[MIT](LICENSE). Use it, fork it, and give your own druid some guardians.
