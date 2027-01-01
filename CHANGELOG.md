# Changelog

*Deutsche Fassung weiter unten.*

## 1.2.0

- World map: a symbol at the entrance of a dungeon or raid shows how many guild members are inside, even without the addon. It is red for raids, and its tooltip lists the members. The map reads this from the guild roster, so nothing is sent from inside.
- World map: change the dot size with the mouse wheel over the map button. The setting under Options is gone.
- Professions: crafters who are online with another character now count as online. The list and the tooltip name that character, and a right-click whispers it.
- Alts: the "Source" column is gone, so there is more room for the alts.
- Commands: `/baker professions`, `alts`, `keys`, `options`, `map`, `sync` and `memory` are gone. All of that is on the page, and the game's addon list shows the memory use.
- Fixed: the page could keep showing an old online status, mostly after opening it with `/baker`.
- Fixed: after hiding and showing the guild members on the world map, the dots could be missing for up to half a minute.

## 1.1.0

- Search: a wide bar above the list replaces the small field at the top right. It says what it finds: recipes under Professions, names under Alts and Keys.
- Professions: click a crafter to see all their recipes in that profession, click again to close them. Only one crafter is open at a time. Tooltip, whisper and chat link work as in the search, and a whisper starts with that crafter.

## 1.0.0

- Recipe search: for transmutes and Mooncloth the tooltip shows for each crafter whether the cooldown is ready or how long it has left. Crafters need 1.0.0 and must open their profession window once.
- Recipe search: the tooltip shows which zone the online crafters are in.
- Alts: Shift-clicking a name in chat (/who) also names the main of an alt.
- Less work while the page is open: a new recipe of a member no longer rebuilds the whole recipe search.
- Fixed: changes of other members could be missing, for example after logging in while most of the guild is in a raid, or if they were made inside an instance or right before logging out. After the update the addon asks for all data once more.
- Fixed: when hovering over a recipe in the search for the first time, the list of crafters could disappear.
- Fixed: after a quick switch between two profession windows, recipes could end up in the wrong profession. Opening the profession window with 1.0.0 corrects it.

## 0.3.3

- Professions: Lockpicking of rogues, with skill level, as its own list.
- Recipe search: Shift-click a recipe name to link it in chat.
- Keys: Brooch of the Wardens for the Vord'anaar Prison in Barrow Deeps.

## 0.3.2

- World map: at 100 % the dots are now as big as the game's group dots, at most 200 %. Smoother edges and a thin black ring inside, so they stand out from the game's group dots. The size is set back to 100 %.
- World map: right-click a dot to whisper that member or invite them to your group, as with a name in chat.
- World map: where dots overlap, the tooltip lists everyone there, and the right-click menu has an entry for each of them.
- Whisper window: Enter twice sends, the first Enter leaves the text box. Enter in an empty box closes the window. The window also shows above a full screen map.
- Fixed: on the world map, dots could be hidden under map icons such as flight points, also under icons of other addons.
- World map: members in a city with its own map, such as Undercity, now also show on the zone map around it.
- Options: "Read guild notes" is now off by default and is switched off once after the update. Turn it back on there if your guild still needs it.
- Keys are no longer read from guild notes ("UBRS Key"), only from completed quests.

## 0.3.1

- Whisper from the lists: right-click a name, or a recipe in the search. For a recipe the message already holds a request with the recipe link, e.g. "Hi! Could you make [recipe] for me?", to a crafter who is online. The arrows switch to the next crafter. Not in combat.
- The search box has an x to clear it.
- Professions: members whose recipes have not been read yet show "recipes unknown", with a tooltip.
- Members who leave the guild are deleted as soon as the complete guild roster no longer lists them, and their data is no longer passed on.
- Fixed: an alt that started using CORE BAKERS after the other characters of that account was not linked for everyone. After the update every member sends their account tokens once more.
- World map: no second dot for members of your group or raid. No position requests when all other addon users online are in your group.
- Large guilds: the recipe search shows at most 100 matches, and the world map only moves the dots that moved.
- World map: dot size from 50 to 300 %, under Options or with the mouse wheel over the map button.
- Fixed: the page could stay hidden behind the member list.
- Login or `/reload` inside an instance: the addon now stays idle until you leave. Before, it read your professions right away and sent two sync requests after you left.
- `/baker sync` and the Sync now button say that nothing is sent in instances. Before, the request went out twice after you left.
- Battlegrounds: when the game returns an empty guild roster, the last roster is kept.
- `/baker debug` no longer measures memory. That took about 100 ms and showed up as a CORE BAKERS peak. Use `/baker memory` instead.

