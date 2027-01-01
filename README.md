<p align="center"><img src="media/logo.png" width="128" alt="CORE BAKERS"></p>

# CORE BAKERS

Guild addon for World of Warcraft: Forever. It adds a tab to the Guild & Communities window with professions and recipes, alts and keys, and shows guild members on the world map. Made for the guild CORE BAKERS, but it works in any guild.

*Deutsche Beschreibung weiter unten.*

## Where to find it

Open the Guild & Communities window and select your guild. The tab with the bread icon on the right side of the window opens the addon. `/baker` opens it directly.

The search bar finds recipes on the Professions page and names on the Alts and Keys pages.

Click a column heading to sort by it. A second click reverses the order, a third one sorts online members first again. Each page keeps its sort order. Headings and highlights use the color of your guild tabard.

Right-click a name to whisper that player in a small window. Right-click a recipe to whisper its crafters, online ones first, with a request and the recipe link already filled in. If someone is online with another character, the whisper goes to that one. You can edit the text before sending. Click Send, or press Enter twice: the first Enter leaves the text box. Not in combat.

## Professions

- Type a recipe or item name in the search bar to see who can craft it, online members first, and how many of them are online ("3 of 12 online"). The tooltip shows which zone they are in. Shift-click a recipe name to link it in chat.
- Click a crafter to see all their recipes in that profession. Only one crafter is open at a time.
- Crafting professions of your guild (Blacksmithing, Leatherworking, Tailoring, Alchemy, Engineering, Enchanting) with skill level and number of recipes.
- Lockpicking of your guild's rogues, with skill level.
- Click a profession to collapse or expand it. It shows how many of its crafters are online.
- Crafters who are online with another character count as online too. The list and the tooltip name that character.
- Cooldowns of transmutes and Mooncloth: the recipe's tooltip shows for each crafter whether it is ready or how long is left ("in 14 h"). "unknown" means that the crafter has not opened their profession window with CORE BAKERS 1.0.0 or later yet.
- Your recipes are read when you open your profession window. New recipes are added automatically.

## Alts

- Characters of the same WoW account are grouped into main and alts once each of them has been logged in with CORE BAKERS.
- Pick your main under Options. Otherwise the highest level is the main, but never a character with the guild rank "Alt" or "Alts".
- Shift-click a name in chat (or use /who): for an alt, the result line also names the main.

## Guild notes

With "Read guild notes" turned on under Options (off by default), members without the addon also show up if their guild note names a profession ("BS", "Engi", "Ench") or the first name of their main, as long as that name is unique in the guild.

## Keys and attunements

Upper Blackrock Spire (Seal of Ascension), Scholomance (Skeleton Key), Onyxia (Drakefire Amulet) and the Vord'anaar Prison in Barrow Deeps (Brooch of the Wardens), read from completed quests. The brooch also counts while it is in your bags or bank.

## World map

Guild members with the addon are shown on the world map as dots in their class color with a ring in the color of your guild tabard. Positions are only shared while someone in the guild has a map open that shows you, and never in instances. Members of your own group or raid are already shown by the game, so they are left out. Sharing can be turned off. Right-click a dot to whisper that member or invite them to your group, as with a name in chat. Where dots overlap, the tooltip lists everyone there, and the menu has an entry for each of them.

At the entrance of a dungeon or raid, a round symbol shows how many guild members are inside, your own group and members without the addon included. It is red for raids. Its tooltip names the dungeon and everyone in there, and the right-click menu works as on a dot. The map reads this from the guild roster once a minute while it is open. Inside, the addon stays idle.

The button with your guild emblem on the left edge of the map shows or hides guild members. While they are hidden, no positions are requested. Use the mouse wheel over the button to change the dot size.

## Guild roster tooltip

Hovering a member in the guild roster shows their professions, main or alts, and keys.

## Sync

Every member with CORE BAKERS stores the guild data and passes it on, so nobody has to be online at the same time. At login and after an instance the addon asks for everything that changed in the meantime. The members who are online answer in turn, each with what is still missing. New users get the full data once, spread over several logins if needed. Changes like a new recipe are sent right away.

## Performance

- Nothing runs every frame, and no timers run while idle.
- Completely idle in battlegrounds, arenas, dungeons and raids: nothing is sent or received.
- Data is only sent when something changes or someone asks for it, in compact messages (96 recipes fit into one), on average at most one per second.
- `/baker debug` shows the CPU time from the game's addon profiler and the slowest operations.

## What is shared

