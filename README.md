# Texas Hold'em fuer CC: Tweaked

Ein Tisch fuer zwei bis vier Spieler. Das Programm nutzt die Nachrichtenformate von Mavrics CC-BlackjackMP-Bankanbindung und ist standardmaessig auf Bank-Computer-ID **6829** eingestellt. Das ist eine eigene Implementierung; das angegebene Roulette-Repository war beim Erstellen nicht abrufbar.

## Dateien

- `poker_table.lua`: Tisch, Monitore, Laufwerk, Bank, Spielstand.
- `poker_player.lua`: Anzeige und Bedienung fuer einen Spieler.
- `poker_engine.lua`: Pokerregeln und Handauswertung; nur auf dem Tisch.
- `poker_draw.lua`: gemeinsame Karten- und Bildschirmdarstellung.
- `poker_recover.lua`: Behandlung einer unklaren Bankbuchung; nur auf dem Tisch.
- `test_engine.lua`, `test_integration.lua`: automatische Tests und Simulation, kein Spielbetrieb.

## Hardware und Verkabelung

1. Ein Advanced Computer als Tisch, mit Modem, Bank-Diskettenlaufwerk und zwei **Advanced Monitors**. Modem und Peripherien muessen direkt oder ueber ein entsprechend verbundenes Netzwerk erreichbar sein.
2. Der Tischmonitor soll laut Vorgabe 5 x 8 Monitorbloecke gross sein und nach oben zeigen. Das Programm benoetigt bei `setTextScale(0.5)` mindestens **39 Zeichen breit und 19 hoch**. CC:Tweaked begrenzt zusammenhaengende Monitore standardmaessig auf 8 x 6 Bloecke; daher die 8er-Seite als Bildschirmbreite ausrichten oder die Serverkonfiguration anpassen. Der Tisch zeigt die fuenf Gemeinschaftskarten als grosse Karten, Chipstaende, Einsaetze, Dealer, Spielstatus und Ergebnisse.
3. Ein separater Advanced Monitor fuer die gemeinsame Anmeldung. Mindestens 24 x 16 Zeichen bei Skalierung 0.5; zugehoeriges Diskettenlaufwerk am Tisch anschliessen. Spieler legen dort nacheinander ihre Bankdiskette ein und tippen die PIN ein.
4. Fuer jeden der bis zu vier Spieler ein eigener Computer mit Advanced-Computer-Bildschirm oder eigenem Advanced Monitor und Modem. Diese Geraete zeigen die jeweiligen verdeckten Karten und nehmen Spielzuege entgegen. Die Computer muessen den Tisch erreichen; das Tischmodem muss ausserdem die Bank erreichen. Gewoehnliche Monitore sind nicht touchfaehig.

Bei verkabelten Netzwerken Modems an Kabeln und Peripherien aktivieren und im Programm deren tatsaechliche Namen verwenden. `peripherals` auf dem jeweiligen Computer zeigt die erkannten Peripherien; `id` zeigt die Computer-ID. Die Seiten in den Beispielwerten sind nur Platzhalter.

## Installation und Konfiguration

Kopiere auf den Tischcomputer in dasselbe Verzeichnis:

```
poker_table.lua
poker_engine.lua
poker_draw.lua
poker_recover.lua
```

Kopiere auf **jeden Spielercomputer** in dasselbe Verzeichnis:

```
poker_player.lua
poker_draw.lua
```

Auf dem Tisch `edit poker_table.lua` oeffnen und am Dateianfang anpassen:

```
local CFG={bank=6829, atm='casino_1', modem='back', tableMonitor='top', inputMonitor='right', drive='left', smallBlind=5, bigBlind=10}
```

- `bank`: Rednet-Computer-ID des Bankservers; gewuenschter Standard 6829.
- `atm`: **genau der auf dem eigenen Bankserver registrierte ATM-/Casino-Name**. `casino_1` stammt aus der Blackjack-Vorlage und ist ein Beispiel, keine Garantie fuer die eigene Installation. Der Bankserver muss diesen Namen zulassen.
- `modem`, `tableMonitor`, `inputMonitor`, `drive`: tatsaechliche Seiten oder Netzwerknamen. Die Monitore muessen verschieden sein.
- `smallBlind`, `bigBlind`: ganzzahlige Chipbetraege, `smallBlind <= bigBlind`.

