----
-- Glass Forever - Whisper Info
--
-- Plugin for Glass' whisper windows, like WIM: under the title a bar with
-- who you're talking to (class icon, level, race, class, guild, zone) and
-- buttons to invite them, add them as a friend, look them up (/who), ignore
-- them and copy their name.
--
-- Glass keeps its windows to itself, so the plugin finds them by their names
-- (GlassWhisperWindow1, 2, ...) and adds to them; Glass' own files stay as
-- they are, an update of Glass doesn't undo it.
--
-- Where the information comes from, best first:
--   your guild's roster, your friends list, a Battle.net friend's game,
--   a /who (the magnifier), the player as target, mouseover or in your
--   group, and the whisper itself (class and race only).
-- What's learned is kept between sessions (GlassWhisperInfoDB).

local _, ns = ...
local L = ns.L
local Glass = _G.Glass
if not Glass then return end

local ICONS = "Interface\\AddOns\\Glass_WhisperInfo\\Icons\\"
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
local TITLE_HEIGHT, INPUT_HEIGHT = 22, 22 -- as in Glass' Whispers.lua
local BAR_HEIGHT = 18
local GOLD = { r = 0.875, g = 0.729, b = 0.412 } -- Glass' gold (apache)
local CHAT = "|cffdfba69Glass Whisper Info|r:"

local C_FriendList = _G.C_FriendList
local C_BattleNet = _G.C_BattleNet
local GameTooltip = _G.GameTooltip

local db
local windows = {}     -- the Glass windows the bar was added to
local roster = {}      -- key -> your guild's member (this session)
local pendingWho = {}  -- key -> time a /who was sent from a bar

local function Readable(value)
  return not (_G.issecretvalue and _G.issecretvalue(value))
end

local function Text(value)
  if value == nil or not Readable(value) or type(value) ~= "string" or value == "" then return nil end
  return value
end

-- "Name-Realm" -> "name"
local function Key(name)
  name = Text(name)
  if not name then return nil end
  return (name:match("^([^%-]+)") or name):lower()
end

local function Short(name)
  name = Text(name)
  return name and (name:match("^([^%-]+)") or name) or nil
end

----
-- Classes from their shown name ("Krieger" -> "WARRIOR")

local classByName
local function ClassFile(localized)
  localized = Text(localized)
  if not localized then return nil end
  if not classByName then
    classByName = {}
    for _, names in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
      for file, name in pairs(names) do classByName[name:lower()] = file end
    end
  end
  if _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[localized:upper()] then return localized:upper() end
  return classByName[localized:lower()]
end