## 0.3.0

- The addon is now called CORE BAKERS everywhere, like the guild.
- World map: guild members are shown as dots in their class color with a ring in the guild color instead of class icons.
- Lists can be sorted by clicking a column heading. A second click reverses the order, a third one sorts online members first. Each page keeps its order.
- Professions can be collapsed and expanded and show how many crafters are online.
- Headings and highlights use the guild color.
- World map: a button with the guild emblem on the left edge of the map shows or hides guild members. It lines up with the buttons of Questie, Books on Map and RareScanner. While hidden, no positions are requested.
- Fixed: with the map open, the dots stood still for 15 to 20 seconds every 50 seconds.
- World map in large guilds: only members on a map that someone is looking at send their position, and only when their dot moves. Traffic depends on the number of members on viewed maps, not on the size of the guild.
- Sync in large guilds: helpers no longer resend data that someone else already sent.
- The recipe index is built on the first search, so the Professions page opens faster.
- `/baker debug` no longer forces a garbage collection, which caused a short hitch, and lists the slowest operations instead. Addon users are counted from all incoming messages, messages are counted by type, without the echo of your own.

## 0.2.1

- Sync in large guilds: new users ask for the complete data at each login until one full transfer has finished. After that only changes since the last logout are requested.
- At most three members answer a sync request, the same ones on every client. Owners still answer for their own characters.
- `/baker debug` shows the state of the initial sync and the memory in use.
- Opening the page creates less garbage.

## 0.2.0

First public version.

- CORE BAKERS tab in the Guild & Communities window with the pages Professions, Alts, Keys and Options. `/baker` opens it.
- Professions: crafting professions with skill level and recipes, recipe search with crafters and "3 of 12 online". Gathering and secondary professions are not tracked.
- Alts: grouped per WoW account, main selectable. Guild notes with a unique first name link members without the addon.
- Keys: Upper Blackrock Spire, Scholomance and Onyxia.
- World map: guild members with the addon as class icons while someone has the map open.
- Guild roster tooltip with professions, alts and keys.
- Idle in battlegrounds, arenas, dungeons and raids. Nothing runs every frame.
- `/baker debug`: diagnostics window with memory use and CPU time.

---

# Changelog (Deutsch)

## 1.2.0

- Weltkarte: Ein Symbol am Eingang eines Dungeons oder Schlachtzugs zeigt, wie viele Gildenmitglieder drin sind, auch ohne Addon. Bei Schlachtzügen ist es rot, der Tooltip nennt die Namen. Das liest die Karte aus der Gildenliste, von drinnen wird nichts gesendet.
- Weltkarte: Die Größe der Punkte änderst du mit dem Mausrad über dem Knopf am Kartenrand. Die Einstellung unter Optionen entfällt.
- Berufe: Wer mit einem anderen Charakter online ist, zählt jetzt als online. Liste und Tooltip nennen diesen Charakter, und ein Rechtsklick flüstert ihn an.
- Twinks: Die Spalte "Quelle" entfällt, dadurch ist mehr Platz für die Twinks.
- Befehle: `/baker berufe`, `twinks`, `schlüssel`, `optionen`, `karte`, `sync` und `speicher` entfallen. Das alles geht auf der Seite, den Speicherverbrauch zeigt die Addon-Liste des Spiels.
- Behoben: Die Seite konnte veraltet anzeigen, wer online ist, vor allem nach dem Öffnen mit `/baker`.
- Behoben: Nach dem Aus- und Einblenden der Gildenmitglieder auf der Weltkarte konnten die Punkte bis zu einer halben Minute fehlen.

## 1.1.0

- Suche: Eine breite Leiste über der Liste ersetzt das kleine Feld oben rechts. Sie sagt, was sie findet: bei den Berufen Rezepte, bei Twinks und Schlüsseln Namen.
- Berufe: Ein Klick auf einen Hersteller zeigt alle seine Rezepte in diesem Beruf, ein weiterer Klick schließt sie wieder. Es ist immer nur einer offen. Tooltip, Flüstern und Chat-Link gehen wie in der Suche, das Flüstern beginnt bei diesem Hersteller.

## 1.0.0

