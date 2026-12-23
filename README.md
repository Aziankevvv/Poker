# Texas Hold'em fuer CC: Tweaked

Ein Tisch fuer zwei bis sechs Spieler mit sechs separaten Spielercomputern und einem gemeinsamen Anmeldemonitor. Das Programm nutzt die Nachrichtenformate von Mavrics CC-BlackjackMP-Bankanbindung und ist standardmaessig auf Bank-Computer-ID **6829** eingestellt. Das ist eine eigene Implementierung; das angegebene Roulette-Repository war beim Erstellen nicht abrufbar.

## Limit pro Bankkarte

Jede Karte kann 30 Haende spielen. Sind diese verbraucht, beginnt nach der Hand ein Cooldown von 15 Minuten. Wird das Limit nicht erreicht, werden die verbleibenden Haende eine Stunde nach der ersten Hand des Zyklus wieder aufgefuellt. Das Limit wird mit dem Tischspielstand gespeichert. Der Spielercomputer zeigt den Cooldown an.

## Dateien

- `poker_table.lua`: Tisch, Monitore, Laufwerk, Bank, Spielstand.
- `poker_player.lua`: Anzeige und Bedienung fuer einen Spieler.
- `poker_engine.lua`: Pokerregeln und Handauswertung; nur auf dem Tisch.
- `poker_felt.lua` zeichnet die sechs Plaetze, Karten und Animationen des 8 x 6-Tischs.
- `GitHub_Poker/` enthaelt die fertige Version mit `leaderboard_client.lua`. Die Lua-Dateien aus diesem Ordner gehoeren direkt auf den Branch `main` von `Aziankevvv/Poker`.
- `poker_draw.lua`: gemeinsame Karten- und Bildschirmdarstellung.
- `poker_guard.lua`: Passwortabfrage zum Beenden mit Ctrl+T; auf allen Pokercomputern.
- `poker_recover.lua`: Behandlung einer unklaren Bankbuchung; nur auf dem Tisch.
- `poker_guide.lua`: englische, per Touch scrollbar bedienbare Spielanleitung fuer einen eigenen Monitorcomputer.
- `update.lua`: aktualisiert die Programmdateien und bewahrt die Einstellungen und Spielstaende.
- `test_engine.lua`, `test_integration.lua`: automatische Tests und Simulation, kein Spielbetrieb.

## Hardware und Verkabelung

1. Ein Advanced Computer als Tisch, mit Modem, Bank-Diskettenlaufwerk und zwei **Advanced Monitors**. Modem und Peripherien muessen direkt oder ueber ein entsprechend verbundenes Netzwerk erreichbar sein.
2. Der nach oben gerichtete Tisch besteht aus **8 Bloecken Breite und 6 Bloecken Hoehe**. Die Feindarstellung verwendet 2 x 3 Bildpunkte pro Zeichen bei `setTextScale(0.5)`, ab 126 x 60 Zeichen. Die fuenf grossen Gemeinschaftskarten bleiben in der Tischmitte. Der Finger und der goldene Rahmen markieren den Spieler am Zug. Kleinere Monitore ab 39 x 19 Zeichen verwenden die kompakte Darstellung.
3. Ein separater Advanced Monitor fuer die gemeinsame Anmeldung. Mindestens 24 x 16 Zeichen bei Skalierung 0.5; zugehoeriges Diskettenlaufwerk am Tisch anschliessen. Spieler legen dort nacheinander ihre Bankdiskette ein und tippen die PIN ein.
4. Fuer jeden der bis zu sechs Spieler ein eigener Computer mit Advanced-Computer-Bildschirm oder eigenem Advanced Monitor und Modem. Diese Geraete zeigen die jeweiligen verdeckten Karten und nehmen Spielzuege entgegen. Die Computer muessen den Tisch erreichen; das Tischmodem muss ausserdem die Bank erreichen. Gewoehnliche Monitore sind nicht touchfaehig.

Bei verkabelten Netzwerken Modems an Kabeln und Peripherien aktivieren und im Programm deren tatsaechliche Namen verwenden. `peripherals` auf dem jeweiligen Computer zeigt die erkannten Peripherien; `id` zeigt die Computer-ID. Die Seiten in den Beispielwerten sind nur Platzhalter.

## Installation und Konfiguration

Kopiere auf den Tischcomputer in dasselbe Verzeichnis:

```
poker_table.lua
poker_felt.lua
poker_engine.lua
poker_draw.lua
poker_guard.lua
poker_recover.lua
```