Only with your guild, over the hidden addon channel: your crafting professions and recipes, the cooldowns of transmutes and Mooncloth, Lockpicking if you play a rogue, your keys, a random account token that links your alts, and your position while someone views a map that shows you. Alt linking and position sharing can be turned off under Options. When someone leaves the guild, their data is deleted and no longer passed on.

## Commands

- `/baker` - open the page in the guild window
- `/baker debug` - diagnostics, ready to copy
- `/baker reset` - delete stored data of other members

## Installation

- CurseForge app: select your World of Warcraft: Forever installation and search for CORE BAKERS.
- Manually: extract the `CoreBakers` folder into `World of Warcraft\_forever_\Interface\AddOns`. If you download the source code from GitHub, rename the extracted folder to `CoreBakers`.

Requires World of Warcraft: Forever (interface 16001). English and German.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE).

---

# CORE BAKERS (Deutsch)

Gilden-Addon für World of Warcraft: Forever. Es fügt dem Fenster Gilde & Communitys einen Reiter mit Berufen und Rezepten, Twinks und Schlüsseln hinzu und zeigt Gildenmitglieder auf der Weltkarte. Gemacht für die Gilde CORE BAKERS, funktioniert aber in jeder Gilde.

## Wo du es findest

Öffne das Fenster Gilde & Communitys und wähle deine Gilde. Der Reiter mit dem Brot-Symbol rechts am Fenster öffnet das Addon. `/baker` öffnet es direkt.

Die Suchleiste findet bei den Berufen Rezepte, bei Twinks und Schlüsseln Namen.

Ein Klick auf eine Spaltenüberschrift sortiert danach. Ein zweiter Klick dreht die Reihenfolge um, ein dritter zeigt wieder zuerst, wer online ist. Jede Seite merkt sich ihre Sortierung. Überschriften und Hervorhebungen haben die Farbe eures Gildenwappens.

Ein Rechtsklick auf einen Namen öffnet ein kleines Fenster zum Anflüstern. Ein Rechtsklick auf ein Rezept flüstert seine Hersteller an, wer online ist zuerst, mit fertiger Anfrage und Rezept-Link. Ist jemand mit einem anderen Charakter online, geht die Nachricht an diesen. Den Text kannst du vor dem Senden ändern. Gesendet wird mit dem Knopf oder mit zweimal Enter: Das erste Enter verlässt das Textfeld. Nicht im Kampf.

## Berufe

- Gib in der Suchleiste ein Rezept oder einen Gegenstand ein und du siehst, wer das herstellen kann, wer online ist zuerst, und wie viele davon online sind ("3 von 12 online"). Der Tooltip zeigt, in welcher Zone sie sind. Shift-Klick auf einen Rezeptnamen verlinkt das Rezept im Chat.
- Ein Klick auf einen Hersteller zeigt alle seine Rezepte in diesem Beruf. Es ist immer nur einer offen.
- Die Herstellberufe deiner Gilde (Schmiedekunst, Lederverarbeitung, Schneiderei, Alchemie, Ingenieurskunst, Verzauberkunst) mit Stufe und Anzahl der Rezepte.
- Schlossknacken der Schurken deiner Gilde, mit Stufe.
- Ein Klick auf einen Beruf klappt ihn ein oder aus. Er zeigt, wie viele seiner Hersteller online sind.
- Wer mit einem anderen Charakter online ist, zählt auch als online. Liste und Tooltip nennen diesen Charakter.
- Abklingzeiten von Transmutationen und Mondstoff: Der Tooltip des Rezepts zeigt für jeden Hersteller, ob es bereit ist oder wie lange es noch dauert ("in 14 h"). "unbekannt" heißt: Der Hersteller hat sein Berufsfenster noch nicht mit CORE BAKERS 1.0.0 oder neuer geöffnet.
- Deine Rezepte werden gelesen, wenn du dein Berufsfenster öffnest. Neue Rezepte kommen automatisch dazu.

## Twinks

- Charaktere desselben WoW-Accounts werden zu Main und Twinks zusammengefasst, sobald jeder einmal mit CORE BAKERS eingeloggt war.
- Deinen Main wählst du unter Optionen. Sonst ist die höchste Stufe der Main, aber nie ein Charakter mit dem Gildenrang "Twink" oder "Alt".
- Shift-Klick auf einen Namen im Chat (oder /who): Bei einem Twink nennt die Ergebniszeile auch den Main.

## Gildennotizen

Ist unter Optionen "Gildennotizen auswerten" eingeschaltet (standardmäßig aus), erscheinen auch Mitglieder ohne Addon, deren Gildennotiz einen Beruf ("BS", "Ingi", "VZ") oder den Vornamen ihres Mains nennt, wenn es ihn in der Gilde nur einmal gibt.