Auf jedem Spielercomputer `edit poker_player.lua` oeffnen und `SERVER_ID` auf die **Computer-ID des Tisches** setzen, nicht auf 6829. `MODEM` passend setzen. `MONITOR=nil` verwendet den Computerbildschirm; fuer einen angeschlossenen Monitor dessen Namen eintragen, beispielsweise `MONITOR='top'`.

Erst Bank starten, dann auf dem Tisch `poker_table` und auf jedem Spielercomputer `poker_player` ausfuehren. Ein Spielercomputer kann auch nach dem Tisch starten. Das Tischprogramm bei laufenden Konten nicht durch ein anderes Programm ersetzen oder seine Spielstandsdateien loeschen.

## Anmeldung und Spielen

1. Bankdiskette in das zentrale Laufwerk stecken. Sie wird nach dem Einlesen ausgeworfen.
2. Auf dem Eingabemonitor PIN ueber das Zahlenfeld eingeben und mit `OK` bestaetigen. Die PIN wird nicht in den Spielstand geschrieben.
3. Die Computer-ID des eigenen Spielercomputers eingeben und bestaetigen. Ein Computer und ein Bankkonto koennen nur je einmal angemeldet sein.
4. Das Buy-in als ganze Zahl eingeben; es muss mindestens dem Big Blind entsprechen. Das Buy-in wird vom Bankkonto abgebucht und dem Tisch als Chipstack gutgeschrieben. Fuer jeden Spieler wiederholen.
5. Sobald mindestens zwei Spieler Chips besitzen, auf dem Eingabemonitor `HAND STARTEN` druecken. Die naechste Hand wird nach ihrem Abschluss ebenfalls ueber diese Taste gestartet.
6. Am eigenen Spielercomputer mit `FOLD`, `CHECK`/`CALL`, `RAISE` spielen. `RAISE` verlangt den **gesamten Einsatz dieser Setzrunde**, nicht den zusaetzlichen Betrag: bei Einsatz 10 bedeutet Raise auf 30 einen zusaetzlichen Einsatz von 20. Betrag ueber das Touch-Zahlenfeld oder die Tastatur eingeben. Tastaturkuerzel: F, C, R; Enter bestaetigt, Backspace loescht, Escape bricht ab. Fuer ein All-in bei einer Erhoehung den aktuellen Rundeneinsatz plus die verbleibenden Chips eingeben; ein zu kleiner Stack geht beim Call automatisch all-in.
7. Zum Verlassen nach einer beendeten Hand dieselbe Diskette erneut einlegen und PIN eingeben. Die verbleibenden Chips werden auf dieses Konto eingezahlt. Ein Stack von null wird ohne Bankbuchung abgemeldet. Waehrend einer Hand sind An- und Abmeldung gesperrt.

Die Kartensymbole sind Herz, Karo, Kreuz und Pik. A, K, Q, J stehen fuer Ass, Koenig, Dame, Bube. Die Tischkarten sind fuer alle sichtbar. Beim Showdown werden die Karten der nicht gefoldeten Spieler auf dem Tischmonitor gezeigt; endet die Hand durch Fold, bleiben sie verdeckt.

## Regeln und Hausentscheidungen

Gespielt wird No-Limit Texas Hold'em ohne Rake und ohne Ante: zwei verdeckte Karten, Preflop, Flop, Turn und River, jeweils mit Setzrunde. Der Dealerbutton wandert im Uhrzeigersinn. Heads-up zahlt der Button den Small Blind und handelt preflop zuerst; nach dem Flop zuerst der Big Blind. Der Big Blind ist live und darf bei nur Calls checken oder erhoehen. Pro Strasse wird eine Karte verdeckt verbrannt.

Gewertet wird die beste Kombination aus genau fuenf der sieben Karten. Ass kann bei A-2-3-4-5 niedrig sein. Die Farben haben keine Rangfolge. Gleichstaende teilen den jeweiligen Pot, verbleibende einzelne Chips gehen im Uhrzeigersinn ab links vom Button. All-ins erzeugen je nach eingezahltem Anteil Haupt- und Nebenpots; nicht gedeckte Ueberbetraege kommen zurueck. Ein zu kleiner All-in-Raise erlaubt Spielern, die bereits gehandelt haben, erst wieder eine Erhoehung, wenn sie insgesamt mindestens einer vollen Erhoehung gegenueberstehen. Alle Betragsangaben sind ganzzahlige Chips.