- Rezeptsuche: Bei Transmutationen und Mondstoff zeigt der Tooltip für jeden Hersteller, ob die Abklingzeit bereit ist oder wie lange sie noch läuft. Hersteller brauchen 1.0.0 und müssen ihr Berufsfenster einmal öffnen.
- Rezeptsuche: Der Tooltip zeigt, in welcher Zone die Hersteller sind, die gerade online sind.
- Twinks: Shift-Klick auf einen Namen im Chat (/who) nennt bei einem Twink auch den Main.
- Weniger Rechenzeit bei offener Seite: Ein neues Rezept eines Mitglieds baut nicht mehr die ganze Rezeptsuche neu auf.
- Behoben: Änderungen anderer Mitglieder konnten fehlen, etwa nach einem Login, während die meisten im Raid sind, oder wenn sie in einer Instanz oder kurz vor dem Ausloggen entstanden sind. Nach dem Update fragt das Addon alle Daten einmal neu ab.
- Behoben: Beim ersten Überfahren eines Rezepts in der Suche konnte die Liste der Hersteller verschwinden.
- Behoben: Nach einem schnellen Wechsel zwischen zwei Berufsfenstern konnten Rezepte im falschen Beruf landen. Das Öffnen des Berufsfensters mit 1.0.0 korrigiert das.

## 0.3.3

- Berufe: Schlossknacken der Schurken, mit Stufe, als eigene Liste.
- Rezeptsuche: Shift-Klick auf einen Rezeptnamen verlinkt das Rezept im Chat.
- Schlüssel: Brosche der Wächterinnen für das Vord'anaargefängnis in den Tiefengrabhügeln.

## 0.3.2

- Weltkarte: Bei 100 % sind die Punkte jetzt so groß wie die Gruppenpunkte des Spiels, höchstens 200 %. Glattere Ränder und ein schmaler schwarzer Ring innen, damit sie sich von den Gruppenpunkten des Spiels abheben. Die Größe steht danach wieder auf 100 %.
- Weltkarte: Mit Rechtsklick auf einen Punkt flüsterst du das Mitglied an oder lädst es in deine Gruppe ein, wie bei einem Namen im Chat.
- Weltkarte: Liegen Punkte übereinander, zeigt der Tooltip alle Mitglieder dort, und im Rechtsklick-Menü hat jedes einen eigenen Eintrag.
- Flüsterfenster: Zweimal Enter sendet, das erste Enter verlässt das Textfeld. Enter bei leerem Feld schließt das Fenster. Das Fenster erscheint auch über einer Vollbildkarte.
- Behoben: Auf der Weltkarte konnten Punkte unter Kartensymbolen wie Flugpunkten verschwinden, auch unter Symbolen anderer Addons.
- Weltkarte: Mitglieder in einer Stadt mit eigener Karte wie Unterstadt erscheinen jetzt auch auf der Zonenkarte drumherum.
- Optionen: "Gildennotizen auswerten" ist jetzt standardmäßig aus und wird nach dem Update einmal ausgeschaltet. Wer es noch braucht, schaltet es dort wieder ein.
- Schlüssel werden nicht mehr aus Gildennotizen gelesen ("UBRS Key"), nur noch aus erledigten Quests.

## 0.3.1

- Anflüstern aus den Listen: Rechtsklick auf einen Namen oder auf ein Rezept in der Suche. Bei einem Rezept steht schon eine Anfrage mit Rezept-Link drin, etwa "Hi! Kannst du mir [Rezept] machen?", an einen Hersteller, der online ist. Die Pfeile wechseln zum nächsten Hersteller. Nicht im Kampf.
- Das Suchfeld hat ein x zum Leeren.
- Berufe: Bei Mitgliedern, deren Rezepte noch nicht gelesen wurden, steht "Rezepte unbekannt", mit Tooltip.
- Wer die Gilde verlässt, wird gelöscht, sobald die vollständige Gildenliste ihn nicht mehr enthält, und seine Daten werden nicht mehr weitergegeben.
- Behoben: Ein Twink, auf dem CORE BAKERS erst nach den anderen Charakteren des Accounts lief, wurde nicht bei allen verknüpft. Nach dem Update schickt jedes Mitglied seine Konto-Kennungen einmal neu.
- Weltkarte: kein zweiter Punkt mehr für Mitglieder deiner Gruppe oder deines Schlachtzugs. Keine Positionsanfragen, wenn alle anderen Addon-Nutzer, die online sind, in deiner Gruppe sind.
- Große Gilden: Die Rezeptsuche zeigt höchstens 100 Treffer, und die Weltkarte verschiebt nur die Punkte, die sich bewegt haben.
- Weltkarte: Größe der Punkte von 50 bis 300 %, unter Optionen oder mit dem Mausrad über dem Kartenknopf.
- Behoben: Die Seite konnte hinter der Mitgliederliste verborgen bleiben.
- Einloggen oder `/reload` in einer Instanz: Das Addon ruht jetzt, bis du sie verlässt. Bisher las es sofort deine Berufe und schickte nach dem Verlassen zwei Abgleich-Anfragen.
- `/baker sync` und der Knopf "Jetzt abgleichen" sagen in Instanzen, dass nichts gesendet wird. Bisher ging die Anfrage nach dem Verlassen doppelt raus.
- Schlachtfelder: Liefert das Spiel eine leere Gildenliste, bleibt die letzte erhalten.
- `/baker debug` misst den Speicher nicht mehr. Das dauerte rund 100 ms und tauchte als Spitze von CORE BAKERS auf. Dafür gibt es `/baker speicher`.

