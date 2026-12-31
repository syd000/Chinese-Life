# Chinese Life

A small Godot 4 Mandarin-learning life game.

## Audio

- `scripts/audio_manager.gd`: music, button sounds and macOS Mandarin TTS.
- Assign `music`, `hover_sound` and `click_sound` in the Audio autoload Inspector, or load them in `_ready()` after importing audio.
- Music loops automatically. Dialogue reads once per new line; choices read on hover. Tingting is the default macOS voice.
- Speech uses `/usr/bin/say`; other platforms need another backend.

## Colors

- Edit `scripts/color_theme.gd` to change all palette colors, border width and radius.
- `Palette.apply(control)` styles a scene subtree and new children.

## Data

- `data/words.json`: Hanzi keys, `py` pinyin, `en` English, `cat` category, optional `grammar` and `ex`.
- `data/npcs.json`: NPC dialogue.
- `data/objects.json`: object dialogue.
- `data/calendar.json`: time and weather.
- Separate words in dialogue with spaces so the game can look them up. Punctuation attaches to the preceding word.

## Weather art

Optional PNGs in `assets/ui/`: `weather_sunny.png`, `weather_cloudy.png`, `weather_overcast.png`, `weather_rain.png`, `weather_wind.png`, `weather_snow.png`, `sun.png`, `moon.png`. Missing files use `icon.svg`.

## Controls

- WASD: move
- E: interact / advance dialogue
- 1–9: select dialogue choice
- P: toggle pinyin
- Esc: pause / close dictionary

Open `project.godot` in Godot. Audio assets and final artwork are not included.