Bei der Version aus `GitHub_Poker` gehoert auch `leaderboard_client.lua` auf den Tischcomputer. `install.lua` und `update.lua` erledigen dies automatisch.

Kopiere auf **jeden Spielercomputer** in dasselbe Verzeichnis:

```
poker_player.lua
poker_draw.lua
poker_guard.lua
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

### Sitzplaetze und Anlernen

Die vier bisherigen Computer 6841 bis 6844 sind anfangs weiter den Nummern 1 bis 4 zugeordnet. 5 und 6 sind frei. Die Positionen haben sich geaendert. Pruefe auch die alten Geraete. Der Hauptcomputer ist weiterhin 6840.

```
           Block 2             Block 7
           Tisch 5             Tisch 4
Tisch 6           5 grosse Karten      Tisch 3
           Tisch 1             Tisch 2
```

1. Vor dem Anlernen Geld auszahlen oder zwischen zwei Haenden `ALL OUT` bestaetigen. Gespeicherte Chips bleiben dem jeweiligen Konto zugeordnet.
2. Auf allen Spielercomputern `poker_player` starten. Jeder sucht zuerst das eingestellte Modem und prueft dann die uebrigen Seiten.
3. Am leeren Tisch `poker_table setup` starten. Die gewuenschte Position am Tisch oder `T1` bis `T6` am Anmeldemonitor antippen.
4. Am richtigen Spielercomputer `USE COMPUTER` fuer den eingebauten Bildschirm druecken. Fuer einen eigenen Advanced Monitor `LINK MONITOR` druecken und dann diesen Monitor beruehren. Ein Kabelmonitor muss am Netz des Spielercomputers sichtbar sein. Kleine Spielermonitore ab 15 x 10 Zeichen bei Textskalierung 0.5 erhalten eine kompakte Ansicht.
5. Die vorgeschlagene Computer-ID und den Bildschirm am Anmeldemonitor pruefen. `LINK` bestaetigt die Zuordnung. `CANCEL` verwirft den Vorschlag. Ein Wechsel zu einem anderen Platz gibt die fruehere Zuordnung frei. Zum Entfernen eines alten Geraets den Platz auswaehlen und `UNLINK`, dann `REMOVE` druecken.
6. Weitere Plaetze genauso einrichten. `DONE` oeffnet das Login. Die Zuordnungen liegen in den Tisch-Spielstaenden und bleiben bei Updates und `ALL OUT` erhalten. Spaeter gebaute Geraete koennen einzeln angelernt werden.

Fuer den automatischen Start am Spielercomputer `shell.run("poker_player")` in `startup.lua` eintragen. `poker_table setup` wird nur zum Einrichten von Plaetzen gebraucht.

Vor dem ersten Start der geschuetzten Version auf **jedem** Pokercomputer `edit /poker_admin.txt` oeffnen, das gewuenschte Admin-Passwort als einzige Zeile eingeben und speichern. Die Datei bleibt nur auf dem jeweiligen Minecraft-Computer und gehoert nicht ins GitHub-Repository. Ist sie nicht vorhanden oder leer, startet das Pokerprogramm nicht. Das Passwort ist gross-/kleinschreibungsabhaengig.

Erst Bank starten, dann auf dem Tisch `poker_table` und auf jedem Spielercomputer `poker_player` ausfuehren. Ein Spielercomputer kann auch nach dem Tisch starten. Das Tischprogramm bei laufenden Konten nicht durch ein anderes Programm ersetzen oder seine Spielstandsdateien loeschen.

Die Grafiken und Bewegungen des neuen Tischs basieren auf dem lokalen Blackjack-8x6 von Aziankevvv. Die zugehoerige Lizenz liegt im Upload-Ordner unter `LICENSE-Blackjack.txt`.

Fuer den automatischen Start auf dem Hauptcomputer 6840 reicht `shell.run("poker_table")` in `startup.lua`. Nach einem Serverneustart prueft der Tisch jede Sekunde, ob beide Monitore, das Laufwerk und die Modems bereit sind. Solange etwas fehlt, steht am Computer zum Beispiel `Waiting for table monitor (top)`. Sobald alle Geraete bereit sind, startet das Spiel automatisch.

Bleibt die Meldung dauerhaft stehen, mit Ctrl+T und Admin-Passwort beenden. Mit `peripherals` den angezeigten Anschluss oder Netzwerknamen mit der Konfiguration in `poker_table.lua` vergleichen und das Kabel sowie die Modems pruefen. Bei einer offenen Bankbuchung gilt weiterhin die Wiederherstellung weiter unten.

Wird waehrend des Spiels Ctrl+T gehalten, erscheint die Admin-Abfrage am Bildschirm des betreffenden Computers. Das Passwort eingeben und Enter druecken; Esc schliesst die Abfrage. Eine laufende Bankbuchung wird vor einem bestaetigten Programmende erst abgeschlossen oder als unklar gesichert. `Ctrl+R` (Neustart) und `Ctrl+S` (Ausschalten) werden von ComputerCraft selbst erzwungen und koennen durch ein Lua-Programm nicht gesperrt werden. Ein Passwort in einer lokalen Textdatei schuetzt ausserdem nicht gegen Personen, die Zugriff auf die Computerdateien haben.

## Bestehende Installation aktualisieren

Erst eine laufende Hand beenden, das Ergebnis abwarten und die Programme stoppen. Keine Aktualisierung ausfuehren, solange eine Bankbuchung unklar ist. Wenn `update.lua` und die neuen Programmdateien bereits im GitHub-Repository liegen, auf jedem betroffenen Computer im Ordner der Pokerprogramme starten:

```
wget run https://raw.githubusercontent.com/Aziankevvv/Poker/main/update.lua
```

Auf dem Hauptcomputer `1`, auf jedem Spielercomputer `2` eingeben. Das Update legt voruebergehend Sicherungen der Programmdateien an, uebernimmt die vorhandenen Einstellungen und laesst `poker_state_0` und `poker_state_1` unveraendert. Nach einem erfolgreichen Update loescht es die dabei neu erstellten Sicherungen. Bereits vorhandene Sicherungsdateien bleiben erhalten; bei einem Fehler bleiben die neuen Sicherungen fuer die Wiederherstellung liegen. Auf dem Hauptcomputer aktualisiert es Tischanzeige, Pokerregeln, Zeichenbibliothek und Wiederherstellung; auf Spielercomputern Spielerprogramm und Zeichenbibliothek. Bei einer Fehlermeldung nicht erneut Geld buchen oder die Sicherungen loeschen; die genaue Meldung pruefen.

## Anleitung auf eigenem Monitor

Fuer den 3 Bloecke breiten und 2 Bloecke hohen Anleitungsmonitor einen eigenen Computer und einen Advanced Monitor verwenden. Auf diesem Computer mit `wget run https://raw.githubusercontent.com/Aziankevvv/Poker/main/install.lua` den Installer starten und `3` auswaehlen. Er installiert `poker_guide.lua` und `poker_guard.lua`. Anschliessend wie bei den anderen Pokercomputern `/poker_admin.txt` lokal mit dem Admin-Passwort anlegen.

