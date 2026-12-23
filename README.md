<p align="center"><img src="docs/img/banner.jpg" alt="Twelve O'Clock: a rider holds a dirt bike in a near-vertical wheelie at night, with four more riders on dirt bikes and a quad wheelieing behind him" width="100%"></p>

<p align="center">
  <b>Slow, controlled wheelies for GTA VI story mode, all the way up.</b><br>
  Lift the front from walking pace, hold it where you want it, steer it, swerve it, and let it drop like a real bike.
</p>

<p align="center"><sub>A free, unofficial fan mod for single-player story mode. Not affiliated with or endorsed by Rockstar Games or Take-Two Interactive.</sub></p>

<p align="center">
  <a href="https://github.com/ywsav/twelve-oclock/releases/latest"><b>Download</b></a> &nbsp;·&nbsp;
  <a href="#install"><b>Install</b></a> &nbsp;·&nbsp;
  <a href="#how-to-ride"><b>How to ride</b></a> &nbsp;·&nbsp;
  <a href="#settings"><b>Settings</b></a> &nbsp;·&nbsp;
  <a href="CHANGELOG.md"><b>Changelog</b></a>
</p>

<p align="center">💬 Join my Discord: https://discord.gg/Pkmt8JjHfd</p>

## What it does

- **Wheelies at low speed.** Start one from about 2 mph instead of building up speed first.
- **It stays where you put it.** The stick sets the height, up to about 78°. Feather the gas without the front slamming down.
- **You can steer.** Carve turns with the front in the air.
- **Quick swerve.** Hold the horn and flick the stick to cut sideways, then flick back.
- **Real weight.** Let go of the stick and the gas and it drops on the game's own gravity.
- **Ride with a crew.** Up to six riders follow you, do their own wheelies and join in on yours. Pick who they are and what they ride.
- **Tune it yourself.** An in-game settings page, from one Strength switch down to single sliders.
- **Light on the game.** On foot or in a car, it only checks what you're riding four times a second.

## How to ride

| Do this | Controller | Keyboard |
| --- | --- | --- |
| **Lift the front** | Left stick back + RT / R2 | <kbd>W</kbd> + <kbd>Ctrl</kbd> |
| **Set the height** | How far back you pull the stick | Fixed height |
| **Steer** | Left stick left or right | <kbd>A</kbd> / <kbd>D</kbd> |
| **Swerve** | Hold the horn and flick the stick sideways | Horn + <kbd>A</kbd> / <kbd>D</kbd> |
| **Come down a little** | Tap LT / L2 | Tap <kbd>S</kbd> |
| **Natural drop** | Let go of the stick and the gas | Let go |
| **Drop it now** | Stick forward | Let go |

The swerve uses the game's own horn button, so it follows your button layout and leaves RB / R1 free.

**First time?** Roll at 5 to 10 mph, pull the stick all the way back and hold R2 a bit over half. Once it's up, change the height with the stick, not the gas. Swerves are safest between 10 and 25 mph.

By default, help fades out between 45 and 65 mph. Above that it's the game's own handling.

## What it works on

| Vehicle | What you get | Tried in the game? |
| --- | --- | --- |
| **Dirt bikes** (Sanchez, Manchez, Enduro) | Everything | Yes, tuned on the Sanchez |
| **Other motorcycles** | Everything | Not yet |
| **Quads** | Holds, steers and swerves a wheelie you start yourself | Yes |
| **BMX and bicycles** | Same as quads, with a softer hold | Not yet |
| **Cars** | Nothing. It leaves them alone | |

**Best played with adaptive triggers.** It was tuned on a controller with adaptive triggers and every trigger effect turned on. Other controllers use the same settings, but the gas may take a little more getting used to. The keyboard controls haven't been tried in the game yet.

## Install

