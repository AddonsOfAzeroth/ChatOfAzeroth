# Chat of Azeroth

A chat window like Discord or mIRC for WoW Forever, by DinX. Works on its own, and fits the other "of Azeroth" add-ons (Casters of Azeroth's own chat module steps aside when this one is loaded).

## What it does

- **Rooms on the left**: All, System, Loot, Say and emotes, Guild, Party, Raid, Instance, every channel you are in (`# Trade`), and every whisper partner as their own conversation (`@ Name`, kept between sessions). Unread counts in bold, nothing blinks.
- **Messages in the middle**: time, clickable names in class colours, item and quest links.
- **Blizzard's own input box at the bottom**, set to the room you picked: you type and send every line yourself.
- **Your own tabs**: `+ New tab`, or right-click your tab > "What it shows...", opens the editor "Your own tab": a name, then checkboxes in three columns (Chat, Creatures and rewards, System, each with All / None), all channels or only the ones you tick (up to 10), and two word filters: "Only messages with this word" and "Never messages with this word". "Whispers in every tab (all your tabs)" shows your whispers in every tab of yours. "From Blizzard's tabs" (also a settings button) turns Blizzard's own chat tabs, except the combat log, into your tabs; a tab with the same name is replaced. Older tabs are converted to the new choices by themselves. Right-click a tab to rename, move (Up / Down) or delete it. Or drag a tab of yours in the sidebar onto another tab of yours to move it there; drop it on "+ New tab" to put it at the end. The row it would land on lights up, its unread count moves along and the open tab stays open. Rooms that are not your own tabs (All, channels, whispers) cannot be dragged.
- **Sidebar order**: drag a heading (Chat, Channels, Whispers, Your tabs) onto another heading or one of its rooms to move that whole section, for example your tabs on top; the heading lights up while you drag. Rooms in Chat (All, System, Loot, Local, Guild, ...) and channels move within their own section; dropped on another section they stay put. Whispers stay sorted by most recent. The Chat heading now folds open and closed like the others. The order is kept per character.
- **`+ Join channel`**: type a name and you are in.
- Movable, and bigger with the corner grip (more lines fit, the text keeps its size).
- **UI scale**: follows the one UI scale of all Addons of Azeroth, like ElvUI's: the slider "UI scale (all Addons of Azeroth)" in Casters of Azeroth (General, 60%-150%); without Casters, the same choice on this add-on's own settings page. Windows stay where they are when the scale changes.

In combat or in instances Blizzard can hide chat text from add-ons: those lines are still shown, as they are, but can't be filtered.

## Commands

- `/cha`: settings
- `/cha toggle`: our chat window on or off (Blizzard's comes back)
- `/cha unlock` / `/cha lock`: move and resize
- `/azeroth unlock` / `/azeroth lock`: without Casters of Azeroth, unlock or lock the frames of all Addons of Azeroth at once (the unlock above does the same then). Not in combat, not saved: after `/reload` everything is locked again. With Casters loaded, Casters' own lock applies, and `/azeroth unlock` unlocks that one.

---

# Chat of Azeroth (Nederlands)

Een chatvenster zoals Discord of mIRC: kanalen links, elk fluistergesprek apart, je eigen tabs met fijne filters (zoals in Blizzards chatinstellingen, plus een woord dat er wel of juist nooit in mag, en tabs maken uit Blizzards eigen chattabs; slepen om de volgorde te veranderen; ook de groepen en kamers in de zijbalk kun je verslepen), en Blizzards eigen invoerbalk onderaan. Je typt en verstuurt elke zin zelf.
