# Skip Silence for REX Player & mpvRx

One-tap silence skipping for lecture videos on Android. This small script speeds playback through silent pauses and drops back to **your** watching speed the moment someone starts talking, so you save time without missing a word.

Made for **REX Player** and **mpvRx**. Created and used on a Samsung Galaxy Tab S7 FE for class lectures watched at fast speeds. (For me, usually around 2.5x speed.)

**Update: From "REX Player v6.1.0" version, it supports auto "skip-silence" in their own internal settings.**

---

## Contents

- [What you get](#what-you-get)
- [What's in this repo](#whats-in-this-repo)
- [Requirements](#requirements)
- [Installation](#installation)
- [Using it](#using-it)
- [Sensitivity modes](#sensitivity-modes)
- [Pop-up looks](#pop-up-looks)
- [Tips for best results](#tips-for-best-results)
- [Settings you can tweak](#settings-you-can-tweak)
- [How it works](#how-it-works)
- [Good to know](#good-to-know)
- [Troubleshooting](#troubleshooting)
- [Removing](#removing)
- [Tested on](#tested-on)
- [Credits](#credits)
- [Disclaimer](#disclaimer)

---

## What you get

- **A real on-screen button.** Tap to turn it ON or OFF. Long-press to change sensitivity.
- **A colour status light** on the video, so you always know what it is doing.
- **Three sensitivity modes:** Gentle, Balanced and Aggressive.
- **Pop-ups you can actually read.** The script draws its own pop-up messages, so they stay readable even on bright or all-white pictures. Choose from five looks.
- **Your speed stays yours.** After every pause it returns to the speed you were using.
- **It remembers** your ON/OFF choice, sensitivity and pop-up look between videos.
- **Safety built in.** Speed is restored whenever you pause, seek, leave a video or switch it off. A wrongly saved speed is repaired automatically.
- **Noisy-room helper.** If it hears no pauses at all for a while, it raises sensitivity by itself.
- **No changes to your videos.** Nothing is cut, converted or re-encoded.

---

## What's in this repo

| File | What it does |
|---|---|
| `skipsilence.lua` | The script that does all the work. |
| `skipsilence_button_one_button.xml` | **Button setup A:** one "Skip Silence" button. You pick the pop-up look by a number. |
| `skipsilence_button_two_buttons.xml` | **Button setup B:** the "Skip Silence" button plus a second "Pop-up Look" button for flipping through the looks. |

You need the script and **one** of the two button files (not both). Not sure which? Start with setup B, so you can try the looks. Once you've picked a favourite you can delete the extra button and nothing changes, because your choice is remembered.

---

## Requirements

- An Android device
- **REX Player** or **mpvRx** (a version that supports Lua scripts and custom buttons)
- Any file manager (for example, your default file manager will do just fine)

The players already include the mpv engine this script needs (mpv 0.36 or newer).

---

## Installation

Take your time with the first setup. It only has to be done once.

### Step 1: Download the files

Open each file in this repo on your phone or tablet and use the download icon at the top right of the file viewer. You need:

- `skipsilence.lua`
- **one** button file: `skipsilence_button_one_button.xml` or `skipsilence_button_two_buttons.xml`

The files go to your **Downloads** folder. Please keep the names exactly as they are. If your browser added `.txt` at the end (for example `skipsilence.lua.txt`), rename the file and remove the extra `.txt`. This is very important.

### Step 2: Put the script in a folder

1. Open your file manager and go to **Internal storage**.
2. Create a folder named `mpv`.
3. Inside it, create a folder named `scripts` (all lowercase).
4. Move `skipsilence.lua` into `mpv/scripts/`.
5. Optional: Move your downloaded `custom button file` into `mpv/` (So you can always find this easily).

### Step 3: Set up your player

#### Option A: REX Player

1. Open REX Player, then go to **Settings, then Advanced**.
2. Tap **Pick configuration storage location**, choose the `mpv` folder and allow access.
3. Turn **Enable Lua Scripts** ON.
4. Tap **Manage Lua Scripts** and tick `skipsilence.lua`. Be careful: New scripts are not ticked automatically, so don't skip this.

#### Option B: mpvRx

1. Open mpvRx, then go to **Settings, then Advanced**.
2. Tap **Pick configuration storage location**, choose the `mpv` folder and allow access.
3. Find the **Scripts (Lua / JS)** section. Can't see it? Use the search icon in Settings and type "scripts".
4. Turn **Enable scripts** ON.
5. Tap **Manage scripts** and tick `skipsilence.lua`.
6. (Optional) Go to **Settings, then Player**, and check that **Action feedback pills** is ON. The script draws its own pop-ups by default, so this is only needed for the player's own pop-up (look 0, see [Pop-up looks](#pop-up-looks)). It also works as a backup.

Menu names can differ slightly between versions. If you can't find something, use the search icon in the player's Settings.

### Step 4: Add the button

1. In the same Advanced settings, open **Custom Lua Buttons** (REX Player) or **Custom buttons** (mpvRx).
2. Go to **Import / Export** section, then **Import**.
3. Pick the button file you downloaded and import it.
4. Check that a button called **Skip Silence** now appears in a slot on the **right side** (the first right-side slot). With setup B you also get a **Pop-up Look** button in the next slot.

**Slot already taken?** The import screen warns you before replacing anything. You can also open the XML file in a text editor and change the number in `slot="4"` to 5, 6 or 7 (slots 0 to 3 are on the left side). With setup B, the second button uses slot 5, so change that one too if needed.


**Where do the buttons appear?**

- REX Player: on the right edge, slightly below the middle. They hide together with the other controls.
- mpvRx: at the bottom right, just above the seekbar.

### Step 5: Quick test (about 3 minutes)

1. **Close the video player completely and open it again.** The player loads scripts each time it starts.
2. Play a lecture at your usual speed. Tap the screen so the controls show.
3. Tap **Skip Silence**. You should see a pop-up message and a green **SKIP ON** label, which shrinks to a small green dot after a few seconds.
4. Wait for a pause in the lecture. The dot should turn **amber** and show **SKIPPING speed**, then go back to green when the speaker talks again.
5. Long-press the button. A pop-up confirms the new sensitivity.
6. Tap once more to switch it OFF. A red **SKIP OFF** label shows briefly.

If all of that happened, you're done. Next, pick a pop-up look you like in [Pop-up looks](#pop-up-looks).

---

## Using it

| Action | What happens |
|---|---|
| **Tap** Skip Silence | Turns Skip Silence ON or OFF |
| **Long-press** Skip Silence | Cycles sensitivity: Gentle, Balanced, Aggressive, and back to Gentle |
| **Long-press while OFF** | Turns it ON (so the button always does something) |
| **Tap** Pop-up Look (setup B only) | Shows the next pop-up look and remembers it |

### The status light

The light is drawn on the video itself, so it stays visible even when the player controls are hidden.

| Light | Meaning |
|---|---|
| 🟢 Small green dot | ON and listening |
| 🟠 Amber dot with "SKIPPING speed" | A pause is being skipped right now |
| 🔴 Red "SKIP OFF" (shown briefly) | You just switched it OFF |

Your ON/OFF choice, sensitivity and pop-up look are remembered, even after you close the app.

---

## Sensitivity modes

| Mode | Best for |
|---|---|
| **Gentle** | Quiet or soft-spoken recordings, or if you want only the clearly long pauses removed. The safest mode. |
| **Balanced** | A good starting point for most videos. |
| **Aggressive** | Clean, reasonably loud audio, or if you want even short pauses squeezed out. NOT for very quiet recordings, where soft speech can be mistaken for silence. |

The exact numbers behind each mode are at the top of the script, so you can tune them to taste.

---

## Pop-up looks

The small messages that appear when you switch Skip Silence on or off, or change sensitivity, are drawn by the script itself. The player's own pop-up is plain white text, which can disappear on a bright or white picture, so you get five looks to choose from.

| Number | Look | What it is |
|---|---|---|
| **1** | Light | White frosted glass, with text in an accent colour. (the default) |
| **2** | Light detail | Light, plus a status dot and colour-coded sensitivity bars. |
| **3** | Dark detail | Dark frosted glass, plus a status dot and sensitivity bars. |
| **4** | Halo | No box, just white text floating in a soft dark glow. |
| **5** | Dark | Dark frosted glass with white text. |
| **0** | The player's own pop-up | Exactly how it was before. Set in the script (see `toast_style` below). |

**Which one for which video?** On bright or all-white lecture videos, the dark looks (**3** and **5**) and Halo (**4**) stand out the most. On dark or colourful pictures, any look works, and the Light looks (**1** and **2**) are especially neat. So, I made neat and elegant “Light” as the default which you can change as you wish.

### Choosing your look with setup A (one button)

The look is a single number written inside the button. Open `skipsilence_button_one_button.xml` in a text editor and find the **first** command (the tap action). Change only the number in quotes at its very end:

`mp.commandv("script-message", "skipsilence-toggle", "one-button", "1")`

Replace this `1` with a number from 1 to 5. Keep the quotes exactly as they are. Then save, **import the file again**, and tap the button once. That tap also switches Skip Silence on or off, so tap again if you want it back the way it was.

The long-press command needs no number. It remembers the one from your last tap. You can also edit the same number in the button's tap action inside the player's custom buttons screen.

### Choosing your look with setup B (two buttons)

Tap the **Pop-up Look** button. Each tap shows the next look and names it (for example "Look 3/5 - Dark detail"). The order is 1, 2, 3, 4, 5, and then back to 1. The look you stop on is remembered for next time. Once you're happy, you can delete the Pop-up Look button.

### A few things to know

- The setup A number wins. With setup A, the Pop-up Look button (if you still have one) is ignored.
- A look you chose with a button is remembered and takes over from the `toast_style` setting in the script.
- To fine-tune colour, position, size and duration, see [Settings you can tweak](#settings-you-can-tweak).

---

## Tips for best results

1. **Set your normal watching speed first**, then switch Skip Silence on.
2. **Start with Balanced.** Watch the light during the first few pauses. If it turns amber, it's working.
3. **The light never turns amber, but the speaker clearly pauses?** The room is probably noisy. Long-press once to go more sensitive. (The script also tries this by itself after a while.)
4. **Speech sounds hurried, or the first word after a pause gets clipped?** Long-press to go back to a gentler mode. Very quiet recordings are the usual cause, and Gentle is the best fit for them.
5. **Leave it ON for lectures; and OFF for movies or music.** It remembers your choice, so check the indicator light when you start something new.
6. **Avoid opening the speed menu, or tapping "Make default", while the light is amber.** The speed shown at that moment is a temporary boost. The script repairs leftover boosted speeds, but it's better not to save one in the first place.
7. **Speed number on screen changing too often?** Open the script's settings and set `speed_steps` to `1` for the calmest behaviour.
8. **Video stutters during a skip?** Lower `max_speed` (for example to `5`).
9. **Light too distracting?** Make it smaller or move it with the `badge_` settings, or turn it off with `badge = false`. The pop-up messages keep working.
10. **Pop-ups hard to see on a white video background?** Choose look 3, 4 or 5. See [Pop-up looks](#pop-up-looks).
11. **Screen recordings, slides and whiteboard lectures** work especially well, because there is usually plenty of true silence between explanations.

---

## Settings you can tweak

Everything lives in the **settings block at the top of `skipsilence.lua`**. To change a setting, open the script from the player's scripts list (tap the pencil icon), edit the value, save, then close and reopen the video. Keep the commas and quote marks.

| Setting | What it does |
|---|---|
| `start_on` | Whether it starts ON the very first time. After that it remembers your last choice. |
| `remember_state` | Remember ON/OFF, sensitivity and pop-up look between videos. |
| `default_preset` | Starting sensitivity: 1 = Gentle, 2 = Balanced, 3 = Aggressive. |
| `usual_speed` | Your normal watching speed. Only used as a safety net to repair a wrongly saved speed. It never forces your speed. |
| `max_speed` | The highest speed ever used inside a pause. |
| `speed_steps` | How many speed changes it uses to reach top speed. 1 = one jump (calmest speed number). |
| `detect_highpass` | Ignores low rumble (fans, hum, table bumps) when deciding what counts as quiet. Only affects detection, never the sound you hear. 0 = off. |
| `badge`, `badge_y`, `badge_x_margin`, `badge_size` | Status light on/off, position and size. |
| `toast` | Pop-up messages on/off. |
| `toast_style` | The pop-up look to use the first time, as a number from 0 to 5 (see [Pop-up looks](#pop-up-looks)). A look chosen with a button is remembered and takes over. |
| `toast_accent` | Text colour of the Light looks, written as `#RRGGBB`. |
| `toast_y` | Pop-up position from top to bottom (0.0 = top, 1.0 = bottom). |
| `toast_size` | Pop-up text size. |
| `toast_secs` | How long a pop-up stays on screen, in seconds. |
| `toast_bold` | `true` for bolder pop-up text. |
| `auto_assist_secs` | Raise sensitivity automatically if no pause is heard for this many seconds. 0 = never. |
| `debug` | Leave this as `false`. |

The three sensitivity modes are defined in the `PRESETS` list just below. Each one sets how quiet counts as silence, how long it must last, and how fast and how high the speed climbs.

---

## How it works

1. A silence detector (a standard audio filter built into the player's engine) listens for quiet moments in the audio.
2. When a pause is confirmed, playback speed is raised smoothly, up to a limit.
3. The moment speech returns, your original speed is restored.

The detector works on a hidden copy of the audio, so the sound you hear is never altered. Your video files are never modified.

---

## Good to know

- **The speed number on the player changes briefly during a pause.** That is how this method works: it speeds through silence rather than cutting it out. Some players (such as Next Player) remove silent audio directly, so their speed never changes. The engine behind REX Player and mpvRx can't do that, which is why this script uses a speed boost instead. `speed_steps` keeps the changes to a minimum.
- **It only works on videos that have an audio track.**
- **How much time you save depends on the lecture.** More pauses means more saved time.
- **After you seek or open a video, it waits a fraction of a second** before skipping. This avoids false skips caused by the detector re-reading a bit of audio.
- **Safety net:** a single skip can never last longer than 30 seconds. If anything unexpected happens, speed returns to normal.
- **Pop-up messages are drawn by the script**, so they look the same in REX Player and mpvRx. If drawing ever fails, it quietly falls back to the player's own pop-up so you never miss a message.
- **Your choices are saved inside the player's own storage**, not in your video folders. Clearing the player's data resets them.
- **Portrait mode** works, but landscape is recommended.

---

## Troubleshooting

**The button doesn't appear.**
Lua scripts may be switched off, or the import didn't finish. Also tap the screen: in REX Player the buttons hide along with the controls.

**I tap the button and nothing happens, with no pop-up.**
The script isn't loaded. Check that it is ticked in the scripts list, that it sits in `mpv/scripts/`, and that the file is named `skipsilence.lua`. Then close the video and open it again.

**The script doesn't show up in the scripts list.**
Make sure it is inside a folder named `scripts` within the folder you picked, and pick the folder again if needed.

**There are no pop-up messages.**
Check that `toast` is set to `true` in the script. If you set the look to 0 (the player's own pop-up) in mpvRx, also make sure **Action feedback pills** is ON in the Player settings. Trying look 5 is a good quick test.

**I changed the number in the one-button file, but the look didn't change.**
Import the file again (it replaces the old button), then tap the button once. Make sure you changed only the number inside the quotes at the end of the first command. Try turning off and then on "Skip Silence" mode.

**The Pop-up Look button doesn't do anything.**
If you currently use setup A with one button, this is expected: the number in the button wins and the Pop-up Look button is ignored. Delete it. If you use setup B with two buttons, check that the script is ticked and loaded, then close the video player and open it again.

**I imported both button files.**
Use only one. Setup B's extra Pop-up Look button does nothing in setup A, so delete that extra button from the custom buttons setting screen.

**The pop-up is too big, too small, or in the way.**
Adjust `toast_size` and `toast_y` in the script.

**The light doesn't show, but the pop-ups do.**
The video overlay isn't being drawn in that player. Everything else still works, so rely on the pop-ups.

**The light never turns amber.**
The audio may be noisy, or the video may truly have no pauses. Long-press for a more sensitive mode.

**It speeds up during speech, or skips everything.**
Long-press to a gentler mode. This mostly happens with very quiet recordings, especially in Aggressive mode.

**The video stutters while skipping.**
Your device is probably struggling at high speeds. Lower `max_speed` (for example to `5`).

**A video opens at a strange speed.**
The script repairs this within about a second. You can also set your speed again by hand.

**My changes to the script don't seem to apply.**
Close the video player completely and open it again. Scripts are loaded when the player starts.

---

## Removing

**Remove:** untick `skipsilence.lua` in the scripts list (or delete it from the folder), and delete the "Skip Silence" button (and the "Pop-up Look" button, if you have it) in the custom buttons screen.

---

## Tested on

- **Real-world use:** a Samsung Galaxy Tab S7 FE with REX Player, watching class lectures at fast speeds.
- **Lab testing:** a desktop mpv 0.37 setup that uses the same Lua version and audio filter engine as the Android players. Test lectures with known speech and silence were used, with clean, noisy and quiet recordings. Speech stayed within about 1 to 2% of the untouched audio, with no clicks or glitches, from 1x up to 3x speed. Pausing, seeking, changing speed, switching the script off mid-skip and quitting mid-skip were all checked. The five pop-up looks were checked over black and pure-white backgrounds, including remembering your look between videos.
- **mpvRx:** it uses the same script and button system, so it should behave the same way, but it has had less real-world use than REX Player. If something differs, please open an issue.

---

## Credits

- The idea of detecting silence with an audio filter and speeding through it is inspired by the open-source [mpv-skipsilence](https://github.com/ferreum/mpv-skipsilence) script by ferreum.
- Built on [mpv](https://mpv.io), the engine that REX Player and mpvRx are based on.

---

## Disclaimer

Free to use and tweak for personal use. Provided as is, with no warranty. This project is not affiliated with REX Player, mpvRx or mpv.

Found a bug or have an idea? Feel free to open an issue.