**You need** your own copy of the game (build 1.0.2.1) and [VISE](https://github.com/letilav0/VISE). It was made and tested on VISE 0.9.8.

1. Download `Twelve-OClock-1.1.0.zip` from [the latest release](https://github.com/ywsav/twelve-oclock/releases/latest).
2. Copy the `scripts` folder from the zip into the folder that holds `vise.ini`. Merge it with the one that's there. Don't replace it.
3. Start the game. `vise.log` should say `Twelve O'Clock 1.1.0 | ready`.

> [!IMPORTANT]
> **Don't run it with another wheelie mod**, such as Better Wheels. They would fight over the same bike. Move the other script out of `scripts` first.

**To update,** copy the new files over the old ones. **To remove it,** delete `scripts/TwelveOClock.luau` and `scripts/lib/TwelveCrew.luau`.

## Settings

Press <kbd>F12</kbd>. On a controller, on a bike and nearly stopped: **hold D-pad down, then tap LB / L1**. Changes apply right away and are saved between sessions.

**In a hurry?** Set **Strength** to Light, Standard or Strong. Standard is how the mod was tuned.

| Setting | Standard | What it changes |
| --- | --- | --- |
| **Strength** | Standard | Height, lift, steering and swerve in one step |
| **Top Height** | 78° | How high the front goes at full stick, from 50° to 82° |
| **Lift Speed** | 100 | How fast the front comes up |
| **Natural Drop** | On | Let go and it falls on its own weight. Off, it sinks slowly |
| **Drop Weight** | 100 | How hard that fall starts |
| **Sink Off the Gas** | 100 | How fast it sinks off the gas with the stick still back |
| **Turning** | 100 | How sharply you can steer with the front up |
| **Swerve** | 100 | How sharp the swerve is. 0 turns it off |
| **Swerve Button** | Horn | Horn, or Handbrake (RB / R1). The handbrake also drops the wheelie if you don't steer |
| **Lean** | 10° | How far the bike leans into a turn |
| **Soft Power** | On | Eases the acceleration while you're up |
| **Help Fades From** | 45 mph | The speed where the game's own handling starts taking over |
| **Use It On** | All on | Turn it off for street bikes, quads or bicycles |

> [!IMPORTANT]
> **Hold the D-pad first, then tap LB / L1.** Other mods, such as Leonida and drug dealing mods, use the same buttons the other way round (LB / L1 first). In the wrong order you'll set off theirs, and this mod won't react.

### The crew

<img src="docs/img/crew-1.jpg" alt="In the game: a crew of five on dirt bikes and a quad, all in wheelies behind the player" width="100%">

Nobody loads until you call them. On a bike, **hold D-pad right, then tap LB / L1**, or pick **Call the Crew** in the Crew tab, then ride off. They pull up right behind you. Do it again to send them home.

| Setting | Choices |
| --- | --- |
| **Crew** | Street Riders, San4San, PTT Youngin$, M7, Guardia Brothers, La Polilla Negra, Final Chapter, Kingfishers, Kolt & Associates, or Mixed |
| **Bring Your Partner** | On or off. Jason or Lucia, whichever you aren't, rides next to you on the same bike as yours. It's the real one, so they have to be with you or close by. Only when the story has them free: during missions, or when they're away or busy, they stay put and just the crew comes |
| **Your Partner Rides** | Their Own Bike or On the Back (standard is their own bike). Change it any time while you ride, with or without a crew: they get on behind you, or onto a bike of their own. On their own bike, you can switch between Jason and Lucia while you ride: the crew stays, and whoever you leave keeps riding |
| **Partner From Anywhere** | On or off (standard is off). Experimental, so save first. Brings your partner over from wherever they are on the map |
| **Bikes** | Dirt Bikes, Dirt Bikes & Quads, Quads, Sport Bikes, Choppers, Street Mix, or Same as Mine |
| **Riders** | 0 to 6, plus your partner (standard is 3). More riders cost more frames |
| **Their Wheelies** | Chill, Normal or Nonstop |

They ride in a tight group around you and stop when you stop. You get a message when they're on the way and when they're all there, and a dot on the map for each one (**Show Them on the Map** turns that off). They go round traffic, get back on after a fall, sit out story missions, and go home if you walk away from your bike for over a minute.

**Restore Defaults** (Y / Triangle, or <kbd>F</kbd>) puts everything back to Standard. To change the menu's own buttons, edit `MENU_KEY` and `MENU_PAD` near the top of `scripts/TwelveOClock.luau`.

## Something wrong?

Set `LOG_RIDES = true` near the top of `scripts/TwelveOClock.luau`, do the wheelie again, close the game and copy `vise.log` **before you start it again**, because every launch replaces it. Then [open an issue](https://github.com/ywsav/twelve-oclock/issues) with your bike, your VISE version and the lines that start with `Twelve O'Clock`.

## Credits

Built on [VISE](https://github.com/letilav0/VISE) by letilav0, whose UI kit draws the settings page, with native declarations from [vi-natives](https://github.com/ragetools/vi-natives). Better Wheels showed which game controls to read. Written with help from Claude. Details are in [THIRD_PARTY.md](THIRD_PARTY.md).

## Not open source

**Copyright (c) 2026 ywsav. All rights reserved.** You can read the code here, but you don't have permission to reuse it. Play it for free, edit your own copy, and show it in videos. Please don't re-upload it, sell it, or put it in another mod or pack without written permission. The full terms are in [LICENSE](LICENSE).

Single-player only. No game files are included or replaced. Grand Theft Auto and related names are trademarks of their owners.