## Schlüssel und Einstimmungen

Obere Schwarzfelsspitze (Siegel des Aufstiegs), Scholomance (Skelettschlüssel), Onyxia (Drachenfeueramulett) und das Vord'anaargefängnis in den Tiefengrabhügeln (Brosche der Wächterinnen), erkannt an erledigten Quests. Die Brosche zählt auch, solange sie in Taschen oder Bank liegt.

## Weltkarte

Gildenmitglieder mit dem Addon erscheinen auf der Weltkarte als Punkte in ihrer Klassenfarbe mit einem Ring in der Farbe eures Gildenwappens. Positionen werden nur geteilt, solange jemand aus der Gilde eine Karte offen hat, auf der du zu sehen bist, und nie in Instanzen. Mitglieder deiner Gruppe oder deines Schlachtzugs zeigt das Spiel schon selbst, die fallen weg. Das Teilen lässt sich abschalten. Mit Rechtsklick auf einen Punkt flüsterst du das Mitglied an oder lädst es in deine Gruppe ein, wie bei einem Namen im Chat. Liegen Punkte übereinander, zeigt der Tooltip alle Mitglieder dort, und im Menü hat jedes einen eigenen Eintrag.

Am Eingang eines Dungeons oder Schlachtzugs zeigt ein rundes Symbol, wie viele Gildenmitglieder drin sind, auch die aus deiner Gruppe und die ohne Addon. Bei Schlachtzügen ist es rot. Der Tooltip nennt den Dungeon und alle, die drin sind, und das Rechtsklick-Menü geht wie bei einem Punkt. Das liest die Karte einmal pro Minute aus der Gildenliste, solange sie offen ist. Drinnen ruht das Addon weiterhin.

Der Knopf mit eurem Gildenwappen am linken Kartenrand blendet die Gildenmitglieder ein oder aus. Solange sie ausgeblendet sind, werden keine Positionen angefragt. Mit dem Mausrad über dem Knopf änderst du die Größe der Punkte.

## Tooltip der Gildenliste

In der Gildenliste zeigt der Tooltip eines Mitglieds zusätzlich Berufe, Main oder Twinks und Schlüssel.

## Abgleich

Jedes Mitglied mit CORE BAKERS speichert die Gildendaten und gibt sie weiter, ihr müsst also nicht gleichzeitig online sein. Beim Einloggen und nach einer Instanz fragt das Addon nach allem, was sich in der Zwischenzeit geändert hat. Wer online ist, antwortet der Reihe nach mit dem, was noch fehlt. Neue Nutzer bekommen einmal alle Daten, wenn nötig über mehrere Logins verteilt. Änderungen wie ein neues Rezept werden sofort gesendet.

## Leistung

- Nichts läuft in jedem Frame, im Leerlauf läuft kein Timer.
- In Schlachtfeldern, Arenen, Dungeons und Schlachtzügen ruht das Addon ganz: Es wird nichts gesendet oder empfangen.
- Gesendet wird nur, wenn sich etwas ändert oder jemand danach fragt, in kompakten Nachrichten (96 Rezepte passen in eine), im Schnitt höchstens eine pro Sekunde.
- `/baker debug` zeigt die Rechenzeit aus dem Addon-Profiler des Spiels und die längsten Vorgänge.

## Was geteilt wird

Nur mit deiner Gilde, über den unsichtbaren Addon-Kanal: deine Herstellberufe und Rezepte, die Abklingzeiten von Transmutationen und Mondstoff, als Schurke dein Schlossknacken, deine Schlüssel, eine zufällige Konto-Kennung, die deine Twinks verbindet, und deine Position, solange jemand eine Karte ansieht, auf der du zu sehen bist. Twinks verknüpfen und Position teilen lassen sich unter Optionen abschalten. Verlässt jemand die Gilde, werden seine Daten gelöscht und nicht mehr weitergegeben.

## Befehle

- `/baker` - Seite im Gildenfenster öffnen
- `/baker debug` - Diagnose zum Kopieren
- `/baker reset` - gespeicherte Daten anderer Mitglieder löschen

## Installation

- CurseForge-App: deine Installation von World of Warcraft: Forever wählen und nach CORE BAKERS suchen.
- Von Hand: den Ordner `CoreBakers` nach `World of Warcraft\_forever_\Interface\AddOns` entpacken. Lädst du den Quellcode von GitHub, benenne den entpackten Ordner in `CoreBakers` um.

Benötigt World of Warcraft: Forever (Interface 16001). Deutsch und Englisch.

## Lizenz

GPL-3.0-or-later, siehe [LICENSE](LICENSE).