Spieler koennen sich nur zwischen Haenden anmelden oder auszahlen. Es gibt keine automatische Wiederauffuellung, keine Turnierblindstufen, keinen Timeout fuer Spieler und keine Gebuehr. Wer nicht handelt, haelt das Spiel an. Neue Spieler setzen sich ans Ende der bestehenden Sitzreihenfolge.

## Bankunterbrechung und Wiederherstellung

Die Bankvorlage kennt weder Transaktions-IDs noch eine sichere Abfrage, ob eine einzelne alte Buchung ausgefuehrt wurde. Vor jeder Ab- oder Einzahlung speichert der Tisch deshalb eine offene Buchung. Geht die Antwort verloren oder startet der Computer waehrenddessen neu, **stoppt** das Spiel; die Buchung wird nicht automatisch wiederholt. Der Spielstand liegt abwechselnd in `poker_state_0` und `poker_state_1`. Beide Dateien vor manuellen Eingriffen sichern. Keine der Dateien loeschen, um die Sperre zu umgehen.

1. Tischprogramm beendet lassen. Konto, Betrag und Vorgang auf dem Tisch bzw. mit `poker_recover` ansehen. `wit` bedeutet Bankabbuchung beim Buy-in; `dep` bedeutet Bankgutschrift beim Auszahlen.
2. **Am Bankserver** durch Kontostand, Serverprotokoll und ggf. Administrator klaeren, ob genau diese Buchung bereits ausgefuehrt wurde. Eine nicht angekommene Antwort allein beweist weder Erfolg noch Misserfolg.
3. Auf dem Tisch `poker_recover` starten. Nur wenn sicher gebucht: `JA`; nur wenn sicher nicht gebucht: `NEIN`. Bei Unklarheit abbrechen und klaeren. `JA` uebernimmt die Buchung in den Tischspielstand; `NEIN` entfernt nur die Sperre. Das Programm fuehrt selbst keine Bankbuchung aus.
4. Danach `poker_table` erneut starten. Nach `NEIN` kann der Spieler den Vorgang selbst neu beginnen.

Wenn beide Spielstandsdateien unlesbar sind, startet das Programm absichtlich nicht mit einem leeren Tisch. Die Dateien und den Bankstatus sichern und manuell klaeren.

## Vertraulichkeit und Betrieb

Die Banknachrichten und das Spielerprotokoll verwenden Rednet ohne Verschluesselung oder kryptografische Authentifizierung. PINs und verdeckte Karten koennen von Computern mit Netzwerkzugriff mitgelesen, Nachrichten prinzipiell gefaelscht werden. Die Computer-IDs sind keine sichere Identitaetspruefung. Der Tischspielstand enthaelt laufende Karten und Chipstaende; der Betreiber des Tischcomputers kann sie lesen. Nur in einer vertrauenswuerdigen, abgeschirmten Minecraft-Umgebung verwenden. `math.random` ist kein manipulationssicherer Zufallsgenerator.

Die Bankintegration verwendet dieselben Felder wie Mavrics `game.lua`: `{'bal', konto, atm, pin}`, `{'wit', konto, betrag, atm, pin}` und `{'dep', konto, betrag, atm, pin}` auf Protokoll `banking`; Antworten `balR`, `witR`, `depR`. Andere oder modifizierte Bankserver koennen abweichen. Erst auf einem Testserver mit Testkonten und kleinen Betraegen ausprobieren. Netzwerk, Bankserver, Bildschirmaufbau und Wiederherstellung muessen im eigenen Minecraft-Aufbau praktisch geprueft werden.

## Quellen

- https://github.com/MavricMC/CC-BlackjackMP/blob/main/game.lua – Bankprotokoll und Beispiel-ATM-Name.
- https://github.com/Aziankevvv/Roulette – gewuenschte Referenz; beim Erstellen nicht abrufbar.
- https://worldpokerfederation.org/poker/how-to-play-poker/variants-and-rules/how-to-play-texas-holdem/ – Hold'em, Heads-up und Auswertung.
- https://www.pokertda.com/view-poker-tda-rules/ – Mindest-Raises und erneute Freigabe nach kurzen All-ins.
