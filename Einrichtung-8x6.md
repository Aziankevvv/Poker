# Texas Hold’em für ComputerCraft · 8 × 6

## Sitzplan

Der Tisch liegt flach und zeigt nach oben. Du stehst an der Seite von Platz 1 und 2. Zähle die acht Blöcke von links nach rechts.

```text
             1   2   3   4   5   6   7   8
                [5]                 [4]
           ┌───────────────────────────────┐
           │                               │
       [6] │     ▯    ▯    ▯    ▯    ▯     │ [3]
           │                               │
           └───────────────────────────────┘
                [1]                 [2]
```

Jeder Platz hat einen eigenen Advanced Computer. Ein persönlicher Advanced Monitor ist optional. Bei 15 × 10 Zeichen mit Textgröße 0,5 schaltet der Spielercomputer auf die kompakte Ansicht. Der Anmeldemonitor mit Laufwerk bleibt separat.

## 1 · Dateien auf GitHub

Entpacke `Texas-Holdem-8x6.zip` oder öffne den Ordner `GitHub_Poker`. Lade den Inhalt direkt in das Hauptverzeichnis von [Aziankevvv/Poker](https://github.com/Aziankevvv/Poker) auf den Branch `main` hoch. Das Paket enthält elf Lua-Dateien und den Lizenztext der Blackjack-Vorlage. Die neue Datei `poker_felt.lua` gehört dazu. Der Installer erwartet die Dateien direkt neben `install.lua`.

Admin-Passwort, Spielstände, lokale Tests und Leaderboard-Daten bleiben auf ihren Geräten.

## 2 · Geräte vorbereiten

| Gerät am Hauptcomputer 6840 | Vorbelegung |
| --- | --- |
| 8 × 6 Advanced Monitor | `top` |
| Bank 6829 | Modem `back` |
| Spieler, Login und Diskettenlaufwerk | Kabelmodem `bottom` |
| Login | `monitor_236` |
| Laufwerk | `drive_80` |
| Lautsprecher | `right` |

Das Update übernimmt vorhandene Einstellungen. Bei geänderten Anschlüssen prüfe mit `peripherals` die Namen. Die gemeinsamen Geräte stehen am Anfang von `poker_table.lua`. Für die privaten Spielergeräte gibt es den Lernmodus.

**Bestehende Geräte**  
Lass die Hand ausspielen. Zahle aus oder wähle zwischen den Händen am Login `ALL OUT` und dann `YES`. Dabei bleiben die Chips zur späteren Auszahlung mit eigener Diskette und PIN gespeichert. Beende die Programme mit Strg+T und dem lokalen Admin-Passwort. Bei einer offenen Bankbuchung kläre erst den Vorgang. Sichere die vorhandenen `poker_state_0` und `poker_state_1`.

Führe in jedem bisherigen Poker-Programmordner die aktuelle Update-Version aus.

```text
wget run https://raw.githubusercontent.com/Aziankevvv/Poker/main/update.lua
```

Wähle am Hauptcomputer **1**, an jedem bisherigen Spielercomputer **2** und am separaten Anleitungscomputer bei Bedarf **3**. Ein zuvor gespeichertes altes Update kennt das neue Zeichenmodul noch nicht.

**Neue Spielercomputer**  
Verbinde das Kabelmodem mit dem Spielernetz. Der Spielercomputer sucht das Modem zuerst an der eingestellten Seite, dann an den übrigen Seiten. Starte die Installation und wähle **2**.

```text
wget run https://raw.githubusercontent.com/Aziankevvv/Poker/main/install.lua
```

Lege auf jedem neuen Gerät mit `edit /poker_admin.txt` eine lokale Datei mit dem Admin-Passwort in der ersten Zeile an. Auf jedem Spielercomputer ist Hauptcomputer 6840 voreingestellt. Du brauchst keine Liste mit den IDs der neuen Geräte.

## 3 · Computer und Bildschirme anlernen

1. Starte auf jedem vorhandenen Spielercomputer `poker_player`.
2. Starte auf dem leeren Hauptcomputer 6840 `poker_table setup`. Ist noch ein Konto angemeldet, gib die Plätze frei, beende das Programm und starte den Lernmodus erneut.
3. Tippe auf dem großen Tisch den gewünschten Platz oder auf dem Anmeldemonitor `T1` bis `T6` an. Die Spielercomputer zeigen das Angebot für diesen Platz an.
4. Gehe zum passenden Spielercomputer. Wähle dort `USE COMPUTER` für seinen eigenen Bildschirm. Für einen privaten Touchmonitor wähle `LINK MONITOR` und berühre anschließend genau diesen privaten Monitor. Sein Kabelmodem muss im Spielernetz aktiviert sein.
5. Prüfe auf dem Anmeldemonitor die erkannte Computer-ID und den Bildschirm. Drücke `LINK` zum Speichern oder `CANCEL` zum Verwerfen.
6. Wiederhole die Schritte für die anderen Plätze. Mit `DONE` öffnest du das normale Login-Menü.

Beim ersten Umstieg bleiben 6841 bis 6844 den Nummern 1 bis 4 zugeordnet. Prüfe sie wegen der neuen Sitzordnung. Wenn du einen Computer einem anderen Platz zuweist, gibt der Tisch seine alte Position frei. Einen Platz kannst du im Lernmodus auch mit `UNLINK` und `REMOVE` einzeln zurücksetzen. Beides lässt die gespeicherten Guthaben unberührt.

Du kannst mit zwei Geräten anfangen und später weitere einzeln anlernen. Die Zuordnungen bleiben über Neustarts, Updates und `ALL OUT` hinweg erhalten. Die Spielstände deshalb aufbewahren.

## 4 · Normaler Start und Proberunde

Für den automatischen Start reicht auf dem Hauptcomputer in `startup.lua`

```lua
shell.run("poker_table")
```

Auf jedem Spielercomputer steht in dessen `startup.lua`

```lua
shell.run("poker_player")
```

Prüfe zuerst mit zwei Testkonten und kleinem Einsatz, ob jeder seine Karten am richtigen Platz sieht. Am Login Diskette einlegen, PIN eingeben, Platz wählen und Chips kaufen. `JOKER: ON` mischt genau einen Joker für den gesamten Tisch ein. Der Schalter ist zwischen den Händen verfügbar.

Ab zwei aktiven Spielern beginnt die Hand nach 15 Sekunden. `START` zieht den Beginn vor. Der Finger und der goldene Rahmen zeigen, wer am Zug ist. Die Platzkarten bleiben bis zum Showdown verdeckt. Gefoldete Hände bleiben geheim. `CASH OUT` zahlt aus, `OLD CHIPS` ruft zurückgelegte Guthaben auf.

Rednet überträgt Spiel- und Banknachrichten unverschlüsselt. Verwende ein vertrauenswürdiges Netz. Das Anlernen ordnet Geräte zu und ersetzt keine Netzwerksicherheit.