Mit `poker_guide` starten. Ein einzelner angeschlossener Monitor wird automatisch erkannt. Wenn mehrere Monitore ueber Kabel erreichbar sind, zeigt das Programm deren Namen an; dann zum Beispiel `poker_guide monitor_123` mit dem passenden Namen starten. Auf dem Anleitungsmonitor unten `UP` beziehungsweise `DOWN` antippen, um den englischen Text zu lesen. Die Kartenfarben werden als Symbole angezeigt. Das Programm passt sich der Monitorgroesse an und nutzt Textskalierung 0.5.

Fuer automatischen Start auf dem Anleitungscomputer `edit startup.lua` ausfuehren und `shell.run("poker_guide")` eintragen. Bei mehreren Monitoren stattdessen beispielsweise `shell.run("poker_guide", "monitor_123")` mit dem echten Namen verwenden. Fuer spaetere Updates auf diesem Computer `update.lua` ausfuehren und `3` auswaehlen.

## Anmeldung und Spielen

1. Bankdiskette in das zentrale Laufwerk stecken. Sie wird nach dem Einlesen ausgeworfen.
2. Auf dem Eingabemonitor PIN ueber das mittige Zahlenfeld eingeben und mit `OK` bestaetigen. Die PIN darf hoechstens fuenf Ziffern haben; kuerzere PINs sind moeglich. Auf ausreichend grossen Monitoren wird diese Ansicht vergroessert; sonst bleibt die normale Textgroesse erhalten. Die PIN wird nicht in den Spielstand geschrieben.
3. Optional ueber `JOKER: ON/OFF` einen Joker fuer den gesamten Tisch einschalten oder ausschalten. Der Schalter ist auch im Hauptmenue zu finden und kann nur zwischen Haenden geaendert werden. Dann einen freien Platz von `Table 1` bis `Table 6` antippen. Belegte oder noch nicht angelernte Plaetze sind grau. Die gewaehlte Tischnummer wird auf dem grossen Tischmonitor und auf dem zugehoerigen Spielercomputer angezeigt. Ein Tisch und ein Bankkonto koennen nur je einmal angemeldet sein.
4. Das Buy-in als ganze Zahl ueber das mittige Zahlenfeld eingeben; auf ausreichend grossen Monitoren ist die Ansicht wie beim PIN vergroessert. Es muss mindestens dem Big Blind entsprechen. Das Buy-in wird vom Bankkonto abgebucht und dem Tisch als Chipstack gutgeschrieben. Fuer jeden Spieler wiederholen.
5. Sobald mindestens zwei aktive Spieler Chips besitzen, startet nach einem sichtbaren Countdown von 15 Sekunden automatisch eine Hand. Nach dem Ergebnis und einem eventuellen Aufdecken beginnt der Countdown fuer die naechste Hand erneut. Die `START`-Tasten an den sechs Plaetzen und am Anmeldemonitor koennen weiterhin verwendet werden, um eine Hand sofort zu starten. Waehrend einer Hand oder beim Aufdecken sind sie deaktiviert. Wenn am Eingabemonitor eine Anmeldung, Auszahlung, Pause oder ein Reset bearbeitet wird, ist der Countdown angehalten und startet nach der Rueckkehr zum Hauptmenue erneut. Weniger als zwei aktive Spieler verhindern den automatischen Start.
6. Am eigenen Spielercomputer mit `FOLD`, `CHECK`/`CALL`, `RAISE` spielen. `RAISE` verlangt den **gesamten Einsatz dieser Setzrunde**, nicht den zusaetzlichen Betrag: bei Einsatz 10 bedeutet Raise auf 30 einen zusaetzlichen Einsatz von 20. Betrag ueber das Touch-Zahlenfeld oder die Tastatur eingeben. Tastaturkuerzel: F, C, R; Enter bestaetigt, Backspace loescht, Escape bricht ab. Fuer ein All-in bei einer Erhoehung den aktuellen Rundeneinsatz plus die verbleibenden Chips eingeben; ein zu kleiner Stack geht beim Call automatisch all-in.
7. Zum Verlassen nach einer beendeten Hand auf dem Anmeldemonitor `CASH OUT` druecken, dieselbe Diskette erneut einlegen und die PIN eingeben. Die verbleibenden Chips werden auf dieses Konto eingezahlt, danach wird der Platz frei. Ein Stack von null wird ohne Bankbuchung abgemeldet. Die Diskette kann alternativ direkt ohne Tastendruck eingelegt werden. Waehrend einer Hand sind An- und Abmeldung gesperrt; erst die Hand beenden. Im Auszahlungsbildschirm bricht `BACK` ab, ohne eine Buchung auszuloesen.

