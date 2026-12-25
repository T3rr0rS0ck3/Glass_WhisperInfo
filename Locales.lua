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

  -- Default channel per chat window
  ["Default channel per chat window"] = "Standard-Channel pro Chatfenster",
  ["Default channel"] = "Standard-Channel",
  ["Unchanged"] = "Unverändert",
  ["%s (not joined)"] = "%s (nicht beigetreten)",
  ["Say"] = "Sagen",
  ["Yell"] = "Schreien",
  ["Guild"] = "Gilde",
  ["Officer"] = "Offizier",
  ["Party"] = "Gruppe",
  ["Raid"] = "Schlachtzug",
  ["Instance"] = "Instanz",
  ["The channel you type in when the window “%s” is open. Unchanged: the channel stays as it is. Also by right-clicking the window's tab. Not changed in instances and in combat; set when you're out again."] =
    "Der Channel, in den du schreibst, wenn das Fenster „%s“ offen ist. Unverändert: der Channel bleibt, wie er ist. Auch per Rechtsklick auf den Tab des Fensters. In Instanzen und im Kampf wird nichts umgestellt; das passiert, sobald du wieder draußen bist.",

  -- Messenger
  ["Whisper window style"] = "Stil der Flüsterfenster",
  ["Style"] = "Stil",
  ["Glass (windows)"] = "Glass (Fenster)",
  ["Messenger (chat list)"] = "Messenger (Chatliste)",
  ["Glass: Glass' own whisper windows. Messenger: one window like WhatsApp or iMessage, your chats on the left, the conversation on the right; the whisper button stays visible all the time (also /chats)."] =
    "Glass: die Flüsterfenster von Glass. Messenger: ein Fenster wie WhatsApp oder iMessage, links deine Chats, rechts der Verlauf; der Flüster-Button ist dann immer sichtbar (auch /chats).",
  ["Messenger colors"] = "Farben des Messengers",
  ["WhatsApp (green)"] = "WhatsApp (grün)",
  ["iMessage (blue)"] = "iMessage (blau)",
  ["The colors of the messenger window."] = "Die Farben des Messenger-Fensters.",
  ["Width of the chat list"] = "Breite der Chatliste",
  ["How wide the list of chats on the left of the messenger is. Also by dragging the edge between list and chat."] =
    "Wie breit die Liste der Chats links im Messenger ist. Geht auch durch Ziehen an der Kante zwischen Liste und Chat.",
  ["Battle.net friends: one chat for all their characters"] = "Battle.net-Freunde: ein Chat für alle Charaktere",
  ["Whispers with any character of a Battle.net friend go into that friend's one chat, and you write to them via Battle.net. Off: every character has a chat of its own."] =
    "Flüsternachrichten mit jedem Charakter eines Battle.net-Freundes landen in dem einen Chat dieses Freundes, und du schreibst ihm über Battle.net. Aus: jeder Charakter hat einen eigenen Chat.",
  ["Messenger font size"] = "Schriftgröße im Messenger",
  ["The size of the text in the messenger."] = "Die Größe der Schrift im Messenger.",
  ["Open the messenger for a new whisper"] = "Messenger bei neuer Flüsternachricht öffnen",
  ["A new whisper opens the messenger on that chat. If it's open on another chat, that chat stays and the new one shows a count."] =
    "Eine neue Flüsternachricht öffnet den Messenger mit diesem Chat. Ist er schon auf einem anderen Chat offen, bleibt der, und der neue zeigt eine Zahl.",
  ["Chats"] = "Chats",
  ["Search"] = "Suchen",
  ["No chats yet"] = "Noch keine Chats",
  ["Choose a chat on the left"] = "Wähle links einen Chat",
  ["No messages yet – say hello!"] = "Noch keine Nachrichten – sag Hallo!",
  ["Write a message"] = "Nachricht schreiben",
  ["Today"] = "Heute",
  ["Yesterday"] = "Gestern",
  ["You: %s"] = "Du: %s",
  ["to %s"] = "an %s",
  ["Message (hidden in instances)"] = "Nachricht (in Instanzen verborgen)",
  ["Message (hidden in instances) – the chat shows it"] = "Nachricht (in Instanzen verborgen) – steht im Chat",
  ["Remove from list"] = "Aus der Liste entfernen",
  ["Whispers"] = "Flüstern",
  ["Click: open the messenger"] = "Klick: Messenger öffnen",
  ["Right click: style"] = "Rechtsklick: Stil",
  ["The whisper couldn't be sent:"] = "Die Flüsternachricht konnte nicht gesendet werden:",
  ["This Battle.net friend isn't online."] = "Dieser Battle.net-Freund ist nicht online.",
  ["Whispers can't be sent from here in combat in instances. Yours to %s goes out when the fight ends."] =
    "Im Kampf in Instanzen kann von hier nicht geflüstert werden. Deine Nachricht an %s geht nach dem Kampf raus.",
  ["Glass' whisper windows were turned on (Glass › Whispers), the messenger needs them."] =
    "Die Flüsterfenster von Glass wurden eingeschaltet (Glass › Flüstern), der Messenger braucht sie.",
  ["The messenger style is off: /gwi > Whisper window style."] = "Der Messenger-Stil ist aus: /gwi › Stil der Flüsterfenster.",

  -- Settings: main chat
  ["Main chat"] = "Hauptchat",
  ["Order of the messages"] = "Reihenfolge der Nachrichten",
  ["Newest at the bottom"] = "Neueste unten",
  ["Newest on top"] = "Neueste oben",
  ["Where new messages appear in Glass' chat tabs. Newest on top: a new message comes in at the top and pushes the older ones down; scroll down for older messages. Separate windows and the combat log stay as they are; the fade at the top is off then."] =
    "Wo neue Nachrichten in den Chat-Tabs von Glass erscheinen. Neueste oben: eine neue Nachricht kommt oben rein und schiebt die älteren nach unten; nach unten scrollen für ältere Nachrichten. Abgelöste Fenster und das Kampflog bleiben, wie sie sind; das Ausblenden am oberen Rand ist dann aus.",

  -- Roll tab
  ["Roll"] = "Würfeln",
  ["Roll 1-%d"] = "Würfeln 1-%d",
  ["1-%d"] = "1-%d",
  ["Click rolls"] = "Klick würfelt",
  ["(offspec)"] = "(Offspec)",
  ["Create the tab “%s” for the rolls?\n\nThe interface reloads to finish."] =
    "Den Tab „%s“ für die Würfelergebnisse anlegen?\n\nDas Interface lädt dafür neu.",
  ["Create tab"] = "Tab anlegen",
  ["Roll tab"] = "Würfel-Tab",
  ["A chat tab “Roll” that shows the rolls: yours in gold, 1-99 marked as offspec; the other tabs leave them out. The first click opens the tab, a click while it's open rolls; its right-click menu has other ranges. Turning it on creates the tab, the interface reloads for that. Closing the tab turns it off."] =
    "Ein Chat-Tab „Würfeln“, der die Würfelergebnisse zeigt: deine in Gold, 1-99 als Offspec markiert; die anderen Tabs zeigen sie dann nicht mehr. Der erste Klick öffnet den Tab, ein Klick, während er offen ist, würfelt; sein Rechtsklick-Menü hat andere Bereiche. Einschalten legt den Tab an, dafür lädt das Interface neu. Den Tab schließen schaltet ihn aus.",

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
