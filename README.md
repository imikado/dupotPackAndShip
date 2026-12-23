<div align="center">

<img src="icon.png" alt="Pack & Ship" width="128" />

# 📦 Pack & Ship

**A fast arcade warehouse game: grab the products off the shelves and fill every order before its timer runs out.**

<a href="https://dupot-org.itch.io/pack-ship"><img src="export/promo/pack_and_ship.gif" alt="Pack & Ship gameplay: Gordon takes products off the shelves, dashes across the warehouse and throws them into the boxes waiting on the conveyor belt" width="720" /></a>

*Run, dash and throw: the orders keep rolling in on the conveyor belt and the clock is ticking.*

Free · 1 player · Linux · Web · Made with Godot 4.7

**[▶ Play it now in your browser](https://dupot-org.itch.io/pack-ship)**

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org)
[![itch.io](https://img.shields.io/badge/itch.io-Play%20in%20browser-FA5C5C?logo=itchdotio&logoColor=white)](https://dupot-org.itch.io/pack-ship)
[![License: LGPL-2.1](https://img.shields.io/badge/License-LGPL--2.1-blue.svg)](LICENSE)

</div>

---

## 📖 About

Gordon the wolf works the night shift at the warehouse. Each box on the conveyor belt asks for its products: take them off the shelves and fill the box before its timer runs out. Miss one and you lose a heart. Lose three and the shift is over!

- 🏃 **Run, dash and throw**: carry one product at a time, dash across the floor, or hold the button to throw it straight into a box
- 🗄️ **Few products per cabinet**: 2 at the bottom, 1 at the top, run from row to row; when a product runs out, the T-Rex brings new crates and tosses them onto the shelves
- 🦖 **Canon Rex** fires every new order box onto the roller conveyor
- 📈 **6 levels** that speed up as you ship: more products per order, less time, a 4th product (headphones) with its own cabinet
- 🔥 **Combos and express**: ship in a row for x2, x3, x4 points, finish a box in half the time for an **EXPRESS** bonus
- 🎁 **Special boxes**: gold (fast, x3 points), fragile (don't throw in it!), giant (all 4 products)
- ☕ **Power-ups**: the T-Rex pushes his cart through the aisles and drops coffee (speed) or a clock (frozen timers), plus a rare extra heart
- 💧 **Warehouse trouble**: a sleepy sheep that naps in the aisles (go around it!) and pees on the floor (slippery!), broken shelves, rush hour and surprise double deliveries
- ⌨️ **Your keys, your way**: keyboard (AZERTY / QWERTY) or gamepad, every key can be changed and tested before playing
- 🏆 **High scores**, 3 difficulty levels, English and French

A remake of *Logistique en Folie*, an old Android game, starring Gordon from [Save the Sheep](https://github.com/imikado/dupotSaveTheSheep).

## 📸 Screenshots

<div align="center">

| In the warehouse | Throw it in the box | The T-Rex delivers coffee |
|:---:|:---:|:---:|
| ![Gordon fills the orders on the conveyor belt](export/screenshots/game.png) | ![Gordon throws a product into a box](export/screenshots/throw.png) | ![The T-Rex pushes a cart of coffee through an aisle](export/screenshots/trex.png) |

| A sheep naps in the way | Main menu | Controls and test area |
|:---:|:---:|:---:|
| ![The sheep from Save the Sheep sleeps in an aisle](export/screenshots/sheep.png) | ![Main menu](export/screenshots/menu.png) | ![Controls screen with its test area](export/screenshots/controls.png) |

| Stage 2: push the pallet jack | Full trucks leave | Your fleet is ready |
|:---:|:---:|:---:|
| ![Gordon pushes a loaded pallet jack at the loading dock](export/screenshots/push.png) | ![A full vehicle drives away from the loading dock](export/screenshots/depart.png) | ![Picking the fleet before loading](export/screenshots/fleet.png) |

| Stage 3: choose your driving order | Drive through the city | Deliver to the customers |
|:---:|:---:|:---:|
| ![Choosing the driving order of the vehicles](export/screenshots/order.png) | ![A delivery vehicle in the city streets](export/screenshots/city.png) | ![A parcel delivered to a customer](export/screenshots/delivery.png) |

</div>

## 🎮 Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | arrow keys or `W` `A` `S` `D` (`Z` `Q` `S` `D` on AZERTY) | d-pad / left stick |
| Take / put | `Space` or `E` | `A` |
| Dash | `Shift` or `C` | `B` / `RB` |
| Throw (hold to throw further) | `X` or `F` | `Y` / `LB` |
| Pause | `Esc` or `P` | `Start` |
| Sound on/off | `M` | |

After **PLAY**, the controls screen lets you change every key and button (saved for the next time) and try them with Gordon in the test area (**TEST**). The **AZERTY / QWERTY** button only renames the keys: they stay at the same place.

## 🚀 Play

### itch.io (browser)

Play it in your browser, no install needed: **[dupot-org.itch.io/pack-ship](https://dupot-org.itch.io/pack-ship)**

## 🛠️ Build from source

1. Install [Godot 4.7](https://godotengine.org/download).
2. Clone the repository:
   ```bash
   git clone https://github.com/imikado/dupotPackAndShip.git
   ```
3. Open `project.godot` in Godot and press **F5** to play.

The **HTML5** export preset is included in `export_presets.cfg`.

Helper scripts (set `GODOT` if Godot isn't in your `PATH`):

| Script | What it does |
|---|---|
| `./export_html5.sh` | Exports the web build to `export/html5` and zips it for itch.io |
| `./generate_itchio.sh` | Builds the itch.io cover, banner, embed background and `export/itchio/ITCHIO.md` from the screenshots (needs `python3-pil`) |
| `./generate_screenshots.sh` | Plays an automated run and regenerates the screenshots (`export/screenshots`) |
| `./generate_gif.sh` | Plays an automated run and regenerates the demo GIF (`export/promo`) (needs `ffmpeg`) |
| `tools/capture/capture.sh` | Does both from a single run |
| `python3 tools/icons/generate_icons.py` | Regenerates `icon.png` and `export/icons/*.png` |
| `python3 tools/warehouseSprites.py` | Regenerates the warehouse sprites |

## 🕹️ More from dupot.org

- **Save the Sheep**
- **Little Adventure**
- **Beat And Match To Pass**

See them all on [dupot.org](https://www.dupot.org/games.html).

## 🐛 Feedback

Found a bug or have an idea? [Open an issue](https://github.com/imikado/dupotPackAndShip/issues).

## 📜 License

This game is released under the [GNU LGPL v2.1](LICENSE).

---

<div align="center">

Made with ❤️ and [Godot Engine](https://godotengine.org) by [Michael Bertocchi](https://www.dupot.org/games.html) · [dupot.org](https://www.dupot.org)

</div>