Am Anmeldemonitor gibt es zwischen den Haenden zusaetzlich:

- `SIT OUT`: Einen belegten Tisch auswaehlen, um ihn fuer neue Haende zu pausieren. Erneut auswaehlen aktiviert ihn wieder. Der Platz und seine Chips bleiben reserviert; mindestens zwei aktive Spieler sind zum Spielen noetig.
- `RESET`: Nach einer separaten Bestaetigung alle Plaetze freigeben. Dabei werden positive Chipstaende dauerhaft im Poker-Spielstand dem jeweiligen Konto zugeordnet, aber nicht an die Bank ueberwiesen. Auch bereits pausierte Spieler werden freigegeben. Neue Spieler koennen die Plaetze nutzen.
- `ALL OUT`: Meldet nach einer Bestaetigung zwischen Haenden alle Spieler ab und speichert ihre Chips genauso wie `RESET`. Auf schmalen Monitoren heisst die Taste `LOGOUT`.
- `OLD CHIPS`: Nach einem Reset die eigene Diskette einlegen und die PIN eingeben, um den gespeicherten Chipstand auf dasselbe Bankkonto auszahlen zu lassen. Solange altes Guthaben fuer ein Konto besteht, wird dieses zuerst ausgezahlt, bevor sich das Konto erneut einkaufen kann. Eine Auszahlung ist nur zwischen Haenden moeglich.

