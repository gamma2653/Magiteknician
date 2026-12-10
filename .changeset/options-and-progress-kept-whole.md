---
"magiteknician": patch
---

The options and the campaign's progress are written whole or not at all, so a game that stops while it saves no longer loses them. A file of either that cannot be read is put aside, as `settings.json.unreadable` or `save.json.unreadable`, rather than written over, and New Game no longer replaces a save that could not be read without a word. Options that could not be saved are saved again when the options are left. A button pressed again while the main menu or the options fade out no longer starts the fade again or goes somewhere else, Continue no longer does nothing when the save has gone since the menu was opened, and Options in the main menu is on one line.
