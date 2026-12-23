# JTS Player Notes

Remembers the players worth remembering: who killed you, and who you grouped with. Part of the **JTS Suite**, for WoW Forever.

## Kill on Sight

- **Asks when you die.** When a player kills you, a window asks if you want them on your list, with their level, race, class and guild.
- **Warns you** when someone on the list is nearby.

## Player Notes

- **Suggested** fills itself with the people you group with. Click one to write a note.
- **Pick a reason** (loot ninja, left mid-run, AFK, great tank and more) or write your own, and add a note.
- **Tells you** when someone you have a note on joins your group, and shows it in their tooltip.

## Both lists

- **Sort and search** by any column.
- **Add people yourself** with Add Player, Add Target or a key binding.
- **Import and export** as plain text (CSV) you can keep in a file, open in a spreadsheet or send to a friend.
- **Two skins.** Classic (the default) looks like the game's own windows, Modern is the JTS look. Switch with the button at the top.

## Commands

| Command | What it does |
| --- | --- |
| `/jtsnotes` | Open or close the window |
| `/jtsnotes note First Last`, `note target` | Write a note on someone |
| `/jtsnotes kos First Last`, `kos target` | Add someone to Kill on Sight |
| `/jtsnotes remove First Last` | Take someone off Kill on Sight |
| `/jtsnotes export`, `import`, `settings` | Open that page |
| `/jtsnotes test` | Show the window you get when someone kills you |
| `/kos` | Open Kill on Sight |
| `/kos First Last`, `/kos target` | Add someone to Kill on Sight |

## Good to know

- **Files:** the game doesn't let addons open or save files. Export gives you text to paste into a file, and Import takes text pasted from one.
- **Who killed you** comes from the game's death recap. If a pet landed the killing blow, the window lists the players who hit or targeted you and lets you pick.
- **Guild and level** of a killer are only known if you saw them (nameplate, target or mouseover). Anything missing fills in the next time you see them. `??` means they were too high for the game to show their level.
- Nearby warnings only work for players you can see, so keep enemy nameplates on.
- **Suggested** keeps the 150 most recent people. Battleground groups and guild members are left out; guild members can be turned on in Settings.
- Your notes stay on your computer. Nothing is sent to other players.
- The lists are shared by all your characters, in `WTF/Account/<account>/SavedVariables/JTS_PlayerNotes.lua`.

## Install

Put the `JTS_PlayerNotes` folder in `World of Warcraft/_forever_/Interface/AddOns`, then restart the game.

MIT License