-- "Nachtelf Krieger" -> "Nachtelf", "Krieger" (the class is at the end)
local function SplitRaceClass(text)
  text = Text(text)
  if not text then return nil, nil end
  ClassFile("x") -- (fills classByName)
  local lower = text:lower()
  for name in pairs(classByName) do
    if #lower > #name and lower:sub(-#name) == name then
      return text:sub(1, -#name - 2), text:sub(-#name)
    end
  end
  return nil, text
end

local function ClassColor(class)
  local color = class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
  if color then return color.r, color.g, color.b end
  return 0.8, 0.8, 0.8
end

local function Hex(r, g, b)
  return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end

----
-- What's known about people

local function GlassSaved()
  return Glass.db and Glass.db.char and Glass.db.char.whisperConversations or {}
end

-- Someone worth remembering: you whispered with them
local function Known(key)
  if not key then return false end
  if db.players[key] then return true end
  local saved = GlassSaved()
  if saved["w:"..key] then return true end
  for other in pairs(saved) do
    if type(other) == "string" and other:sub(1, 2 + #key + 1) == "w:"..key.."-" then return true end
  end
  return false
end

local Refresh -- (below)
local QueueWho, TryWho -- (below: /who by itself)

-- fields: level, class, className, race, guild (false: none), zone, source
local function Remember(name, fields, force)
  local key = Key(name)
  if not key or not (force or Known(key)) then return end
  local entry = db.players[key] or {}
  db.players[key] = entry
  entry.name = Short(name) or entry.name
  for field, value in pairs(fields) do
    if value ~= nil and Readable(value) then entry[field] = value end
  end
  entry.seen = time()
  Refresh(key)
end

----
-- The sources

-- The whisper: class and race from who sent it
local function FromWhisper(_, _, sender, ...)
  if not Text(sender) then return end
  -- The /who first: also for whispers you send, whose GUID is your own
  QueueWho(sender)
  local guid = select(10, ...)
  if not Text(guid) or not _G.GetPlayerInfoByGUID then return end
  if guid == _G.UnitGUID("player") then return end
  local className, class, race = _G.GetPlayerInfoByGUID(guid)
  if not Readable(class) then return end
  Remember(sender, { class = class, className = className, race = race }, true)
end

-- A player you can see: target, mouseover, focus, your group
local function FromUnit(unit)
  if not (_G.UnitExists(unit) and _G.UnitIsPlayer(unit)) then return end
  local name = _G.UnitName(unit)
  if not Text(name) or not Known(Key(name)) then return end
  local className, class = _G.UnitClass(unit)
  local race = _G.UnitRace(unit)
  local level = _G.UnitLevel(unit)
  local guild = _G.GetGuildInfo(unit)
  local fields = { class = class, className = className, race = race, source = "unit" }
  if Readable(level) and level and level > 0 then fields.level = level end
  if Text(guild) then fields.guild = guild end
  Remember(name, fields)
end

local function FromGroup()
  local count = _G.GetNumGroupMembers and _G.GetNumGroupMembers() or 0
  local prefix = (_G.IsInRaid and _G.IsInRaid()) and "raid" or "party"
  for i = 1, count do FromUnit(prefix..i) end
end

-- Your guild
local function FromGuild()
  wipe(roster)
  if not (_G.IsInGuild and _G.IsInGuild()) then return end
  local guildName = _G.GetGuildInfo("player")
  local count = _G.GetNumGuildMembers and _G.GetNumGuildMembers() or 0
  for i = 1, count do
    local name, rank, _, level, className, zone, note, _, online, _, class = _G.GetGuildRosterInfo(i)
    local key = Key(name)
    if key then
      roster[key] = {
        level = level, className = className, class = class or ClassFile(className),
        zone = Text(zone), online = online, rank = Text(rank), note = Text(note), guild = guildName,
        fullName = name,
      }
    end
  end
  for key in pairs(roster) do
    if db.players[key] then
      local member = roster[key]
      Remember(member.fullName, { level = member.level, class = member.class, className = member.className, guild = member.guild })
    end
  end
  Refresh()
end

-- /who: the list's results
local function FromWhoList()
  if not (C_FriendList and C_FriendList.GetNumWhoResults) then return end
  local count = C_FriendList.GetNumWhoResults() or 0
  for i = 1, count do
    local info = C_FriendList.GetWhoInfo(i)
    local key = info and Key(info.fullName)
    if key and (pendingWho[key] or Known(key)) then
      pendingWho[key] = nil
      Remember(info.fullName, {
        level = info.level, race = Text(info.raceStr), className = Text(info.classStr),
        class = info.filename or ClassFile(info.classStr),
        guild = Text(info.fullGuildName) or false, zone = Text(info.area), source = "who",
      }, true)
    end
  end
end

-- /who with few results comes as chat lines ("[Name]: Stufe 60 Nachtelf
-- Krieger <Gilde> - Darnassus"): read back with the game's own wording
local whoPatterns
local function FormatPattern(format)
  if type(format) ~= "string" then return nil end
  format = format:gsub("%%%d%$", "%%")
  local pattern = format:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  pattern = pattern:gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
  return "^"..pattern.."$"
end

local function FromWhoLine(_, text)
  text = Text(text)
  if not text or not next(pendingWho) and not text:find("|Hplayer:", 1, true) then return end
  if not whoPatterns then
    whoPatterns = {
      { FormatPattern(_G.WHO_LIST_GUILD_FORMAT), true },
      { FormatPattern(_G.WHO_LIST_FORMAT), false },
    }
  end
  for _, entry in ipairs(whoPatterns) do
    local pattern, hasGuild = entry[1], entry[2]
    if pattern then
      local captures = { text:match(pattern) }
      if #captures >= 6 then
        local _, name, level, race, class = unpack(captures)
        local guild, zone
        if hasGuild then guild, zone = captures[6], captures[7] else zone = captures[6] end
        local key = Key(name)
        if key and (pendingWho[key] or Known(key)) then
          pendingWho[key] = nil
          local raceName, className = SplitRaceClass(race.." "..class)
          Remember(name, {
            level = tonumber(level), race = raceName, className = className, class = ClassFile(className),
            guild = Text(guild) or false, zone = Text(zone), source = "who",
          }, true)
        end
        return
      end
    end
  end
end

-- A Battle.net friend's account from their BattleTag
local function BNetFriend(tag)
  if not (tag and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return nil end
  local count = _G.BNGetNumFriends and _G.BNGetNumFriends() or 0
  for i = 1, count do
    local info = C_BattleNet.GetFriendAccountInfo(i)
    if info and info.battleTag == tag then return info end
  end
end

----
-- Everything about the person of a window, from all sources

local function Info(conversation)
  local info = { bn = conversation.bn }
  local name = conversation.target
  if conversation.bn then
    name = nil
    -- (a friend the game gives no BattleTag: the messenger found them by id)
    local account = conversation.account or BNetFriend(conversation.tag)
    local game = account and account.gameAccountInfo
    info.account = account
    if game and game.isOnline and game.clientProgram == _G.BNET_CLIENT_WOW and Text(game.characterName) then
      name = game.characterName
      info.realm = Text(game.realmName)
      info.level = game.characterLevel
      info.className = Text(game.className)
      info.class = ClassFile(game.className)
      info.race = Text(game.raceName)
      info.zone = Text(game.areaName)
      info.online = true
      info.source = "bnet"
    else
      info.online = account and account.gameAccountInfo and account.gameAccountInfo.isOnline or false
      info.notInWoW = true
    end
  end
  info.name = Short(name)
  local key = Key(name)
  info.key = key
  if not key then return info end

  local function Fill(source, from)
    if not from then return end
    for _, field in ipairs({ "level", "class", "className", "race", "guild", "zone", "rank", "note" }) do
      if info[field] == nil and from[field] ~= nil then info[field] = from[field] end
    end
    if info.online == nil and from.online ~= nil then info.online = from.online end
    info.source = info.source or source
  end

  local member = roster[key]
  if member then
    Fill("guild", member)
    info.inGuild = true
  end
  if C_FriendList and C_FriendList.GetFriendInfo then
    local friend = C_FriendList.GetFriendInfo(info.name)
    if friend then
      info.friend = true
      Fill("friends", {
        level = friend.level and friend.level > 0 and friend.level or nil,
        className = Text(friend.className), class = ClassFile(friend.className),
        zone = Text(friend.area), online = friend.connected,
      })
    end
  end
  local saved = db.players[key]
  if saved then
    Fill(saved.source or "whisper", saved)
    info.seen = saved.seen
  end
  if not info.class and conversation.class then info.class = conversation.class end
  info.ignored = C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(info.name) or false
  info.grouped = (_G.UnitInParty and _G.UnitInParty(info.name)) or (_G.UnitInRaid and _G.UnitInRaid(info.name)) or false
  return info
end

local SOURCES = {
  guild = L["guild roster"], friends = L["friends list"], bnet = L["Battle.net"], who = L["/who"],
  unit = L["seen (target / group)"], whisper = L["whisper"],
}

local function Ago(seen)
  if not seen then return nil end
  local minutes = math.floor((time() - seen) / 60)
  if minutes < 1 then return L["just now"] end
  if minutes < 60 then return L["%d min ago"]:format(minutes) end
  local hours = math.floor(minutes / 60)
  if hours < 48 then return L["%d h ago"]:format(hours) end
  return L["%d days ago"]:format(math.floor(hours / 24))
end

local function LevelText(level)
  if not level or not Readable(level) or level <= 0 then return nil end
  local color = _G.GetQuestDifficultyColor and _G.GetQuestDifficultyColor(level)
  if color then return Hex(color.r, color.g, color.b)..level.."|r" end
  return tostring(level)
end

-- The info: "60 Nachtelf Krieger <Gilde> Darnassus" (withClass: the class
-- as text too; left out when the class icon shows it)
local function Summary(info, withClass)
  if info.bn and info.notInWoW then
    return "|cff82c5ff"..L["Battle.net"].."|r |cff808080"..(info.online and L["– not in WoW"] or L["– offline"]).."|r"
  end
  local parts = {}
  local level = LevelText(info.level)
  if level then table.insert(parts, level) end
  if info.race then table.insert(parts, "|cffd0d0d0"..info.race.."|r") end
  if withClass and (info.className or info.class) then
    local r, g, b = ClassColor(info.class)
    table.insert(parts, Hex(r, g, b)..(info.className or info.class).."|r")
  end
  if info.guild then
    table.insert(parts, "|cff40ff40<"..info.guild..">|r")
  elseif info.guild == false then
    table.insert(parts, "|cff808080"..L["no guild"].."|r")
  end
  if info.zone then table.insert(parts, "|cff999999"..info.zone.."|r") end
  if #parts == 0 then
    if info.key and pendingWho[info.key] then return "|cff808080"..L["Searching…"].."|r" end
    return "|cff808080"..L["No info – click the magnifier (/who)"].."|r"
  end
  if info.online == false then table.insert(parts, "|cffff6060"..L["offline"].."|r") end
  return table.concat(parts, " ")
end

local function ShowTooltip(owner, info)
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT", 0, 0)
  local r, g, b = ClassColor(info.class)
  GameTooltip:AddLine(info.name or (info.account and info.account.accountName) or "?", r, g, b)
  if info.bn and info.account then
    GameTooltip:AddLine("Battle.net: "..(Text(info.account.battleTag) or "?"), 0.51, 0.77, 1)
  end
  local line = {}
  if info.level and info.level > 0 then table.insert(line, L["Level %d"]:format(info.level)) end
  if info.race then table.insert(line, info.race) end
  if info.className or info.class then table.insert(line, info.className or info.class) end
  if #line > 0 then GameTooltip:AddLine(table.concat(line, " "), 1, 1, 1) end
  if info.guild then
    GameTooltip:AddLine("<"..info.guild..">"..(info.rank and ("  "..info.rank) or ""), 0.25, 1, 0.25)
  elseif info.guild == false then
    GameTooltip:AddLine(L["No guild"], 0.6, 0.6, 0.6)
  end
  if info.zone then GameTooltip:AddLine(info.zone, 0.8, 0.8, 0.8) end
  if info.note then GameTooltip:AddLine(L["Note: %s"]:format(info.note), 0.8, 0.8, 0.8, true) end
  if info.online ~= nil then
    GameTooltip:AddLine(info.online and L["Online"] or L["Offline"], info.online and 0.3 or 1, info.online and 1 or 0.4, 0.3)
  end
  local tags = {}
  if info.inGuild then table.insert(tags, L["guild member"]) end
  if info.friend then table.insert(tags, L["friend"]) end
  if info.grouped then table.insert(tags, L["in your group"]) end
  if info.ignored then table.insert(tags, "|cffff4040"..L["ignored"].."|r") end
  if #tags > 0 then GameTooltip:AddLine(table.concat(tags, ", "), GOLD.r, GOLD.g, GOLD.b) end
  if info.source then
    local text = L["Source: %s"]:format(SOURCES[info.source] or info.source)
    if info.seen and (info.source ~= "guild" and info.source ~= "friends" and info.source ~= "bnet") then
      text = text..", "..Ago(info.seen)
    end
    GameTooltip:AddLine(text, 0.5, 0.5, 0.5)
  end
  GameTooltip:Show()
end

----
-- Actions

local function Invite(info)
  if not info.name then return end
  local name = info.name
  if info.bn and info.realm then
    local mine = _G.GetRealmName and _G.GetRealmName()
    if mine and info.realm ~= mine then name = name.."-"..info.realm:gsub("[%s%-]", "") end
  end
  local invite = (_G.C_PartyInfo and _G.C_PartyInfo.InviteUnit) or _G.InviteUnit
  if invite then pcall(invite, name) end
end

local function AddFriend(info)
  if not info.name or info.friend or info.bn then return end
  local add = (C_FriendList and C_FriendList.AddFriend) or _G.AddFriend
  if add then pcall(add, info.name) end
end

----
-- /who, also by itself for who whispers you
--
-- The game sends a /who from an addon only right after a key press or a
-- click of yours. So who whispers you is put in a queue, and the /who goes
-- out with your next key press (walking, typing...) or click in the window.
-- Its line in the chat ("[Name]: Level 60 ...") is left out then.

local WHO_EVERY = 6        -- seconds at least between two /who
local WHO_FRESH = 15 * 60  -- a /who younger than this isn't asked again
local whoQueue = {}        -- names waiting for your next key press
local autoWho = {}         -- key -> until when its chat line is left out
local lastWhoAt = -WHO_EVERY

-- The /who's lines in the chat, for /who sent by themselves
local numResultsPattern
local function WhoChatFilter(_, _, text)
  if not next(autoWho) or not Readable(text) or type(text) ~= "string" then return false end
  local now = GetTime()
  local name = text:match("|Hplayer:([^|:]+)")
  local key = name and Key(name)
  if key and autoWho[key] and autoWho[key] > now then return true end
  -- ("1 player total")
  if not numResultsPattern and type(_G.WHO_NUM_RESULTS) == "string" then
    numResultsPattern = FormatPattern(_G.WHO_NUM_RESULTS:gsub("|4[^;]*;", "\1"))
    numResultsPattern = numResultsPattern and numResultsPattern:gsub("\1", ".-")
  end
  if numResultsPattern and not name and text:match(numResultsPattern) then
    for _, untilAt in pairs(autoWho) do
      if untilAt > now then return true end
    end
  end
  return false
end

-- (the filter only while a /who of its own is out: it isn't left running in
-- the game's chat code, e.g. in dungeons)
local filterOn = false
local function SetWhoFilter(on)
  local util = _G.ChatFrameUtil
  local add = (util and util.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
  local remove = (util and util.RemoveMessageEventFilter) or _G.ChatFrame_RemoveMessageEventFilter
  if not (add and remove) or on == filterOn then return end
  filterOn = on
  if on then add("CHAT_MSG_SYSTEM", WhoChatFilter) else remove("CHAT_MSG_SYSTEM", WhoChatFilter) end
end

local function DoWho(name, auto)
  local key = Key(name)
  if not key or not (C_FriendList and C_FriendList.SendWho) then return false end
  if not pcall(C_FriendList.SendWho, 'n-"'..Short(name)..'"') then return false end
  lastWhoAt = GetTime()
  pendingWho[key] = GetTime()
  if auto and db.settings.hideWho then
    autoWho[key] = GetTime() + 5
    SetWhoFilter(true)
  end
  Refresh(key)
  -- (no answer: the bar says so again after a while)
  C_Timer.After(5.5, function ()
    autoWho[key] = nil
    if not next(autoWho) then SetWhoFilter(false) end
    if pendingWho[key] then
      pendingWho[key] = nil
      Refresh(key)
    end
  end)
  return true
end

-- Is a /who worth it: not for your guild (its roster has it all) or someone
-- looked up a short while ago
local function NeedsWho(key)
  if not key or roster[key] or pendingWho[key] then return false end
  local saved = db.players[key]
  if saved and saved.source == "who" and saved.seen and time() - saved.seen < WHO_FRESH then return false end
  return true
end

function QueueWho(name)
  if not db.settings.auto then return end
  local key = Key(name)
  if not NeedsWho(key) then return end
  for _, queued in ipairs(whoQueue) do
    if Key(queued) == key then return end
  end
  table.insert(whoQueue, Short(name))
end

-- Called on your key presses and clicks: the next one in the queue goes out
function TryWho()
  if #whoQueue == 0 or GetTime() - lastWhoAt < WHO_EVERY then return end
  local name = table.remove(whoQueue, 1)
  if NeedsWho(Key(name)) then DoWho(name, true) end
end

local function WatchKeys()
  local frame = CreateFrame("Frame", nil, _G.UIParent)
  frame:EnableKeyboard(true)
  -- (the keys go on to the game as always: only looked at)
  frame:SetPropagateKeyboardInput(true)
  frame:SetScript("OnKeyDown", TryWho)
  if _G.WorldFrame then _G.WorldFrame:HookScript("OnMouseDown", TryWho) end
end

local function SendWho(info)
  if not info.name then return end
  DoWho(info.name, false)
end

local function ToggleIgnore(info)
  if not info.name or info.bn or not C_FriendList then return end
  if info.ignored then
    if C_FriendList.DelIgnore then pcall(C_FriendList.DelIgnore, info.name) end
  elseif C_FriendList.AddIgnore then
    pcall(C_FriendList.AddIgnore, info.name)
  end
  C_Timer.After(0.5, function () Refresh(info.key) end)
end

local function CopyName(info)
  local name = info.name or (info.account and Text(info.account.battleTag))
  if not name then return end
  Glass:Dispatch("Glass/OPEN_COPY", { title = "Glass Forever: Copy name", text = name, height = 140 })
end

----
-- The bar

local BUTTONS = {
  {
    id = "invite", icon = "buttonInvite", title = L["Invite to group"], action = Invite,
    state = function (info)
      if not info.name then return false, L["Not playing WoW right now."] end
      if info.grouped then return false, L["Already in your group."] end
      return true
    end,
  },
  {
    id = "friend", icon = "buttonFriend", title = L["Add as friend"], action = AddFriend,
    state = function (info)
      if info.bn then return false, L["Already your Battle.net friend."] end
      if info.friend then return false, L["Already on your friends list."] end
      return true
    end,
  },
  {
    id = "who", icon = "buttonWho", title = L["Who is this? (/who)"], action = SendWho,
    state = function (info)
      if not info.name then return false, L["Not playing WoW right now."] end
      return true, L["Looks up level, guild and zone."]
    end,
  },
  {
    id = "ignore", icon = "buttonIgnore", title = L["Ignore"], action = ToggleIgnore,
    state = function (info)
      if info.bn then return false, L["Battle.net friends are blocked in the friends list."] end
      if info.ignored then return true, L["Ignored – click: stop ignoring."], true end
      return true
    end,
  },
  { id = "copy", icon = "buttonCopy", title = L["Copy name"], action = CopyName, state = function () return true end },
}

local function IconButton(parent, icon)
  local button = CreateFrame("Button", nil, parent)
  button.outline = button:CreateTexture(nil, "ARTWORK")
  button.outline:SetTexture(ICONS..icon.."Outline")
  button.outline:SetPoint("CENTER")
  button.outline:SetVertexColor(0, 0, 0, 0.85)
  button.icon = button:CreateTexture(nil, "OVERLAY")
  button.icon:SetTexture(ICONS..icon)
  button.icon:SetPoint("CENTER")
  -- (a soft square behind it on hover, so the bigger buttons read as buttons)
  button.hoverBg = button:CreateTexture(nil, "BACKGROUND")
  button.hoverBg:SetAllPoints()
  button.hoverBg:SetColorTexture(1, 1, 1, 0.08)
  button.hoverBg:Hide()
  return button
end

local function SizeButton(button, size)
  local icon = math.max(10, size - 6)
  button:SetSize(size, size)
  button.outline:SetSize(icon, icon)
  button.icon:SetSize(icon, icon)
end

local function ColorButton(button)
  local k = button.hover and 0.4 or 0
  local r, g, b = GOLD.r, GOLD.g, GOLD.b
  if button.alert then r, g, b = 1, 0.3, 0.3 end
  local alpha = button.usable and (button.hover and 1 or 0.85) or 0.3
  if not button.usable then k = 0; r, g, b = 0.6, 0.6, 0.6 end
  button.icon:SetVertexColor(r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k, alpha)
  button.hoverBg:SetShown(button.hover and button.usable)
end

-- Where the info is (Settings): "line" (its own line under the name),
-- "title" (in the title, after the name) or "off"
local function InfoPlace()
  return db.settings.infoPlace or "line"
end

-- The title's height: higher than Glass' for a bigger name or class icon
local function TitleHeight(window)
  return window.wiTitleHeight or TITLE_HEIGHT
end

local function IconSize()
  return db.settings.classIconSize or 14
end

-- Glass' own font for the title (set by Glass' Options)
local function GlassFont(window)
  local font = window.wiGlassFont
  if font and font[1] then return font[1], font[2], font[3] end
  return window.title:GetFont()
end

-- The title (Settings): the name's size (0: as Glass has it) and the class
-- icon's; the title bar grows to fit them, and what's under it moves down
local function ApplyTitle(window)
  local file, size, flags = GlassFont(window)
  if not file then return end
  local wanted = db.settings.titleSize or 0
  if wanted <= 0 then wanted = size or 12 end
  window.wiSettingFont = true
  window.title:SetFont(file, wanted, flags)
  window.wiSettingFont = false
  local icon = IconSize()
  window.wiClass:SetSize(icon, icon)
  local height = math.max(TITLE_HEIGHT, math.ceil(wanted + 10), icon + 6)
  window.wiTitleHeight = height
  window.title:GetParent():SetHeight(height)
  -- (Glass' thin line under the title, and the info line under that)
  if window.line then
    window.line:ClearAllPoints()
    window.line:SetPoint("TOPLEFT", 0, -height)
    window.line:SetPoint("TOPRIGHT", 0, -height)
  end
  window.wiBar:ClearAllPoints()
  window.wiBar:SetPoint("TOPLEFT", 0, -height - 2)
  window.wiBar:SetPoint("TOPRIGHT", 0, -height - 2)
end

-- The info's text size (Settings): 0 is Glass' title size (in the title at
-- most what fits in it)
local function InfoFont(window)
  local file, size, flags = GlassFont(window)
  if not file then return end
  local wanted = db.settings.infoSize or 0
  if wanted <= 0 then wanted = size or 12 end
  window.wiBar.text:SetFont(file, wanted, flags)
  window.wiBar:SetHeight(math.max(18, wanted + 8))
  window.wiTitleInfo:SetFont(file, math.min(wanted, TitleHeight(window) - 6), flags)
end

local function BarRoom(window)
  return window.wiBar:IsShown() and (window.wiBar:GetHeight() + 2) or 0
end

-- The messages: under the bar, and left of the buttons' column, so the
-- buttons never cover the text
local function PlaceMessages(window)
  local messages = window.messages
  local profile = Glass.db and Glass.db.profile
  local inset = (profile and profile.whisperLook == "chat") and 0 or 8
  local column = window.wiColumnWidth or 0
  local right = column > 0 and (column + 6) or inset
  messages.wiPlacing = true
  messages:ClearAllPoints()
  messages:SetPoint("TOPLEFT", inset, -TitleHeight(window) - 4 - BarRoom(window))
  messages:SetPoint("BOTTOMRIGHT", -right, INPUT_HEIGHT + 12)
  messages.wiPlacing = false
end

-- The name in the title, after the class icon; with the info in the title,
-- the name only as wide as it is and the info after it (cut with "..." if
-- the window is too narrow; the name stays whole)
local function PlaceTitle(window, withIcon, withInfo)
  local title = window.title
  local left = withIcon and (IconSize() + 11) or 8
  title:ClearAllPoints()
  title:SetPoint("LEFT", left, 0)
  if withInfo then
    local room = (window:GetWidth() or 300) - left - 50
    local width = ((title.GetUnboundedStringWidth and title:GetUnboundedStringWidth()) or title:GetStringWidth() or 0) + 2
    if not Readable(width) then width = room / 2 end
    title:SetWidth(math.max(20, math.min(width, room - 30)))
    window.wiTitleInfo:ClearAllPoints()
    window.wiTitleInfo:SetPoint("LEFT", title, "RIGHT", 8, 0)
    window.wiTitleInfo:SetPoint("RIGHT", window.title:GetParent(), "RIGHT", -50, 0)
  else
    title:SetPoint("RIGHT", -50, 0)
  end
  window.wiTitleInfo:SetShown(withInfo)
end

-- The buttons chosen in the settings, one under the other at the right side,
-- between the bar and the reply box, as big as set in the settings. When the
-- window is too low for all of them, the rest go in a second column (left of
-- the first); only a window too low for even one makes them smaller.
local BUTTON_GAP = 3
local function LayoutButtons(window)
  local column = window.wiColumn
  local shown = {}
  for _, button in ipairs(column.buttons) do
    local on = db.settings.buttons[button.def.id] ~= false
    button:SetShown(on)
    if on then table.insert(shown, button) end
  end

  local top = TitleHeight(window) + 4 + BarRoom(window)
  local room = math.max(1, (window:GetHeight() or 200) - top - (INPUT_HEIGHT + 12))
  local size = math.max(14, math.min(db.settings.buttonSize or 26, room))
  local perColumn = math.max(1, math.floor((room + BUTTON_GAP) / (size + BUTTON_GAP)))
  local columns = #shown > 0 and math.ceil(#shown / perColumn) or 0
  -- (evenly: 5 buttons in 2 columns are 3 and 2, not 4 and 1)
  if columns > 0 then perColumn = math.ceil(#shown / columns) end
  local width = columns > 0 and (columns * size + (columns - 1) * BUTTON_GAP) or 0

  column:ClearAllPoints()
  column:SetPoint("TOPRIGHT", window, "TOPRIGHT", -4, -top)
  column:SetSize(math.max(1, width), room)
  for i, button in ipairs(shown) do
    SizeButton(button, size)
    local col = math.floor((i - 1) / perColumn)
    local row = (i - 1) % perColumn
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", column, "TOPRIGHT", -col * (size + BUTTON_GAP), -row * (size + BUTTON_GAP))
  end

  local below = TitleHeight(window) + BarRoom(window)
  if window.wiColumnWidth ~= width or window.wiBelow ~= below then
    window.wiColumnWidth, window.wiBelow = width, below
    PlaceMessages(window)
  end
end

local function Update(window)
  local conversation = window.conversation
  if not conversation or not window.wiBar then return end
  local info = Info(conversation)
  window.wiInfo = info

  -- The class icon in front of the name
  local coords = info.class and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[info.class]
  local showIcon = db.settings.icon and coords ~= nil
  if showIcon then window.wiClass:SetTexCoord(unpack(coords)) end
  window.wiClass:SetShown(showIcon)

  -- The info: its own line, or in the title (the class as text only without
  -- the icon, or when chosen)
  local place = InfoPlace()
  local text = Summary(info, db.settings.classText or not showIcon)
  local bar = window.wiBar
  bar:SetShown(place == "line")
  ApplyTitle(window)
  InfoFont(window)
  bar.text:SetText(text)
  window.wiTitleInfo:SetText(text)
  PlaceTitle(window, showIcon, place == "title")

  -- The buttons
  LayoutButtons(window)
  for _, button in ipairs(window.wiColumn.buttons) do
    local usable, note, alert = button.def.state(info)
    button.usable, button.note, button.alert = usable, note, alert
    ColorButton(button)
  end
  if bar:IsMouseOver() and GameTooltip:GetOwner() == bar then ShowTooltip(bar, info) end
end

function Refresh(key)
  if ns.OnInfoChanged then ns.OnInfoChanged(key) end
  for _, window in ipairs(windows) do
    if window:IsShown() and (not key or not window.wiInfo or window.wiInfo.key == key or window.wiInfo.key == nil) then
      Update(window)
    end
  end
end

-- The game's lists, asked for again when a window opens (not too often)
local askedAt = 0
local function AskLists()
  if GetTime() - askedAt < 30 then return end
  askedAt = GetTime()
  if _G.IsInGuild and _G.IsInGuild() then
    local ask = (_G.C_GuildInfo and _G.C_GuildInfo.GuildRoster) or _G.GuildRoster
    if ask then pcall(ask) end
  end
  if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
end

local function Attach(window)
  if window.wiBar or not window.conversation or not window.title or not window.messages then return end
  local titleBar = window.title:GetParent()

  window.wiClass = titleBar:CreateTexture(nil, "OVERLAY")
  window.wiClass:SetTexture(CLASS_ICONS)
  window.wiClass:SetSize(IconSize(), IconSize())
  window.wiClass:SetPoint("LEFT", 7, 0)
  window.wiGlassFont = { window.title:GetFont() }
  window.wiClass:Hide()

  -- The info in the title, after the name (Settings)
  window.wiTitleInfo = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  window.wiTitleInfo:SetJustifyH("LEFT")
  window.wiTitleInfo:SetWordWrap(false)
  window.wiTitleInfo:SetShadowColor(0, 0, 0, 1)
  window.wiTitleInfo:SetShadowOffset(1, -1)
  window.wiTitleInfo:Hide()
  -- (its details on the title, the window still moves by it)
  titleBar:HookScript("OnEnter", function (self)
    if InfoPlace() == "title" and window.wiInfo then ShowTooltip(self, window.wiInfo) end
  end)
  titleBar:HookScript("OnLeave", function (self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
  end)

  -- The info line under the title, across the window
  local bar = CreateFrame("Frame", nil, window)
  bar:SetPoint("TOPLEFT", 0, -TITLE_HEIGHT - 2)
  bar:SetPoint("TOPRIGHT", 0, -TITLE_HEIGHT - 2)
  bar:SetHeight(BAR_HEIGHT)
  bar:EnableMouse(true)
  window.wiBar = bar

  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bar.text:SetPoint("LEFT", 8, 0)
  bar.text:SetPoint("RIGHT", -8, 0)
  bar.text:SetJustifyH("LEFT")
  bar.text:SetWordWrap(false)
  bar.text:SetShadowColor(0, 0, 0, 1)
  bar.text:SetShadowOffset(1, -1)
  -- (Glass changes the title's font with Options: kept as Glass' size, the
  -- title's own size from the settings put back over it, the bar follows)
  hooksecurefunc(window.title, "SetFont", function (_, file, size, flags)
    if window.wiSettingFont then return end
    window.wiGlassFont = { file, size, flags }
    if window.wiBar then
      ApplyTitle(window)
      InfoFont(window)
      LayoutButtons(window)
    end
  end)

  bar:SetScript("OnEnter", function (self)
    if window.wiInfo then ShowTooltip(self, window.wiInfo) end
  end)
  bar:SetScript("OnLeave", function () GameTooltip:Hide() end)

  -- The buttons: a column at the right side
  local column = CreateFrame("Frame", nil, window)
  column.buttons = {}
  window.wiColumn = column
  for _, def in ipairs(BUTTONS) do
    local button = IconButton(column, def.icon)
    button.def = def
    button:SetScript("OnEnter", function (self)
      self.hover = true
      ColorButton(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(def.title, 1, 1, 1)
      if self.note then GameTooltip:AddLine(self.note, 0.7, 0.7, 0.7, true) end
      GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function (self)
      self.hover = false
      ColorButton(self)
      GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function (self)
      if not self.usable or not window.wiInfo then return end
      def.action(window.wiInfo)
      Update(window)
      TryWho()
    end)
    table.insert(column.buttons, button)
  end

  -- The messages start under the bar and left of the buttons, also when
  -- Glass places them again
  hooksecurefunc(window.messages, "SetPoint", function (self)
    if not self.wiPlacing then PlaceMessages(window) end
  end)
  if window.SetResizeBounds then window:SetResizeBounds(220, 150, 700, 600) end
  -- (a new height: the buttons fit again)
  window:HookScript("OnSizeChanged", function ()
    LayoutButtons(window)
    if InfoPlace() == "title" then PlaceTitle(window, window.wiClass:IsShown(), true) end
  end)

  -- New whisper (Glass sets the title again) or opened: up to date
  hooksecurefunc(window.title, "SetText", function () Update(window) end)
  -- Opened (also by whispering someone from a name or a menu): their /who
  -- is queued, and goes out right away when it was opened with a click
  local function QueueOwn()
    local conversation = window.conversation
    if conversation and not conversation.bn and conversation.target then QueueWho(conversation.target) end
  end
  window:HookScript("OnShow", function ()
    AskLists()
    QueueOwn()
    Update(window)
    TryWho()
  end)
  -- (a window made while you click: shown before the plugin found it)
  if window:IsShown() then QueueOwn() end
  window:HookScript("OnMouseDown", TryWho)
  if window.input then window.input:HookScript("OnKeyDown", TryWho) end

  table.insert(windows, window)
  Update(window)
  PlaceMessages(window)
end

-- Glass makes a window the first time a conversation opens: watched for
local nextWindow = 1
local function FindWindows()
  while true do
    local window = _G["GlassWhisperWindow"..nextWindow]
    if not window then return end
    if not window.conversation then return end -- (still being made)
    Attach(window)
    nextWindow = nextWindow + 1
  end
end

----
-- For the settings page (Options.lua)

ns.DEFAULTS = {
  infoPlace = "line", -- the info: "line" (own line), "title" (after the name) or "off"
  classText = false, -- the class as text too, also with the class icon
  icon = true,      -- the class icon in front of the name
  auto = true,      -- /who by itself for who whispers you
  hideWho = true,   -- its lines left out of the chat
  keepDays = 60,    -- how long what's learned is kept
  buttonSize = 26,  -- the buttons at the right side, in pixels
  titleSize = 0,    -- the name in the title (0: as Glass has it)
  classIconSize = 14, -- the class icon in front of the name, in pixels
  infoSize = 0,     -- the info line's text size (0: as the title)
  whisperStyle = "glass",     -- the whisper windows: "glass" (Glass' own) or "messenger"
  messengerTheme = "whatsapp", -- the messenger's colors: "whatsapp" or "imessage"
  messengerListWidth = 210,   -- the list of chats on the left, in pixels
  messengerFontSize = 13,     -- the messages' text size
  messengerAutoOpen = true,   -- a new whisper opens the messenger
  bnetMerge = true,           -- a Battle.net friend's characters in the friend's one chat
  chatOrder = "bottom",       -- the main chat: newest message at the "bottom" (Glass) or on "top"
  rollWindow = false,         -- a chat tab that shows the rolls (a click on it rolls)
  rollMax = 100,              -- what a click on it rolls: 1 to this (its menu)
}
ns.BUTTONS = BUTTONS
-- (for the messenger, Messenger.lua)
ns.Info, ns.Summary, ns.ShowTooltip, ns.ClassColor = Info, Summary, ShowTooltip, ClassColor
ns.Key, ns.Short, ns.Text, ns.ClassFile = Key, Short, Text, ClassFile
ns.CLASS_ICONS, ns.ICONS = CLASS_ICONS, ICONS
function ns.QueueWho(name) QueueWho(name) end
function ns.TryWho() TryWho() end
function ns.AskLists() AskLists() end

-- After a change in the settings
function ns.Apply()
  if not db.settings.auto then wipe(whoQueue) end
  for _, window in ipairs(windows) do Update(window) end
  if ns.MessengerApply then ns.MessengerApply() end
  if ns.ChatOrderApply then ns.ChatOrderApply() end
  if ns.RollWindowApply then ns.RollWindowApply() end
end

-- The Glass windows found so far (the messenger hides them)
function ns.GlassWindows() return windows end

function ns.CountPlayers()
  local count = 0
  for _ in pairs(db.players) do count = count + 1 end
  return count
end

function ns.ClearPlayers()
  wipe(db.players)
  ns.Apply()
end

----
-- Start

local function Prune()
  local limit = time() - (db.settings.keepDays or 60) * 86400
  for key, entry in pairs(db.players) do
    if type(entry) ~= "table" or (entry.seen or 0) < limit then db.players[key] = nil end
  end
end

local function Slash(text)
  text = (text or ""):lower():match("^%s*(.-)%s*$")
  if text == "bar" or text == "leiste" then
    db.settings.infoPlace = InfoPlace() == "line" and "off" or "line"
    print(CHAT, L["Info line %s"]:format(InfoPlace() == "line" and L["on"] or L["off"]))
  elseif text == "titel" or text == "title" then
    db.settings.infoPlace = InfoPlace() == "title" and "line" or "title"
    print(CHAT, L["Info %s"]:format(InfoPlace() == "title" and L["in the title"] or L["on its own line"]))
  elseif text == "icon" then
    db.settings.icon = not db.settings.icon
    print(CHAT, L["Class icon %s"]:format(db.settings.icon and L["on"] or L["off"]))
  elseif text == "auto" then
    db.settings.auto = not db.settings.auto
    if not db.settings.auto then wipe(whoQueue) end
    print(CHAT, L["Automatic /who for whispers %s"]:format(db.settings.auto and L["on"] or L["off"]))
  elseif text == "reset" then
    wipe(db.players)
    print(CHAT, L["Stored player info deleted"])
  elseif text == "" and ns.OpenSettings and ns.OpenSettings() then
    return
  else
    print(CHAT, L["/gwi – open the settings"])
    print(CHAT, L["/gwi bar – info line under the name on/off"])
    print(CHAT, L["/gwi title – info in the title, after the name"])
    print(CHAT, L["/gwi icon – class icon in front of the name on/off"])
    print(CHAT, L["/gwi auto – automatic /who for whispers on/off"])
    print(CHAT, L["/gwi reset – delete stored player info"])
    return
  end
  for _, window in ipairs(windows) do Update(window) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function (self, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= "Glass_WhisperInfo" then return end
    self:UnregisterEvent("ADDON_LOADED")
    _G.GlassWhisperInfoDB = _G.GlassWhisperInfoDB or {}
    db = _G.GlassWhisperInfoDB
    db.players = db.players or {}
    db.settings = db.settings or {}
    -- (the "Info bar" checkbox of 1.0 became "Show the info": line, title, off)
    if db.settings.infoPlace == nil and db.settings.bar == false then db.settings.infoPlace = "off" end
    db.settings.bar = nil
    for key, value in pairs(ns.DEFAULTS) do
      if db.settings[key] == nil then db.settings[key] = value end
    end
    db.settings.buttons = db.settings.buttons or {}
    ns.db = db
    Prune()
    for _, name in ipairs({
      "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_SYSTEM", "WHO_LIST_UPDATE",
      "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "IGNORELIST_UPDATE", "BN_FRIEND_INFO_CHANGED",
      "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE",
    }) do
      pcall(self.RegisterEvent, self, name)
    end
    _G.SLASH_GLASSWHISPERINFO1 = "/gwi"
    _G.SlashCmdList.GLASSWHISPERINFO = Slash
    C_Timer.NewTicker(0.5, FindWindows)
    C_Timer.After(5, AskLists)
    if ns.BuildSettings then C_Timer.After(0, ns.BuildSettings) end
    if _G.InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED") else WatchKeys() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    WatchKeys()
  elseif event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_WHISPER_INFORM" then
    FromWhisper(event, ...)
  elseif event == "CHAT_MSG_SYSTEM" then
    FromWhoLine(event, ...)
  elseif event == "WHO_LIST_UPDATE" then
    FromWhoList()
  elseif event == "GUILD_ROSTER_UPDATE" then
    FromGuild()
  elseif event == "PLAYER_TARGET_CHANGED" then
    FromUnit("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    FromUnit("mouseover")
  elseif event == "PLAYER_FOCUS_CHANGED" then
    FromUnit("focus")
  elseif event == "GROUP_ROSTER_UPDATE" then
    FromGroup()
    Refresh()
  else
    Refresh()
  end
end)
