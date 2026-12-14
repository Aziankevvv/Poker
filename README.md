# Texas Hold'em fuer CC: Tweaked

Ein Tisch fuer zwei bis vier Spieler. Das Programm nutzt die Nachrichtenformate von Mavrics CC-BlackjackMP-Bankanbindung und ist standardmaessig auf Bank-Computer-ID **6829** eingestellt. Das ist eine eigene Implementierung; das angegebene Roulette-Repository war beim Erstellen nicht abrufbar.

## Dateien

- `poker_table.lua`: Tisch, Monitore, Laufwerk, Bank, Spielstand.
- `poker_player.lua`: Anzeige und Bedienung fuer einen Spieler.
- `poker_engine.lua`: Pokerregeln und Handauswertung; nur auf dem Tisch.
- `poker_draw.lua`: gemeinsame Karten- und Bildschirmdarstellung.
- `poker_recover.lua`: Behandlung einer unklaren Bankbuchung; nur auf dem Tisch.
- `update.lua`: aktualisiert die Programmdateien und bewahrt die Einstellungen und Spielstaende.
- `test_engine.lua`, `test_integration.lua`: automatische Tests und Simulation, kein Spielbetrieb.

## Hardware und Verkabelung

1. Ein Advanced Computer als Tisch, mit Modem, Bank-Diskettenlaufwerk und zwei **Advanced Monitors**. Modem und Peripherien muessen direkt oder ueber ein entsprechend verbundenes Netzwerk erreichbar sein.
2. Der Tischmonitor soll laut Vorgabe 5 x 8 Monitorbloecke gross sein und nach oben zeigen. Das Programm benoetigt bei `setTextScale(0.5)` mindestens **39 Zeichen breit und 19 hoch**. CC:Tweaked begrenzt zusammenhaengende Monitore standardmaessig auf 8 x 6 Bloecke; daher die 8er-Seite als Bildschirmbreite ausrichten oder die Serverkonfiguration anpassen. Der Tisch zeigt die fuenf Gemeinschaftskarten gross in der Mitte. Ist die Anzeige bei Skalierung 0.5 mindestens 90 x 33 Zeichen gross, erscheinen auch Karten und gedrehte Platzbeschriftungen an den vier Seiten; kleinere Monitore verwenden eine kompakte Ansicht.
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
local CFG={bank=6829, atm='casino_1', modem='back', tableMonitor='top', inputMonitor='monitor_236', drive='drive_80', smallBlind=5, bigBlind=10}
local PLAYER_MODEM='bottom'
```

- `bank`: Rednet-Computer-ID des Bankservers; gewuenschter Standard 6829.
- `atm`: **genau der auf dem eigenen Bankserver registrierte ATM-/Casino-Name**. `casino_1` stammt aus der Blackjack-Vorlage und ist ein Beispiel, keine Garantie fuer die eigene Installation. Der Bankserver muss diesen Namen zulassen.
- `modem`: Modem fuer die Bank, hier `back`. `PLAYER_MODEM`: Modem fuer das Spielernetz, hier angenommen `bottom`; die tatsaechliche Verkabelung pruefen. Beide Modems werden geoeffnet. Wenn beide Verbindungen ueber dasselbe Modem laufen, kann `PLAYER_MODEM` auf denselben Namen gesetzt werden.
- `tableMonitor`, `inputMonitor`, `drive`: tatsaechliche Seiten oder Netzwerknamen. Hier ist `top` als Tischmonitor angenommen, `monitor_236` als Anmeldemonitor und `drive_80` als Laufwerk. Die Monitore muessen verschieden sein.
- `smallBlind`, `bigBlind`: ganzzahlige Chipbetraege, `smallBlind <= bigBlind`.

Direkt darunter sind die vier Spielercomputer vorkonfiguriert:

```
local PLAYER_COMPUTERS={6841,6842,6843,6844}
```

Die Reihenfolge entspricht Tisch 1, Tisch 2, Tisch 3 und Tisch 4. Wenn sich eine Computer-ID aendert, kann sie dort angepasst werden. Der Hauptcomputer hat in diesem Aufbau die ID 6840; diese wird bei `SERVER_ID` auf jedem Spielercomputer eingetragen.

Auf jedem Spielercomputer `edit poker_player.lua` oeffnen und `SERVER_ID` pruefen: Fuer den vorhandenen Tisch ist `6840` voreingestellt; dies ist die Computer-ID des Hauptcomputers, nicht die Bank-ID 6829. `MODEM` passend setzen. `MONITOR=nil` verwendet den Computerbildschirm; fuer einen angeschlossenen Monitor dessen Namen eintragen, beispielsweise `MONITOR='top'`.

Erst Bank starten, dann auf dem Tisch `poker_table` und auf jedem Spielercomputer `poker_player` ausfuehren. Ein Spielercomputer kann auch nach dem Tisch starten. Das Tischprogramm bei laufenden Konten nicht durch ein anderes Programm ersetzen oder seine Spielstandsdateien loeschen.

## Bestehende Installation aktualisieren

Erst eine laufende Hand beenden, das Ergebnis abwarten und die Programme stoppen. Keine Aktualisierung ausfuehren, solange eine Bankbuchung unklar ist. Wenn `update.lua` und die neuen Programmdateien bereits im GitHub-Repository liegen, auf jedem betroffenen Computer im Ordner der Pokerprogramme starten:

```
wget run https://raw.githubusercontent.com/Aziankevvv/Poker/main/update.lua
```

Auf dem Hauptcomputer `1`, auf jedem Spielercomputer `2` eingeben. Das Update legt voruebergehend Sicherungen der Programmdateien an, uebernimmt die vorhandenen Einstellungen und laesst `poker_state_0` und `poker_state_1` unveraendert. Nach einem erfolgreichen Update loescht es die dabei neu erstellten Sicherungen. Bereits vorhandene Sicherungsdateien bleiben erhalten; bei einem Fehler bleiben die neuen Sicherungen fuer die Wiederherstellung liegen. Auf dem Hauptcomputer aktualisiert es Tischanzeige, Pokerregeln, Zeichenbibliothek und Wiederherstellung; auf Spielercomputern Spielerprogramm und Zeichenbibliothek. Bei einer Fehlermeldung nicht erneut Geld buchen oder die Sicherungen loeschen; die genaue Meldung pruefen.

## Anmeldung und Spielen

1. Bankdiskette in das zentrale Laufwerk stecken. Sie wird nach dem Einlesen ausgeworfen.
2. Auf dem Eingabemonitor PIN ueber das mittige Zahlenfeld eingeben und mit `OK` bestaetigen. Die PIN darf hoechstens fuenf Ziffern haben; kuerzere PINs sind moeglich. Auf ausreichend grossen Monitoren wird diese Ansicht vergroessert; sonst bleibt die normale Textgroesse erhalten. Die PIN wird nicht in den Spielstand geschrieben.
3. Die Taste `Tisch 1`, `Tisch 2`, `Tisch 3` oder `Tisch 4` antippen. Belegte Tische sind grau. Die gewaehlte Tischnummer wird auf dem grossen Tischmonitor und auf dem zugehoerigen Spielercomputer angezeigt. Ein Tisch und ein Bankkonto koennen nur je einmal angemeldet sein.
4. Das Buy-in als ganze Zahl ueber das mittige Zahlenfeld eingeben; auf ausreichend grossen Monitoren ist die Ansicht wie beim PIN vergroessert. Es muss mindestens dem Big Blind entsprechen. Das Buy-in wird vom Bankkonto abgebucht und dem Tisch als Chipstack gutgeschrieben. Fuer jeden Spieler wiederholen.
5. Sobald mindestens zwei Spieler Chips besitzen, auf dem Eingabemonitor `HAND STARTEN` oder eines der vier `START`-Felder an den Seiten des grossen Tischmonitors druecken. Die Felder benoetigen einen Advanced Monitor. Die naechste Hand wird nach ihrem Abschluss auf dieselbe Weise gestartet. Waehrend einer Hand oder beim Aufdecken sind die START-Felder deaktiviert.
6. Am eigenen Spielercomputer mit `FOLD`, `CHECK`/`CALL`, `RAISE` spielen. `RAISE` verlangt den **gesamten Einsatz dieser Setzrunde**, nicht den zusaetzlichen Betrag: bei Einsatz 10 bedeutet Raise auf 30 einen zusaetzlichen Einsatz von 20. Betrag ueber das Touch-Zahlenfeld oder die Tastatur eingeben. Tastaturkuerzel: F, C, R; Enter bestaetigt, Backspace loescht, Escape bricht ab. Fuer ein All-in bei einer Erhoehung den aktuellen Rundeneinsatz plus die verbleibenden Chips eingeben; ein zu kleiner Stack geht beim Call automatisch all-in.
7. Zum Verlassen nach einer beendeten Hand auf dem Anmeldemonitor `AUSZAHLEN` druecken, dieselbe Diskette erneut einlegen und die PIN eingeben. Die verbleibenden Chips werden auf dieses Konto eingezahlt, danach wird der Platz frei. Ein Stack von null wird ohne Bankbuchung abgemeldet. Die Diskette kann alternativ direkt ohne Tastendruck eingelegt werden. Waehrend einer Hand sind An- und Abmeldung gesperrt; erst die Hand beenden. Im Auszahlungsbildschirm bricht `ABBR` ab, ohne eine Buchung auszuloesen.

Die Kartensymbole sind Herz, Karo, Kreuz und Pik. A, K, Q, J stehen fuer Ass, Koenig, Dame, Bube. Die Tischkarten sind fuer alle sichtbar. Die Sitzplaetze sind aus Sicht des Tischmonitors angeordnet: Tisch 1 unten, Tisch 2 rechts, Tisch 3 oben und Tisch 4 links. Die Karten an den Plaetzen sind passend gedreht und bleiben waehrend der Hand verdeckt. Beim Showdown werden die Karten der nicht gefoldeten Spieler auf dem Tischmonitor gezeigt; endet die Hand durch Fold, bleiben sie verdeckt. Wenn ein All-in die verbleibenden Setzrunden beendet, werden Flop, Turn und River nacheinander angezeigt, bevor das Ergebnis erscheint.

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

Sind beide Modems geoeffnet, sendet Rednet Nachrichten ueber beide; `modem` und `PLAYER_MODEM` trennen die Nachrichten nicht nach ihrem Inhalt. PINs und Spielnachrichten sind daher auf beiden erreichbaren Netzen mitlesbar.

Die Bankintegration verwendet dieselben Felder wie Mavrics `game.lua`: `{'bal', konto, atm, pin}`, `{'wit', konto, betrag, atm, pin}` und `{'dep', konto, betrag, atm, pin}` auf Protokoll `banking`; Antworten `balR`, `witR`, `depR`. Andere oder modifizierte Bankserver koennen abweichen. Erst auf einem Testserver mit Testkonten und kleinen Betraegen ausprobieren. Netzwerk, Bankserver, Bildschirmaufbau und Wiederherstellung muessen im eigenen Minecraft-Aufbau praktisch geprueft werden.

## Quellen

- https://github.com/MavricMC/CC-BlackjackMP/blob/main/game.lua – Bankprotokoll und Beispiel-ATM-Name.
- https://github.com/Aziankevvv/Roulette – gewuenschte Referenz; beim Erstellen nicht abrufbar.
- https://worldpokerfederation.org/poker/how-to-play-poker/variants-and-rules/how-to-play-texas-holdem/ – Hold'em, Heads-up und Auswertung.
- https://www.pokertda.com/view-poker-tda-rules/ – Mindest-Raises und erneute Freigabe nach kurzen All-ins.
