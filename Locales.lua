-- Glass Forever - Whisper Info: localization
-- The keys are the English texts. English is the default and the fallback for
-- every client; only deDE gets German translations.
local _, ns = ...

local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L

if GetLocale() ~= "deDE" then return end

local T = {
  -- Info
  ["Battle.net"] = "Battle.net",
  ["– not in WoW"] = "– nicht in WoW",
  ["– offline"] = "– offline",
  ["no guild"] = "keine Gilde",
  ["Searching…"] = "Suche…",
  ["No info – click the magnifier (/who)"] = "Keine Infos – Lupe klicken (/wer)",
  ["offline"] = "offline",

  -- Tooltip
  ["Level %d"] = "Stufe %d",
  ["No guild"] = "Keine Gilde",
  ["Note: %s"] = "Notiz: %s",
  ["Online"] = "Online",
  ["Offline"] = "Offline",
  ["guild member"] = "Gildenmitglied",
  ["friend"] = "Freund",
  ["in your group"] = "in deiner Gruppe",
  ["ignored"] = "ignoriert",
  ["Source: %s"] = "Quelle: %s",
  ["guild roster"] = "Gildenliste",
  ["friends list"] = "Freundesliste",
  ["/who"] = "/wer",
  ["seen (target / group)"] = "gesehen (Ziel / Gruppe)",
  ["whisper"] = "Flüsternachricht",
  ["just now"] = "gerade eben",
  ["%d min ago"] = "vor %d Min.",
  ["%d h ago"] = "vor %d Std.",
  ["%d days ago"] = "vor %d Tagen",

  -- Buttons
  ["Invite to group"] = "In Gruppe einladen",
  ["Add as friend"] = "Als Freund hinzufügen",
  ["Who is this? (/who)"] = "Wer ist das? (/wer)",
  ["Ignore"] = "Ignorieren",
  ["Copy name"] = "Name kopieren",
  ["Not playing WoW right now."] = "Spielt gerade kein WoW.",
  ["Already in your group."] = "Ist schon in deiner Gruppe.",
  ["Already your Battle.net friend."] = "Ist schon dein Battle.net-Freund.",
  ["Already on your friends list."] = "Ist schon in deiner Freundesliste.",
  ["Looks up level, guild and zone."] = "Sucht Stufe, Gilde und Zone.",
  ["Battle.net friends are blocked in the friends list."] = "Battle.net-Freunde werden in der Freundesliste blockiert.",
  ["Ignored – click: stop ignoring."] = "Wird ignoriert – Klick: nicht mehr ignorieren.",

  -- Chat commands
  ["Info line %s"] = "Infozeile %s",
  ["Info %s"] = "Infos %s",
  ["in the title"] = "im Titel",
  ["on its own line"] = "in eigener Zeile",
  ["Class icon %s"] = "Klassensymbol %s",
  ["Automatic /who for whispers %s"] = "Automatisches /wer bei Flüsternachrichten %s",
  ["on"] = "an",
  ["off"] = "aus",
  ["Stored player info deleted"] = "Gespeicherte Spielerinfos gelöscht",
  ["/gwi – open the settings"] = "/gwi – Einstellungen öffnen",
  ["/gwi bar – info line under the name on/off"] = "/gwi leiste – Infozeile unter dem Namen an/aus",
  ["/gwi title – info in the title, after the name"] = "/gwi titel – Infos im Titel hinter dem Namen",
  ["/gwi icon – class icon in front of the name on/off"] = "/gwi icon – Klassensymbol vor dem Namen an/aus",
  ["/gwi auto – automatic /who for whispers on/off"] = "/gwi auto – automatisches /wer bei Flüsternachrichten an/aus",
  ["/gwi reset – delete stored player info"] = "/gwi reset – gespeicherte Spielerinfos löschen",

  -- Settings: header
  ["Plugin for Glass · Version %s"] = "Plugin für Glass · Version %s",
  ["Class, level, guild and zone in the whisper window, plus buttons like WIM."] =
    "Klasse, Stufe, Gilde und Zone im Flüsterfenster, dazu Buttons wie bei WIM.",
  ["The settings page couldn't be created:"] = "Einstellungsseite konnte nicht erstellt werden:",

  -- Settings: whisper windows
  ["Whisper windows"] = "Flüsterfenster",
  ["Show the info"] = "Infos anzeigen",
  ["On its own line under the name"] = "In eigener Zeile unter dem Namen",
  ["In the title, after the name"] = "Im Titel hinter dem Namen",
  ["Off"] = "Aus",
  ["Where level, race, guild and zone are shown. In the title they need no line of their own, so the messages get more room; the tooltip over the title shows the details."] =
    "Wo Stufe, Volk, Gilde und Zone stehen. Im Titel braucht es keine eigene Zeile, die Nachrichten haben dann mehr Platz; Details zeigt der Tooltip über dem Titel.",
  ["Class icon in front of the name"] = "Klassensymbol vor dem Namen",
  ["The round class icon in the window's title"] = "Das runde Klassensymbol im Titel des Fensters",
  ["Class icon size"] = "Größe des Klassensymbols",
  ["Size of the class icon in front of the name. The title bar gets taller when needed."] =
    "Größe des Klassensymbols vor dem Namen. Die Titelleiste wird bei Bedarf höher.",
  ["Title font size"] = "Schriftgröße des Titels",
  ["Size of the name in the title. All the way left: as in Glass' settings. The title bar gets taller when needed."] =
    "Größe des Namens im Titel. Ganz links: wie in den Glass-Einstellungen. Die Titelleiste wird bei Bedarf höher.",
  ["as Glass"] = "wie Glass",
  ["Class as text too"] = "Klasse zusätzlich als Text",
  ["The class as a word in the info as well. Without the class icon it's always shown as text."] =
    "Die Klasse auch als Wort in den Infos. Ohne Klassensymbol steht sie immer als Text da.",
  ["Info font size"] = "Schriftgröße der Infos",
  ["Size of the info. All the way left: as the title font in Glass' settings. In the title at most what fits."] =
    "Größe der Infos. Ganz links: so groß wie die Titelschrift in den Glass-Einstellungen. Im Titel höchstens so groß, wie hineinpasst.",
  ["as the title"] = "wie der Titel",

  -- Settings: buttons
  ["Buttons on the right side"] = "Buttons rechts im Fenster",
  ["Button size"] = "Buttongröße",
  ["Size of the buttons on the right side. If the window is too low for all of them in one column, a second column is added. The messages always move far enough left that the buttons cover nothing."] =
    "Größe der Buttons an der rechten Seite. Ist das Fenster zu niedrig für alle untereinander, kommt eine zweite Spalte dazu. Die Nachrichten rücken immer so weit nach links, dass die Buttons nichts verdecken.",
  ["Show the button “%s” on the right side of the window"] = "Den Button „%s“ rechts im Fenster zeigen",

  -- Settings: loading info
  ["Loading info"] = "Infos laden",
  ["Automatic /who for whispers"] = "Automatisch /wer bei Flüsternachrichten",
  ["Whoever whispers you (or whom you whisper) is looked up with /who by itself: with your next key press or click, as the game doesn't allow /who from addons without one. Not for guild members, and at most every 15 minutes per person."] =
    "Wer dich anflüstert (oder wen du anflüsterst), wird von selbst mit /wer nachgeschaut: mit deinem nächsten Tastendruck oder Klick, denn ohne den lässt das Spiel /wer von Addons nicht zu. Nicht bei Gildenmitgliedern und nicht öfter als alle 15 Minuten pro Person.",
  ["Hide automatic /who lines in the chat"] = "Automatische /wer-Zeilen im Chat ausblenden",
  ["Don't show the chat lines “[Name]: Level 60 …” of an automatic lookup. Your own /who stays visible."] =
    "Die Chatzeilen „[Name]: Stufe 60 …“ einer automatischen Abfrage nicht im Chat zeigen. Deine eigenen /wer-Abfragen bleiben sichtbar.",

  -- Settings: stored info
  ["Stored info"] = "Gespeicherte Infos",
  ["Keep info"] = "Infos behalten",
  ["How long the plugin remembers level, guild etc. of people you whispered with (cleaned up at the next login)"] =
    "So lange merkt sich das Plugin Stufe, Gilde usw. von Leuten, mit denen du geflüstert hast (wird beim nächsten Einloggen aufgeräumt)",
  [" days"] = " Tage",
  ["Stored players"] = "Gespeicherte Spieler",
  ["Stored players: %d"] = "Gespeicherte Spieler: %d",
  ["Delete all"] = "Alle löschen",
  ["Deletes all stored info about players"] = "Löscht alle gespeicherten Infos über Spieler",
  ["Glass Forever – Whisper Info:\nDelete all stored player info?"] =
    "Glass Forever – Whisper Info:\nAlle gespeicherten Spielerinfos löschen?",
}

for key, value in pairs(T) do L[key] = value end