## 0.3.0

- Das Addon heißt jetzt überall CORE BAKERS, wie die Gilde.
- Weltkarte: Gildenmitglieder erscheinen als Punkte in ihrer Klassenfarbe mit einem Ring in der Gildenfarbe statt als Klassensymbole.
- Listen lassen sich per Klick auf eine Spaltenüberschrift sortieren. Ein zweiter Klick dreht die Reihenfolge um, ein dritter zeigt wieder zuerst, wer online ist. Jede Seite merkt sich ihre Sortierung.
- Berufe lassen sich ein- und ausklappen und zeigen, wie viele Hersteller online sind.
- Überschriften und Hervorhebungen in der Gildenfarbe.
- Weltkarte: Ein Knopf mit dem Gildenwappen am linken Kartenrand blendet Gildenmitglieder ein oder aus. Er reiht sich bei den Knöpfen von Questie, Books on Map und RareScanner ein. Ausgeblendet werden keine Positionen angefragt.
- Behoben: Bei offener Karte standen die Punkte alle 50 Sekunden für 15 bis 20 Sekunden still.
- Weltkarte in großen Gilden: Nur wer auf einer Karte steht, die gerade jemand ansieht, schickt seine Position, und nur wenn sich sein Punkt bewegt. Der Verkehr hängt von der Zahl der Mitglieder auf den angesehenen Karten ab, nicht von der Größe der Gilde.
- Abgleich in großen Gilden: Helfer senden nichts mehr, was schon jemand anderes geschickt hat.
- Das Rezeptverzeichnis wird erst bei der ersten Suche aufgebaut, die Seite Berufe öffnet dadurch schneller.
- `/baker debug` erzwingt keine Speicherbereinigung mehr, die kurz ruckelte, und listet stattdessen die längsten Vorgänge. Addon-Nutzer werden an allen ankommenden Nachrichten erkannt, Nachrichten nach Art gezählt, ohne das Echo der eigenen.

## 0.2.1

- Abgleich in großen Gilden: Neue Nutzer fragen bei jedem Login nach allen Daten, bis eine Übertragung einmal vollständig war. Danach werden nur Änderungen seit dem letzten Logout abgefragt.
- Höchstens drei Mitglieder beantworten eine Abgleich-Anfrage, auf jedem Client dieselben. Für ihre eigenen Charaktere antworten die Besitzer weiterhin selbst.
- `/baker debug` zeigt den Stand des Erstabgleichs und den belegten Speicher.
- Das Öffnen der Seite erzeugt weniger Speicherabfall.

## 0.2.0

Erste öffentliche Version.

- Reiter CORE BAKERS im Fenster Gilde & Communitys mit den Seiten Berufe, Twinks, Schlüssel und Optionen. `/baker` öffnet ihn.
- Berufe: Herstellberufe mit Stufe und Rezepten, Rezeptsuche mit Herstellern und "3 von 12 online". Sammel- und Nebenberufe werden nicht erfasst.
- Twinks: pro WoW-Account zusammengefasst, Main wählbar. Gildennotizen mit einem eindeutigen Vornamen verknüpfen Mitglieder ohne Addon.
- Schlüssel: Obere Schwarzfelsspitze, Scholomance und Onyxia.
- Weltkarte: Gildenmitglieder mit dem Addon als Klassensymbole, solange jemand die Karte offen hat.
- Tooltip der Gildenliste mit Berufen, Twinks und Schlüsseln.
- Ruht in Schlachtfeldern, Arenen, Dungeons und Schlachtzügen. Nichts läuft in jedem Frame.
- `/baker debug`: Diagnosefenster mit Speicher und Rechenzeit.
