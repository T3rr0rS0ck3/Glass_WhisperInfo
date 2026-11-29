# Glass Forever - Whisper Info

**Wer flüstert dich an? Klasse, Stufe, Gilde und Zone direkt im Flüsterfenster von Glass, dazu Buttons wie bei WIM: Einladen, Freund hinzufügen, /wer, Ignorieren und Name kopieren.**

Whisper Info ist ein Plugin für **Glass Forever**. Es macht die schlichten Flüsterfenster von Glass so praktisch wie WIM und behält dabei den Glass-Look. Du siehst sofort, mit wem du schreibst, und die wichtigsten Aktionen sind nur einen Klick entfernt.

---

## Funktionen

### Mit wem du schreibst
- **Klassensymbol** vor dem Namen (Größe einstellbar)
- **Stufe** in der Schwierigkeitsfarbe, **Volk**, **Gilde** und **Zone**, dazu „offline“, wenn bekannt
- Wahlweise **in eigener Zeile** unter dem Namen oder **direkt im Titel** hinter dem Namen, damit nichts doppelt steht
- Die Klasse fällt im Text weg, solange das Klassensymbol sie zeigt (auf Wunsch auch zusätzlich als Text)
- **Tooltip** mit allen Details: Gildenrang, Gildennotiz, Freund, Gildenmitglied, in deiner Gruppe, ignoriert und woher die Info stammt

### Buttons
- **In Gruppe einladen** (auch Battle.net-Freunde, die WoW spielen)
- **Als Freund hinzufügen**
- **Wer ist das?** (`/wer`)
- **Ignorieren** (zweiter Klick hebt es wieder auf)
- **Name kopieren**
- Als Spalte an der **rechten Seite** des Fensters im Glass-Look; Größe einstellbar, jeder Button einzeln abschaltbar
- Die Nachrichten rücken immer zur Seite, die Buttons **verdecken nie Text**

### Lädt die Infos von selbst
- Flüstert dich jemand an (oder du jemanden), schaut das Plugin die Person automatisch mit `/wer` nach
- Das Spiel erlaubt `/wer` von Addons nur direkt nach einem Tastendruck oder Klick – deshalb geht die Abfrage mit deinem **nächsten Tastendruck** raus, praktisch sofort
- Die Chatzeilen dieser automatischen Abfragen werden ausgeblendet; deine eigenen `/wer` bleiben sichtbar
- Keine Abfrage bei Gildenmitgliedern (die Gildenliste hat schon alles) und höchstens alle 15 Minuten pro Person

### Nutzt jede Quelle
Gildenliste, Freundesliste, Spiel von Battle.net-Freunden, `/wer`, Ziel, Mouseover und Gruppe sowie die Flüsternachricht selbst. Was es erfährt, **merkt es sich** (Standard 60 Tage, einstellbar).

### Einstellungen
Eine echte Einstellungsseite in den Spieloptionen unter **AddOns → Glass Forever → Whisper Info**, mit eigenem Logo: wo die Infos stehen, Größe des Klassensymbols, Schriftgröße von Titel und Infos, Buttongröße, einzelne Buttons, automatisches `/wer` und gespeicherte Infos.

### Sprachen
**Deutsch** und **Englisch** (richtet sich nach der Sprache des Spiels).

---

## Befehle

| Befehl | Beschreibung |
|---|---|
| `/gwi` | Einstellungen öffnen |
| `/gwi leiste` | Infozeile unter dem Namen an/aus |
| `/gwi titel` | Infos im Titel hinter dem Namen |
| `/gwi icon` | Klassensymbol an/aus |
| `/gwi auto` | Automatisches `/wer` an/aus |
| `/gwi reset` | Gespeicherte Spielerinfos löschen |

---

## Voraussetzung

**Glass Forever** mit eingeschalteten Flüsterfenstern (Glass-Optionen → Messages → Whisper windows).

Whisper Info ändert keine Datei von Glass: Es findet die Flüsterfenster von Glass und ergänzt sie. Ein Glass-Update macht es deshalb nicht kaputt.