Auf sehr schmalen Eingabemonitoren heissen diese Tasten `PAUSE` und `OLD`.
Beim Druck auf `CASH OUT` oder `OLD CHIPS` erscheinen offene Guthaben mit dem damaligen Tisch und der Disketten-ID. Bei mehr als drei Eintraegen kann mit `<` und `>` geblaettert werden. Bei Guthaben, die mit einer aelteren Programmversion ohne Platzangabe gespeichert wurden, erscheint nur die Disketten-ID.

`RESET` und `SIT OUT` sind waehrend einer laufenden Hand und beim Aufdecken gesperrt. Die Spielstandsdateien enthalten auch die nach einem Reset gespeicherten Guthaben und duerfen nicht geloescht werden.

Waehrend einer laufenden Hand zeigt der Eingabemonitor `GAME IN PROGRESS` und den aktuellen Pot; nach der Hand erscheint wieder das Menue. Die Spielaktionen erfolgen weiterhin an den Spielercomputern.

Die Kartensymbole sind Herz, Karo, Kreuz und Pik. A, K, Q, J stehen fuer Ass, Koenig, Dame, Bube. Die Tischkarten sind fuer alle sichtbar. Von unten gesehen sitzen unten 1 und 2, rechts 3, oben 5 und 4 sowie links 6. Die Karten an den Plaetzen sind passend gedreht und bleiben waehrend der Hand verdeckt. Beim Showdown werden die Karten der nicht gefoldeten Spieler auf dem Tischmonitor gezeigt; endet die Hand durch Fold, bleiben sie verdeckt. Wenn ein All-in die verbleibenden Setzrunden beendet, werden Flop, Turn und River nacheinander angezeigt, bevor das Ergebnis erscheint.

## Regeln und Hausentscheidungen

Gespielt wird No-Limit Texas Hold'em ohne Rake und ohne Ante: zwei verdeckte Karten, Preflop, Flop, Turn und River, jeweils mit Setzrunde. Die Gemeinschaftskarten werden beim Aufdecken nacheinander in einer kurzen 2D-Drehung animiert; waehrenddessen warten die Spieler auf ihren naechsten Zug. Der Dealerbutton wandert im Uhrzeigersinn. Heads-up zahlt der Button den Small Blind und handelt preflop zuerst; nach dem Flop zuerst der Big Blind. Der Big Blind ist live und darf bei nur Calls checken oder erhoehen. Pro Strasse wird eine Karte verdeckt verbrannt.

Optional wird genau ein Joker in den gesamten Kartenstapel gemischt. Er ist eine Wildcard und ersetzt beim Bewerten jede beliebige Karte, die in den gewaehlten fuenf Karten nicht bereits enthalten ist. Es gelten weiterhin die normalen Handraenge; ein Fuenfling ist nicht moeglich. Ohne Joker wird der normale 52-Karten-Stapel verwendet.

Ein direkt rechts am Tischcomputer angeschlossener CC:Tweaked-Lautsprecher gibt unterschiedliche kurze Toene fuer Check, Call, Raise und Fold aus. Fehlt der Lautsprecher oder schlaegt die Ausgabe fehl, laeuft das Spiel ohne Ton weiter.

Gewertet wird die beste Kombination aus genau fuenf der sieben Karten. Ass kann bei A-2-3-4-5 niedrig sein. Die Farben haben keine Rangfolge. Gleichstaende teilen den jeweiligen Pot, verbleibende einzelne Chips gehen im Uhrzeigersinn ab links vom Button. All-ins erzeugen je nach eingezahltem Anteil Haupt- und Nebenpots; nicht gedeckte Ueberbetraege kommen zurueck. Ein zu kleiner All-in-Raise erlaubt Spielern, die bereits gehandelt haben, erst wieder eine Erhoehung, wenn sie insgesamt mindestens einer vollen Erhoehung gegenueberstehen. Alle Betragsangaben sind ganzzahlige Chips.

Spieler koennen sich nur zwischen Haenden anmelden oder auszahlen. Es gibt keine automatische Wiederauffuellung, keine Turnierblindstufen, keinen Timeout fuer Spieler und keine Gebuehr. Wer nicht handelt, haelt das Spiel an. Die Zugreihenfolge richtet sich nach den physischen Plaetzen im Uhrzeigersinn (1, 6, 5, 4, 3, 2). Freie oder pausierende Plaetze werden uebersprungen.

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
