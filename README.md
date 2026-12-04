# Skip Silence for REX Player & mpvRx

One-tap silence skipping for videos on Android. This script speeds playback through silent pauses and drops back to **your** watching speed the moment someone starts talking, so you save time without missing a word.

Made for **REX Player** and **mpvRx**. Created and used on a Samsung Tab S7 FE for class lectures watched at fast speeds (For me, usually at 2.5x speed).

---

## Contents

- [What you get](#what-you-get)
- [What's in this repo](#whats-in-this-repo)
- [Requirements](#requirements)
- [Installation](#installation)
- [Using it](#using-it)
- [Sensitivity modes](#sensitivity-modes)
- [Choosing a pop-up look (optional)](#choosing-a-pop-up-look-optional)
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
- **Pop-ups you can actually read.** The script draws its own pop-up messages on the video, so they stay readable even on bright or all-white pictures. Pick the look you like.
- **Your speed stays yours.** After every pause it returns to the speed you were using.
- **It remembers** your ON/OFF choice and sensitivity between videos.
- **Safety built in.** Speed is restored whenever you pause, seek, leave a video or switch it off. A wrongly saved speed is repaired automatically.
- **Noisy-room helper.** If it hears no pauses at all for a while, it raises sensitivity by itself.
- **No changes to your videos.** Nothing is cut, converted or re-encoded.

---

## What's in this repo

| File | What it does |
|---|---|
| `skipsilence.lua` | The script that does all the work. |
| `skipsilence_button.xml` | A ready-made "Skip Silence" button you can import into the player. |
| `skipsilence_button_with_look_preview.xml` | Optional. The same Skip Silence button plus a second "Pop-up Look" button for trying out the pop-up styles. |

---

## Requirements

- A device which supports any mpv player
- **REX Player** or **mpvRx** (or, an app which version that supports Lua scripts and custom buttons)
- Any file manager (Default will do just fine)

The players already include the mpv engine this script needs (mpv 0.36 or newer).

---

## Installation

Take your time with the first setup. It only has to be done once.

### Step 1: Download the two files

Open each file in this repo on your phone or tablet and use the download icon at the top right of the file viewer. The files go to your **Downloads** folder.

Please keep the names exactly as they are: `skipsilence.lua` and `skipsilence_button.xml` / `skipsilence_button_with_look_preview.xml`. If your browser added `.txt` at the end (for example `skipsilence.lua.txt`), rename the file and remove the extra `.txt`.

### Step 2: Put the script in a folder

1. Open your file manager and go to **Internal storage**.
2. Create a folder named `mpv`.
3. Inside it, create a folder named `scripts` (lowercase).
4. Move `skipsilence.lua` into `mpv/scripts/`.
5. lastly, Move `skipsilence_button.xml` / `skipsilence_button_with_look_preview.xml` into `mpv/`. (Which one you prefer)

### Step 3: Set up your player

#### Option A: REX Player

1. Open REX Player, then go to **Settings, then Advanced**.
2. Tap **Pick configuration storage location**, choose the `mpv` folder and allow access.
3. Turn **Enable Lua Scripts** ON.
4. Tap **Manage Lua Scripts** and tick `skipsilence.lua`. New scripts are not ticked automatically, so don't skip this.

#### Option B: mpvRx

1. Open mpvRx, then go to **Settings, then Advanced**.
2. Tap **Pick configuration storage location**, choose the `mpv` folder and allow access.
3. Find the **Scripts (Lua / JS)** section. Can't see it? Use the search icon in Settings and type "scripts".
4. Turn **Enable scripts** ON.
5. Tap **Manage scripts** and tick `skipsilence.lua`.
6. (Optional) Go to **Settings, then Player**, and check that **Action feedback pills** is ON. The script draws its own pop-ups by default, so this is only needed if you switch to the "native" pop-up look (see [Choosing a pop-up look](#choosing-a-pop-up-look-optional)). It also works as a backup.

Menu names can differ slightly between versions. If you can't find something, use the search icon in the player's Settings.

### Step 4: Add the button

1. In the same Advanced settings, open **Custom Lua Buttons** (REX Player) or **Custom buttons** (mpvRx).
2. Choose **Import / Export**, then **Import**.
3. Pick `skipsilence_button.xml` / `skipsilence_button_with_look_preview.xml` from your `mpv/` folder and import the button. (Which one you prefer)
4. Check that a button called **Skip Silence** now appears in a slot on the **right side** (the first right-side slot). If you choose `skipsilence_button_with_look_preview.xml`, there will be two buttons. Import all.

**Slot already taken?** The import screen warns you before replacing anything. You can also open the XML file in a text editor and change `slot="4"` to 5, 6 or 7 (slots 0 to 3 are on the left side).

**Prefer to make the button by hand?** Use "Add button" and fill in:

- Title: `Skip Silence`
- Tap action: `mp.commandv("script-message", "skipsilence-toggle")`
- Long-press action: `mp.commandv("script-message", "skipsilence-cycle")`

**Where does the button appear?**

- REX Player: on the right edge, slightly below the middle. It hides together with the other controls.
- mpvRx: at the bottom right, just above the seekbar.

**Optional:** want to choose how the pop-up messages look? See [Choosing a pop-up look](#choosing-a-pop-up-look-optional).

### Step 5: Quick test (about 3 minutes)

1. **Close the video completely and open it again.** The player loads scripts each time it starts.
2. Play a video at your usual speed. Tap the screen so the controls show.
3. Tap **Skip Silence**. You should see a pop-up message and a green **SKIP ON** label, which shrinks to a small green dot after a few seconds.
4. Wait for a pause in the video. The dot should turn **amber** and show **SKIPPING Speeds**, then go back to green when the speaker talks again.
5. Long-press the button. A pop-up confirms the new sensitivity.
6. Tap once more to switch it OFF. A red **SKIP OFF** label shows briefly.

If all of that happened, you're done.

---

## Using it

| Action | What happens |
|---|---|
| **Tap** the `Skip Silence` button | Turns Skip Silence ON or OFF |
| **Long-press** the `Skip Silence` button | Cycles sensitivity: Gentle, Balanced, Aggressive, and back to Gentle |
| **Long-press `Skip Silence` while OFF** | Turns it ON (so the button always does something) |
| **Tap** `Pop-up look` button (If that was imported) | Changes the toasts visual formatting |

### The status light

The light is drawn on the video itself, so it stays visible even when the player controls are hidden. (It's in bottom right side so it cannot make distraction in video watching experience).

| Light | Meaning |
|---|---|
| 🟢 Small green dot | ON and listening |
| 🟠 Amber dot with showing "SKIPPING speed" | A pause is being skipped right now |
| 🔴 Red "SKIP OFF" (shown briefly) | You just switched it OFF |

Your ON/OFF choice and sensitivity are remembered, even after you close the app.

---

## Sensitivity modes

| Mode | Best for |
|---|---|
| **Gentle** | Quiet or soft-spoken recordings, or if you want only the clearly long pauses removed. The safest mode. |
| **Balanced** | A good starting point for most videos. |
| **Aggressive** | Clean audio, or if you want even short pauses squeezed out. |

The exact numbers behind each mode are at the top of the script, so you can tune them to taste.

---

## Choosing a pop-up look (optional)

The small messages that appear when you switch Skip Silence on or off, or change sensitivity, are drawn by the script itself. The player's own pop-up is plain white text, which can disappear on a bright or white picture, so the script offers a few looks to choose from.

| Look | What it is |
|---|---|
| `"glass"` (default) | A smoked-glass pill with white text. Readable on any picture. |
| `"halo"` | No box, just white text with a soft dark glow. Minimal and light. |
| `"smart"` | Checks how bright the picture is behind the pop-up. Dark glass with white text normally, and frosted-white glass with coloured text on bright video. |
| `"capsule"` | A glass pill with a coloured dot (green = ON, red = OFF, amber = sensitivity or warnings) and a small 3-bar sensitivity meter. |
| `"native"` | The player's own pop-up, exactly as it looked before. |

### Try them out

1. Import `skipsilence_button_with_look_preview.xml` the same way as the main button (see Step 4). It adds an extra button called **Pop-up Look** in the next right-side slot. If you already have the Skip Silence button, you can untick it on the import screen. If that slot is already used, change `slot="5"` in the XML file to another free number (6 or 7).
2. Open a video and tap **Pop-up Look**. Each tap shows the next look and names it (for example "Look 3/5 - smart"). The order is glass, halo, smart, capsule, native.
3. Found one you like? Open the script, set `toast_style` to that name (for example `toast_style = "capsule"`), save, and reopen the video. The preview button only changes the look until you close the video, so this step is what makes your choice permanent.
4. Once you've chosen, you can delete the **Pop-up Look** button from the custom buttons screen.

### Fine-tune the look

These settings are in the settings block at the top of the script:

- `toast_accent`: the text colour the "smart" look uses on bright video, written as `#RRGGBB`
- `toast_y`: vertical position (0.0 = top, 1.0 = bottom)
- `toast_size`: text size
- `toast_secs`: how long the pop-up stays on screen, in seconds
- `toast_bold`: `true` for bolder text

---

## Tips for best results

1. **Set your normal watching speed first**, then switch Skip Silence on.
2. **Start with Balanced.** Watch the light during the first few pauses. If it turns amber, it's working.
3. **The light never turns amber, but the lecturer clearly pauses?** The room is probably noisy. Long-press once to go more sensitive. (The script also tries this by itself after a while.)
4. **Speech sounds hurried, or the first word after a pause gets clipped?** Long-press to go back to a gentler mode. Very quiet recordings are the usual cause.
5. **Leave it ON for lectures, casual videos and OFF for movies or music.** It remembers your choice, so check the light when you start something new.
6. **Avoid opening the speed menu, or tapping "Make default", while the light is amber.** The speed shown at that moment is a temporary boost. The script repairs leftover boosted speeds, but it's better not to save one in the first place.
7. **Speed number on screen changing too often?** Open the script's settings and set `speed_steps` to `1` for the calmest behaviour.
8. **Video stutters during a skip?** Lower `max_speed` (for example to `5`).
9. **Light too distracting?** Make it smaller or move it with the `badge_` settings, or turn it off with `badge = false`. The pop-up messages keep working.
10. **Screen recordings, slides and whiteboard lectures** work especially well, because there is usually plenty of true silence between explanations.
11. **Pop-ups hard to see on a bright video?** The default `"glass"` look is made for exactly that. You can also try `"smart"` or `"capsule"`. See [Choosing a pop-up look](#choosing-a-pop-up-look-optional).

---

## Settings you can tweak

Everything lives in the **settings block at the top of `skipsilence.lua`**. To change a setting, open the script from the player's scripts list (tap the pencil icon), edit the value, save, then close and reopen the video. Keep the commas and quote marks.

| Setting | What it does |
|---|---|
| `start_on` | Whether it starts ON the very first time. After that it remembers your last choice. |
| `remember_state` | Remember ON/OFF and sensitivity between videos. |
| `default_preset` | Starting sensitivity: 1 = Gentle, 2 = Balanced, 3 = Aggressive. |
| `usual_speed` | Your normal watching speed. Only used as a safety net to repair a wrongly saved speed. It never forces your speed. |
| `max_speed` | The highest speed ever used inside a pause. |
| `speed_steps` | How many speed changes it uses to reach top speed. 1 = one jump (calmest speed number). |
| `detect_highpass` | Ignores low rumble (fans, hum, table bumps) when deciding what counts as quiet. Only affects detection, never the sound you hear. 0 = off. |
| `badge`, `badge_y`, `badge_x_margin`, `badge_size` | Status light on/off, position and size. |
| `toast` | Pop-up messages on/off. |
| `toast_style` | Look of the pop-up messages: `"glass"`, `"halo"`, `"smart"`, `"capsule"` or `"native"`. See [Choosing a pop-up look](#choosing-a-pop-up-look-optional). |
| `toast_accent` | Text colour used by the `"smart"` look on bright video, written as `#RRGGBB`. |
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
2. When a pause is confirmed, playback speed is raised smoothly, up to a limit. (For the first skip, this usually needs one trigger sound in the video before start skipping. But then, it works fine.)
3. The moment speech returns, your original speed is restored.

The detector works on a hidden copy of the audio, so the sound you hear is never altered. Your video files are never modified.

---

## Good to know

- **The speed number on the player changes briefly during a pause.** That is how this method works: it speeds through silence rather than cutting it out. Some players (such as Next Player) remove silent audio directly, so their speed never changes. The engine behind REX Player and mpvRx can't do that, which is why this script uses a speed boost instead. `speed_steps` keeps the changes to a minimum.
- **It only works on videos that have an audio track.**
- **How much time you save depends on the lecture.** More pauses means more saved time.
- **After you seek or open a video, it waits a fraction of a second** before skipping. This avoids false skips caused by the detector re-reading a bit of audio.
- **Safety net:** a single skip can never last longer than 30 seconds. If anything unexpected happens, speed returns to normal.
- **Portrait mode** works, but landscape is recommended.
- **Pop-up messages are drawn by the script**, so they look the same in REX Player and mpvRx. If drawing ever fails, it quietly falls back to the player's own pop-up so you never miss a message. The `"smart"` look briefly checks the brightness of the picture under the pop-up. If the player can't provide that, it simply uses the dark look.

---

## Troubleshooting

**The button doesn't appear.**
Lua scripts may be switched off, or the import didn't finish properly. Also tap the screen: in REX Player the button hides along with the controls.

**I tap the button and nothing happens, with no pop-up.**
The script isn't loaded. Check that it is ticked in the scripts list, that it sits in `mpv/scripts/`, and that the file is named `skipsilence.lua`. Then close the video and open it again.

**The script doesn't show up in the scripts list.**
Make sure it is inside a folder named `scripts` within the folder you picked, and pick the folder again if needed.

**A pop-up says "cannot work here".**
That player build doesn't pass log messages to scripts, and this script depends on them. Please open an issue and include the player's logs (Advanced settings, then dump logs).

**There are no pop-up messages.**
Check that `toast` is set to `true` in the script. If you chose the `"native"` look in mpvRx, also make sure **Action feedback pills** is ON in the Player settings. Trying `toast_style = "glass"` is a good quick test.

**The Pop-up Look button doesn't change anything.**
Check that the script is ticked and loaded (close the video and open it again). Also remember that the button only changes the look until you close the video. To keep a look, set `toast_style` in the script.

**The pop-up doesn't look like the one I picked.**
Check that `toast_style` is spelled exactly like one of the five names, inside quotes. A misspelled name uses the default `"glass"` look. If the script ever can't draw its own pop-up, it falls back to the player's own plain pop-up.

**The light doesn't show, but the pop-ups do.**
The video overlay isn't being drawn in that player. Everything else still works, so rely on the pop-ups.

**The light never turns amber.**
The audio may be noisy, or the video may truly have no pauses. Long-press for a more sensitive mode.

**It speeds up during speech.**
Long-press to a gentler mode. This mostly happens with very quiet recordings.

**The video stutters while skipping.**
Your device is struggling at high speeds. Lower `max_speed` (for example to `5`).

**A video opens at a strange speed.**
The script repairs this within about a second. You can also set your speed again by hand.

**My changes to the script don't seem to apply.**
Close the video completely and open it again. Scripts are loaded when the player starts.

---

## Removing

**Remove:** untick `skipsilence.lua` in the scripts list (or delete it from the folder) and delete the "Skip Silence" button in the custom buttons screen. If you imported the Pop-up Look button, delete that one too.

---

## Tested on

- **Real-world use:** a Samsung Galaxy Tab S7 FE with REX Player, watching class lectures at fast speeds. 
- **Lab testing:** a desktop mpv 0.37 setup that uses the same Lua version and audio filter engine as the Android players. Test lectures with known speech and silence were used, with clean, noisy and quiet recordings. Speech stayed within about 1 to 2% of the untouched audio, with no clicks or glitches, from 1x up to 3x speed. Pausing, seeking, changing speed, switching the script off mid-skip and quitting mid-skip were all checked. The pop-up looks were also checked in the same desktop setup over black and pure-white backgrounds.
- **mpvRx:** it uses the same script and button system, so it should behave the same way, but it has had less real-world use than REX Player. If something differs, please open an issue.

---

## Credits

- The idea of detecting silence with an audio filter and speeding through it is inspired by the open-source [mpv-skipsilence](https://github.com/ferreum/mpv-skipsilence) script by ferreum.
- Built on [mpv](https://mpv.io), the engine that REX Player and mpvRx are based on.

---

## Disclaimer

Free to use and tweak for personal use. Provided as is, with no warranty. This project is not affiliated with REX Player, mpvRx or mpv.

Found a bug or have an idea? Feel free to open an issue.
