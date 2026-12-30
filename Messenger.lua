----
-- Glass Forever - Whisper Info: the messenger style
--
-- Instead of Glass' whisper windows (Settings: Whisper windows > Style), one
-- window like WhatsApp or iMessage: on the left every chat (avatar, name,
-- last message, time, unread count), on the right the chat with the person
-- chosen, in bubbles, with a header (class, level, guild, zone and the
-- buttons) and a box to write in.
--
-- Glass still does the work underneath: it keeps whispers out of the chat
-- and saves what was said (Glass.db.char.whisperConversations), the list
-- here comes from that. Glass' own windows and its envelope are hidden; a
-- Glass window being opened (a name clicked in the chat, "Whisper" in a
-- menu) opens the messenger on that person instead. The envelope here is
-- always there, also with no chat open.
--
-- Text the game hides in instances ("secret") can't be read, measured or
-- saved: the game still draws it, so it shows in its bubble as Glass does
-- (about two lines high), and is read again after the fight. A whisper whose sender is hidden too waits until the game tells
-- who it was (see "Whispers").

local _, ns = ...
local L = ns.L
local Glass = _G.Glass
if not Glass then return end

local GLASS_ASSETS = "Interface\\AddOns\\Glass\\Glass\\Assets\\"
local ROUND = GLASS_ASSETS.."Buttons\\whisperBubble" -- a rounded box, white (tinted)
local ROUND_MARGIN = 8
local CIRCLE_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local BNET_ICON = "Interface\\FriendsFrame\\Battlenet-Battleneticon"

local HEADER_HEIGHT = 50
local LIST_HEADER = 44
local SEARCH_HEIGHT = 26
local ROW_HEIGHT = 56
local INPUT_BAR = 46
local AVATAR = 38
local BUBBLE_PART = 0.72  -- widest a bubble gets, as a part of the chat
local BUBBLE_PAD_X, BUBBLE_PAD_Y = 9, 6
local GAP, GROUP_GAP = 2, 8

local C_BattleNet = _G.C_BattleNet
local C_ChatInfo = _G.C_ChatInfo
local GameTooltip = _G.GameTooltip

local THEMES = {
  whatsapp = {
    list = { 0.067, 0.106, 0.129 }, chat = { 0.043, 0.078, 0.102 }, header = { 0.125, 0.173, 0.2 },
    incoming = { 0.125, 0.173, 0.2 }, outgoing = { 0, 0.361, 0.294 }, accent = { 0, 0.659, 0.518 },
    active = { 0.165, 0.224, 0.259 }, hover = { 0.1, 0.14, 0.165 }, field = { 0.165, 0.224, 0.259 },
    text = { 0.914, 0.929, 0.937 }, dim = { 0.525, 0.588, 0.627 }, line = { 0.16, 0.2, 0.23 },
    outText = { 0.914, 0.929, 0.937 }, outDim = { 0.6, 0.75, 0.72 }, activeText = nil,
  },
  imessage = {
    list = { 0.11, 0.11, 0.118 }, chat = { 0.02, 0.02, 0.024 }, header = { 0.11, 0.11, 0.118 },
    incoming = { 0.231, 0.231, 0.239 }, outgoing = { 0.039, 0.518, 1 }, accent = { 0.039, 0.518, 1 },
    active = { 0.039, 0.42, 0.85 }, hover = { 0.17, 0.17, 0.18 }, field = { 0.17, 0.17, 0.18 },
    text = { 1, 1, 1 }, dim = { 0.557, 0.557, 0.576 }, line = { 0.2, 0.2, 0.21 },
    outText = { 1, 1, 1 }, outDim = { 0.8, 0.88, 1 }, activeText = { 1, 1, 1 },
  },
}

local db              -- the plugin's saved settings (ns.db)
local frame           -- the messenger window
local button          -- the envelope
local selected        -- the key of the chat shown
local unread = {}     -- key -> new messages not seen yet
local session = {}    -- key -> this session's lines { time, out, text, secret, hidden }
                      -- (hidden: the secret text itself, only to be drawn;
                      -- hasHidden says it's there, as comparing it is an error)
local sessionStart = time()
local search = ""
local listOffset = 0  -- rows scrolled past in the list
local focusWanted     -- a Glass window opened to type in: the messenger takes the keys
local heardAt = {}    -- key -> when a whisper from them came in (GetTime)

local function S() return db.settings end
ns.LIST_MIN, ns.LIST_MAX = 150, 420 -- the list's width (Settings, and dragging its edge)
local function On() return db and S().whisperStyle == "messenger" end
local function Theme() return THEMES[S().messengerTheme] or THEMES.whatsapp end

local function Readable(value)
  return not (_G.issecretvalue and _G.issecretvalue(value))
end

-- A BattleTag to key a friend by: the game gives some friends none (an
-- empty one); those all keyed "bn:" were one chat, mixing friends up
local function Tag(value)
  if not Readable(value) or type(value) ~= "string" or value == "" then return nil end
  return value
end

local function Color(texture, c, alpha)
  texture:SetVertexColor(c[1], c[2], c[3], alpha or 1)
end

local function TextColor(fontString, c, alpha)
  fontString:SetTextColor(c[1], c[2], c[3], alpha or 1)
end

local function Rounded(texture)
  texture:SetTexture(ROUND)
  if texture.SetTextureSliceMargins then
    texture:SetTextureSliceMargins(ROUND_MARGIN, ROUND_MARGIN, ROUND_MARGIN, ROUND_MARGIN)
    if texture.SetTextureSliceMode and _G.Enum and _G.Enum.UITextureSliceMode then
      texture:SetTextureSliceMode(_G.Enum.UITextureSliceMode.Stretched)
    end
  end
end

local function Flat(texture)
  texture:SetTexture(WHITE)
end

-- Glass' message font, in the size from the settings
local function FontFile()
  local LSM = Glass.Libs and Glass.Libs.LSM
  local name = Glass.db and Glass.db.profile and Glass.db.profile.font
  local file = LSM and name and LSM:Fetch("font", name, true)
  return file or _G.STANDARD_TEXT_FONT
end

local function SetFont(fontString, size, bold)
  fontString:SetFont(FontFile(), size, bold and "" or "")
  fontString:SetShadowColor(0, 0, 0, bold and 0.6 or 0)
  fontString:SetShadowOffset(1, -1)
end

local function Measure(fontString)
  local width = (fontString.GetUnboundedStringWidth and fontString:GetUnboundedStringWidth()) or fontString:GetStringWidth()
  if not Readable(width) then return nil end
  return width
end

----
-- Chats: Glass' saved conversations and this session's lines

local function GlassSaved()
  return Glass.db and Glass.db.char and Glass.db.char.whisperConversations or {}
end

local function WhisperTarget(name)
  local realm = _G.GetNormalizedRealmName and _G.GetNormalizedRealmName()
  if realm and realm ~= "" then
    local suffix = "-"..realm
    if name:sub(-#suffix) == suffix then return name:sub(1, -#suffix - 1) end
  end
  return name
end

local friendsByTag, friendsAt = {}, -10
local function BNetFriend(tag)
  if not (tag and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return nil end
  if GetTime() - friendsAt > 2 then
    friendsAt = GetTime()
    wipe(friendsByTag)
    local count = _G.BNGetNumFriends and _G.BNGetNumFriends() or 0
    for i = 1, count do
      local info = C_BattleNet.GetFriendAccountInfo(i)
      if info and Tag(info.battleTag) then friendsByTag[info.battleTag] = info end
    end
  end
  return friendsByTag[tag]
end

-- A friend by account id: from the friends list (asked by id, the game
-- may know nothing)
local function BNetFriendByID(bnID)
  if not (bnID and C_BattleNet) then return nil end
  if C_BattleNet.GetFriendAccountInfo then
    for i = 1, (_G.BNGetNumFriends and _G.BNGetNumFriends() or 0) do
      local info = C_BattleNet.GetFriendAccountInfo(i)
      if info and Readable(info.bnetAccountID) and info.bnetAccountID == bnID then return info end
    end
  end
  return C_BattleNet.GetAccountInfoByID and C_BattleNet.GetAccountInfoByID(bnID) or nil
end

local function BNetTag(bnID)
  if not (bnID and C_BattleNet and C_BattleNet.GetAccountInfoByID) then return nil end
  local info = C_BattleNet.GetAccountInfoByID(bnID)
  return info and Tag(info.battleTag) or nil
end

----
-- Battle.net friends: all their characters in their one chat (Settings).
-- Which character is whose: from the friends' games while they play, and
-- remembered (db.bnetChars), so the chats of characters not online now go
-- there too.

local charToChat, charsAt = {}, -10
local groups -- chat key -> { the keys whose lines it shows = true }

local function Merging() return S().bnetMerge ~= false end

-- A character in a friend's game: its chat key ("w:name", "-realm" when
-- not ours) and the name to whisper
local function CharacterOf(game)
  local name = game and game.clientProgram == _G.BNET_CLIENT_WOW and Readable(game.characterName) and game.characterName
  if type(name) ~= "string" or name == "" then return nil end
  local mine = _G.GetNormalizedRealmName and _G.GetNormalizedRealmName()
  local realm = Readable(game.realmName) and type(game.realmName) == "string" and game.realmName:gsub("[%s%-]", "") or nil
  if realm and realm ~= "" and mine and realm ~= mine then
    return "w:"..name:lower().."-"..realm:lower(), name.."-"..realm
  end
  return "w:"..name:lower(), name
end

-- An entry in the friends list with no BattleTag is a character, not a
-- Battle.net account (its "account name" is the character's name): whispered
-- as a character, a Battle.net whisper to it doesn't arrive. Its chat key
-- and the name to whisper.
local function TaglessCharacter(account)
  if not account or Tag(account.battleTag) then return nil end
  local key, target = CharacterOf(account.gameAccountInfo)
  if key then return key, target end
  local name = Readable(account.accountName) and account.accountName
  if type(name) ~= "string" or name == "" or name:find("|") then return nil end
  return "w:"..name:lower(), name
end

local function LearnCharacters()
  if GetTime() - charsAt < 3 then return end
  charsAt = GetTime()
  wipe(charToChat)
  if not (C_BattleNet and C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendNumGameAccounts
    and C_BattleNet.GetFriendGameAccountInfo) then return end
  for i = 1, (_G.BNGetNumFriends and _G.BNGetNumFriends() or 0) do
    local account = C_BattleNet.GetFriendAccountInfo(i)
    local tag = account and Tag(account.battleTag)
    if tag then
      for j = 1, (C_BattleNet.GetFriendNumGameAccounts(i) or 0) do
        local key = CharacterOf(C_BattleNet.GetFriendGameAccountInfo(i, j))
        if key then
          charToChat[key] = "bn:"..tag
          db.bnetChars[key] = tag
        end
      end
    end
  end
end

-- The chat a key's lines show in: a friend's character -> their Battle.net chat
local function Canonical(key)
  if type(key) ~= "string" or key:sub(1, 2) ~= "w:" or not Merging() then return key end
  LearnCharacters()
  if charToChat[key] then return charToChat[key] end
  local tag = Tag(db.bnetChars[key])
  return tag and ("bn:"..tag) or key
end

local function Members(key)
  if not groups then
    groups = {}
    local function Put(raw)
      if type(raw) ~= "string" or raw == "bn:" then return end
      local chat = Canonical(raw)
      groups[chat] = groups[chat] or {}
      groups[chat][raw] = true
    end
    for raw in pairs(GlassSaved()) do Put(raw) end
    for raw in pairs(session) do Put(raw) end
  end
  local list = { key }
  for raw in pairs(groups[key] or {}) do
    if raw ~= key then table.insert(list, raw) end
  end
  return list
end

-- A chat as the rest of the plugin knows it (WhisperInfo's Info)
local function Chat(key)
  local saved = GlassSaved()[key]
  if type(saved) ~= "table" then saved = {} end
  local chat = {
    key = key, target = saved.target, bn = saved.bn, tag = saved.tag, class = saved.class,
    short = saved.short, name = saved.name,
  }
  if key:sub(1, 2) == "w:" and not chat.target then chat.target = key:sub(3) end
  if key:sub(1, 3) == "bn:" then
    chat.bn = true
    chat.tag = chat.tag or key:sub(4)
  elseif key:sub(1, 5) == "bnid:" then
    -- (a friend the game gives no BattleTag: by their account id)
    chat.bn = true
    chat.bnID = tonumber(key:sub(6))
    chat.account = BNetFriendByID(chat.bnID)
  end
  -- A character: their class, also from what the plugin learned about them
  if not chat.bn and not chat.class then
    local known = ns.db and ns.db.players and ns.db.players[ns.Key(chat.target) or ""]
    chat.class = known and known.class or nil
  end
  if chat.bn then
    local account = chat.account or BNetFriend(chat.tag)
    chat.account = account
    local accountName = account and account.accountName
    if accountName and Readable(accountName) then chat.name = accountName end
    -- (the class of the character they play now; not in WoW: of the one
    -- whispered with last, in this friend's chat)
    local game = account and account.gameAccountInfo
    if game and game.isOnline and game.clientProgram == _G.BNET_CLIENT_WOW and Readable(game.className) then
      chat.class = ns.ClassFile(game.className) or chat.class
    end
    if not chat.class and groups and groups[key] then
      local newest = -1
      for raw in pairs(groups[key]) do
        if raw:sub(1, 2) == "w:" then
          local saved = GlassSaved()[raw]
          local own = session[raw]
          local last = (own and own[#own]) or (type(saved) == "table" and type(saved.lines) == "table" and saved.lines[#saved.lines])
          local at = last and tonumber(last.time) or 0
          local class = type(saved) == "table" and saved.class
          if not class then
            local known = ns.db.players[ns.Key(raw:sub(3)) or ""]
            class = known and known.class
          end
          if class and at > newest then newest, chat.class = at, class end
        end
      end
    end
    chat.name = chat.name or (chat.tag and chat.tag:match("^[^#]+")) or "?"
  else
    chat.name = chat.short or chat.name or (chat.target and chat.target:match("^[^-]+")) or "?"
  end
  return chat
end

-- Every line of a chat, oldest first: earlier sessions from Glass, this
-- session's from here (also the secret ones)
-- (with a friend's characters: all of theirs, in time order)
-- In a friend's chat, a line whispered with one of their characters has
-- from = that character's key (Battle.net lines have none)
local function Lines(key)
  local lines = {}
  local friend = key:sub(1, 3) == "bn:" or key:sub(1, 5) == "bnid:"
  for _, raw in ipairs(Members(key)) do
    local from = friend and raw:sub(1, 2) == "w:" and raw or nil
    local saved = GlassSaved()[raw]
    if type(saved) == "table" and type(saved.lines) == "table" then
      for _, entry in ipairs(saved.lines) do
        local at = tonumber(entry.time) or 0
        if at < sessionStart and type(entry.text) == "string" then
          table.insert(lines, { time = at, out = entry.out, text = entry.text, from = from })
        end
      end
    end
    for _, entry in ipairs(session[raw] or {}) do
      table.insert(lines, {
        time = entry.time, out = entry.out, text = entry.text, secret = entry.secret, from = from,
        hidden = entry.hidden, hasHidden = entry.hasHidden,
      })
    end
  end
  for i, entry in ipairs(lines) do entry.order = i end
  table.sort(lines, function (a, b)
    if a.time ~= b.time then return a.time < b.time end
    return a.order < b.order
  end)
  return lines
end

local function LastLine(key)
  local best
  for _, raw in ipairs(Members(key)) do
    local line
    local own = session[raw]
    if own and #own > 0 then
      line = own[#own]
    else
      local saved = GlassSaved()[raw]
      local lines = type(saved) == "table" and saved.lines
      line = type(lines) == "table" and lines[#lines] or nil
    end
    if line and (not best or (tonumber(line.time) or 0) > (tonumber(best.time) or 0)) then best = line end
  end
  return best
end

-- The chats for the list, newest first; hidden ones only with something
-- newer than when they were hidden
local function ChatKeys()
  local keys, seen = {}, {}
  local function Add(key)
    -- ("bn:": Glass' one entry for all friends with no BattleTag, mixed)
    if seen[key] or type(key) ~= "string" or key == "bn:" then return end
    local last = LastLine(key)
    local at = last and tonumber(last.time) or 0
    local hidden = db.hiddenChats[key]
    if hidden and at <= hidden and key ~= selected then return end
    if not last and key ~= selected then return end
    seen[key] = true
    table.insert(keys, { key = key, time = at })
  end
  for key in pairs(GlassSaved()) do Add(Canonical(key)) end
  for key in pairs(session) do Add(Canonical(key)) end
  if selected then Add(selected) end
  table.sort(keys, function (a, b)
    if a.time ~= b.time then return a.time > b.time end
    return a.key < b.key
  end)
  local list = {}
  local wanted = search:lower()
  for _, entry in ipairs(keys) do
    local chat = Chat(entry.key)
    local name = Readable(chat.name) and chat.name or ""
    if wanted == "" or name:lower():find(wanted, 1, true) then table.insert(list, chat) end
  end
  return list
end

local function UnreadTotal()
  local total = 0
  for _, count in pairs(unread) do total = total + count end
  -- (and whispers from someone the game hid for now)
  if ns.PendingWhisperCount then total = total + ns.PendingWhisperCount() end
  return total
end

----
-- Sending (as Glass does: in combat in instances the game blocks addons
-- from sending chat; kept and sent after the fight)

local queued, queueTimer = {}, nil

local function ChatLocked()
  local Locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if not Locked then return false end
  local ok, locked = pcall(Locked)
  return ok and locked or false
end

local function SendQueued()
  queueTimer = nil
  if #queued == 0 then return end
  if ChatLocked() then
    queueTimer = C_Timer.NewTimer(2, SendQueued)
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
  local list = queued
  queued = {}
  for _, whisper in ipairs(list) do
    local ok, problem = pcall(send, whisper.message, "WHISPER", nil, whisper.target)
    if not ok then print("|cffdfba69Glass Whisper Info|r:", L["The whisper couldn't be sent:"], problem) end
  end
end

local function Send(chat, message)
  if chat.bn then
    local account = chat.account or BNetFriend(chat.tag)
    local bnID = (account and account.bnetAccountID) or chat.bnID
    if not bnID then
      print("|cffdfba69Glass Whisper Info|r:", L["This Battle.net friend isn't online."])
      return
    end
    local sendBN = (C_BattleNet and C_BattleNet.SendWhisper) or _G.BNSendWhisper
    if not sendBN then
      print("|cffdfba69Glass Whisper Info|r:", L["The whisper couldn't be sent:"], "no Battle.net whisper API")
      return
    end
    local ok, problem = pcall(sendBN, bnID, message)
    if not ok then print("|cffdfba69Glass Whisper Info|r:", L["The whisper couldn't be sent:"], problem) end
    return
  end
  if not chat.target then
    print("|cffdfba69Glass Whisper Info|r:", L["The whisper couldn't be sent:"], "no target ("..tostring(chat.key)..")")
    return
  end
  local target = WhisperTarget(chat.target)
  if ChatLocked() then
    table.insert(queued, { target = target, message = message })
    print("|cffdfba69Glass Whisper Info|r:", L["Whispers can't be sent from here in combat in instances. Yours to %s goes out when the fight ends."]:format(target))
    if not queueTimer then queueTimer = C_Timer.NewTimer(2, SendQueued) end
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
  local ok, problem = pcall(send, message, "WHISPER", nil, target)
  if not ok then print("|cffdfba69Glass Whisper Info|r:", L["The whisper couldn't be sent:"], problem) end
end

----
-- Small pieces

local function Avatar(parent, size)
  local avatar = CreateFrame("Frame", nil, parent)
  avatar:SetSize(size, size)
  avatar.mask = avatar:CreateMaskTexture()
  avatar.mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  avatar.mask:SetAllPoints()
  avatar.bg = avatar:CreateTexture(nil, "BACKGROUND")
  avatar.bg:SetAllPoints()
  avatar.bg:SetTexture(WHITE)
  avatar.bg:AddMaskTexture(avatar.mask)
  avatar.icon = avatar:CreateTexture(nil, "ARTWORK")
  avatar.icon:SetAllPoints()
  avatar.letter = avatar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  avatar.letter:SetPoint("CENTER")
  return avatar
end

local function SetAvatar(avatar, chat, info)
  local class = (info and info.class) or chat.class
  local coords = class and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[class]
  avatar.letter:Hide()
  avatar.icon:SetTexCoord(0, 1, 0, 1)
  if coords then
    avatar.bg:Hide()
    avatar.icon:SetTexture(ns.CLASS_ICONS)
    avatar.icon:SetTexCoord(unpack(coords))
    avatar.icon:Show()
  elseif chat.bn then
    avatar.bg:Show()
    avatar.bg:SetVertexColor(0.05, 0.25, 0.45, 1)
    avatar.icon:SetTexture(BNET_ICON)
    avatar.icon:Show()
  else
    avatar.icon:Hide()
    avatar.bg:Show()
    avatar.bg:SetVertexColor(0.35, 0.4, 0.45, 1)
    SetFont(avatar.letter, math.floor(avatar:GetWidth() * 0.45), true)
    local name = Readable(chat.name) and chat.name or "?"
    avatar.letter:SetText(name:sub(1, 1):upper())
    avatar.letter:SetTextColor(1, 1, 1)
    avatar.letter:Show()
  end
end

local function IconButton(parent, icon, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.outline = b:CreateTexture(nil, "ARTWORK")
  b.outline:SetTexture(ns.ICONS..icon.."Outline")
  b.outline:SetAllPoints()
  b.outline:SetVertexColor(0, 0, 0, 0.6)
  b.icon = b:CreateTexture(nil, "OVERLAY")
  b.icon:SetTexture(ns.ICONS..icon)
  b.icon:SetAllPoints()
  return b
end

local function ShortTime(at)
  at = tonumber(at)
  if not at or at <= 0 then return "" end
  local today = date("*t")
  local then_ = date("*t", at)
  if today.year == then_.year and today.yday == then_.yday then return date("%H:%M", at) end
  local yesterday = date("*t", time() - 86400)
  if yesterday.year == then_.year and yesterday.yday == then_.yday then return L["Yesterday"] end
  return date("%d.%m.%y", at)
end

local function DayLabel(at)
  local today = date("*t")
  local then_ = date("*t", at)
  if today.year == then_.year and today.yday == then_.yday then return L["Today"] end
  local yesterday = date("*t", time() - 86400)
  if yesterday.year == then_.year and yesterday.yday == then_.yday then return L["Yesterday"] end
  return date("%d.%m.%Y", at)
end

local function DayOf(at)
  local t = date("*t", at)
  return t.year * 1000 + t.yday
end

-- The last message for the list: "You: ..." for yours, links as their name
local function Preview(line)
  if not line then return "" end
  if line.secret or not Readable(line.text) or type(line.text) ~= "string" then return L["Message (hidden in instances)"] end
  local text = line.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  if line.out then text = L["You: %s"]:format(text) end
  return text
end

----
-- The list on the left

local Render -- (below)

local function RowMenu(owner, chat)
  local MenuUtil = _G.MenuUtil
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local info = ns.Info(chat)
  MenuUtil.CreateContextMenu(owner, function (_, root)
    root:CreateTitle(Readable(chat.name) and chat.name or "?")
    for _, def in ipairs(ns.BUTTONS) do
      local usable = def.state(info)
      local entry = root:CreateButton(def.title, function () def.action(info); ns.TryWho() end)
      if not usable and entry.SetEnabled then entry:SetEnabled(false) end
    end
    root:CreateDivider()
    root:CreateButton(L["Remove from list"], function ()
      local last = LastLine(chat.key)
      db.hiddenChats[chat.key] = last and tonumber(last.time) or time()
      unread[chat.key] = nil
      if selected == chat.key then selected = nil end
      Render()
    end)
  end)
end

local function Row(i)
  local list = frame.list
  local row = list.rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, list.content)
  row:SetHeight(ROW_HEIGHT)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetPoint("TOPLEFT", 6, -2)
  row.bg:SetPoint("BOTTOMRIGHT", -6, 2)
  Rounded(row.bg)
  row.avatar = Avatar(row, AVATAR)
  row.avatar:SetPoint("LEFT", 12, 0)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.name:SetPoint("TOPLEFT", row.avatar, "TOPRIGHT", 10, -3)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.time = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.time:SetPoint("TOPRIGHT", -14, -12)
  row.time:SetJustifyH("RIGHT")
  row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
  row.badge = CreateFrame("Frame", nil, row)
  row.badge:SetSize(20, 20)
  row.badge:SetPoint("BOTTOMRIGHT", -14, 9)
  row.badge.mask = row.badge:CreateMaskTexture()
  row.badge.mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  row.badge.mask:SetAllPoints()
  row.badge.bg = row.badge:CreateTexture(nil, "ARTWORK")
  row.badge.bg:SetAllPoints()
  row.badge.bg:SetTexture(WHITE)
  row.badge.bg:AddMaskTexture(row.badge.mask)
  row.badge.text = row.badge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.badge.text:SetPoint("CENTER", 0, 0)
  row.preview = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.preview:SetPoint("BOTTOMLEFT", row.avatar, "BOTTOMRIGHT", 10, 3)
  row.preview:SetPoint("RIGHT", row.badge, "LEFT", -6, 0)
  row.preview:SetJustifyH("LEFT")
  row.preview:SetWordWrap(false)
  row:SetScript("OnEnter", function (self) self.hover = true; Render() end)
  row:SetScript("OnLeave", function (self) self.hover = false; Render() end)
  row:SetScript("OnClick", function (self, mouse)
    if not self.chat then return end
    if mouse == "RightButton" then
      RowMenu(self, self.chat)
      return
    end
    ns.SelectChat(self.chat.key)
  end)
  list.rows[i] = row
  return row
end

local function RenderList(chats)
  local theme = Theme()
  local list = frame.list
  local size = S().messengerFontSize or 13
  local visible = math.max(1, math.floor((list:GetHeight() or 200) / ROW_HEIGHT))
  listOffset = math.max(0, math.min(listOffset, #chats - visible))
  for i = 1, math.max(#list.rows, visible + 1) do
    local chat = chats[i + listOffset]
    local row = (chat or list.rows[i]) and Row(i)
    if row then
      row.chat = chat
      if chat and i <= visible + 1 then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", list.content, "TOPRIGHT", 0, -(i - 1) * ROW_HEIGHT)
        local isSelected = chat.key == selected
        row.bg:SetShown(isSelected or row.hover)
        Color(row.bg, isSelected and theme.active or theme.hover)
        local onActive = isSelected and theme.activeText
        SetAvatar(row.avatar, chat)
        SetFont(row.name, size + 1, true)
        row.name:SetText(chat.name)
        local count = unread[chat.key] or 0
        if onActive then
          TextColor(row.name, theme.activeText)
        elseif chat.class and not chat.bn then
          local r, g, b = ns.ClassColor(chat.class)
          row.name:SetTextColor(r, g, b)
        elseif chat.bn then
          row.name:SetTextColor(0.51, 0.77, 1)
        else
          TextColor(row.name, theme.text)
        end
        local last = LastLine(chat.key)
        SetFont(row.time, size - 2)
        row.time:SetText(last and ShortTime(last.time) or "")
        TextColor(row.time, onActive and theme.activeText or (count > 0 and theme.accent or theme.dim))
        SetFont(row.preview, size - 1)
        row.preview:SetText(Preview(last))
        TextColor(row.preview, onActive and theme.activeText or theme.dim, onActive and 0.85 or 1)
        row.badge:SetShown(count > 0)
        if count > 0 then
          Color(row.badge.bg, theme.accent)
          SetFont(row.badge.text, size - 2, true)
          row.badge.text:SetText(count > 99 and "99+" or count)
          row.badge.text:SetTextColor(S().messengerTheme == "imessage" and 1 or 0.05, S().messengerTheme == "imessage" and 1 or 0.08, S().messengerTheme == "imessage" and 1 or 0.1)
          row.badge:SetWidth(math.max(20, (Measure(row.badge.text) or 10) + 10))
        end
        row:Show()
      else
        row:Hide()
      end
    end
  end
  list.empty:SetShown(#chats == 0)
end

----
-- The chat on the right

local function Bubble(i)
  local view = frame.view
  local bubble = view.bubbles[i]
  if bubble then return bubble end
  bubble = CreateFrame("Frame", nil, view.content)
  bubble.bg = bubble:CreateTexture(nil, "BACKGROUND")
  bubble.bg:SetAllPoints()
  Rounded(bubble.bg)
  bubble.who = bubble:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bubble.who:SetPoint("TOPLEFT", BUBBLE_PAD_X, -BUBBLE_PAD_Y)
  bubble.who:SetJustifyH("LEFT")
  bubble.who:SetWordWrap(false)
  bubble.text = bubble:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bubble.text:SetPoint("TOPLEFT", BUBBLE_PAD_X, -BUBBLE_PAD_Y)
  bubble.text:SetJustifyH("LEFT")
  bubble.text:SetJustifyV("TOP")
  bubble.text:SetWordWrap(true)
  bubble.time = bubble:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bubble.time:SetPoint("BOTTOMRIGHT", -BUBBLE_PAD_X + 2, BUBBLE_PAD_Y - 2)
  -- Links: their tooltip on hover, shift-click puts them in the box
  bubble:SetHyperlinksEnabled(true)
  bubble:SetScript("OnHyperlinkEnter", function (self, link)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Hide() return end
    GameTooltip:Show()
  end)
  bubble:SetScript("OnHyperlinkLeave", function () GameTooltip:Hide() end)
  bubble:SetScript("OnHyperlinkClick", function (_, link, text)
    -- (a link in secret text can't be read: only its tooltip works)
    if not (Readable(link) and Readable(text)) then return end
    if IsShiftKeyDown() and frame.input then
      frame.input:SetFocus()
      frame.input:Insert(text)
    elseif type(link) == "string" and link:match("^https?:") then
      Glass:Dispatch("Glass/OPEN_COPY", { title = "Glass Forever: Copy link", text = link, height = 140 })
    end
  end)
  view.bubbles[i] = bubble
  return bubble
end

local function DayPill(i)
  local view = frame.view
  local pill = view.days[i]
  if pill then return pill end
  pill = CreateFrame("Frame", nil, view.content)
  pill.bg = pill:CreateTexture(nil, "BACKGROUND")
  pill.bg:SetAllPoints()
  Rounded(pill.bg)
  pill.text = pill:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  pill.text:SetPoint("CENTER")
  view.days[i] = pill
  return pill
end

local function RenderChat()
  local theme = Theme()
  local view = frame.view
  local chat = selected and Chat(selected)
  frame.header:SetShown(chat ~= nil)
  frame.inputBar:SetShown(chat ~= nil)
  frame.placeholderNote:SetShown(chat == nil)
  if not chat then
    for _, bubble in ipairs(view.bubbles) do bubble:Hide() end
    for _, pill in ipairs(view.days) do pill:Hide() end
    return
  end

  -- Header: avatar, name, the info and the buttons
  local info = ns.Info(chat)
  frame.chatInfo = info
  local size = S().messengerFontSize or 13
  SetAvatar(frame.header.avatar, chat, info)
  SetFont(frame.header.name, size + 2, true)
  frame.header.name:SetText(chat.name)
  local r, g, b = ns.ClassColor(info.class)
  if info.class then frame.header.name:SetTextColor(r, g, b) else TextColor(frame.header.name, theme.text) end
  SetFont(frame.header.info, size - 2)
  frame.header.info:SetText(ns.Summary(info, true))
  for _, b2 in ipairs(frame.header.buttons) do
    if S().buttons[b2.def.id] == false then
      b2:Hide()
    else
      local usable, note, alert = b2.def.state(info)
      b2.usable, b2.note = usable, note
      local c = alert and { 1, 0.35, 0.35 } or theme.dim
      b2.icon:SetVertexColor(c[1], c[2], c[3], usable and (b2.hover and 1 or 0.85) or 0.3)
      b2:Show()
    end
  end
  local x = -40
  for i = #frame.header.buttons, 1, -1 do
    local b2 = frame.header.buttons[i]
    if b2:IsShown() then
      b2:ClearAllPoints()
      b2:SetPoint("RIGHT", frame.header, "RIGHT", x, 0)
      x = x - 26
    end
  end
  frame.header.info:SetPoint("RIGHT", frame.header, "RIGHT", x - 4, 0)
  frame.header.name:SetPoint("RIGHT", frame.header, "RIGHT", x - 4, 0)

  -- Messages: bubbles from the top, the view kept at the bottom unless
  -- you scrolled up
  local width = view:GetWidth() or 300
  local maxText = math.max(80, width * BUBBLE_PART - BUBBLE_PAD_X * 2)
  local y, used, days = 10, 0, 0
  local lastDay, lastOut, lastFrom
  local timeSize = math.max(8, size - 3)
  for _, line in ipairs(Lines(selected)) do
    local day = DayOf(line.time)
    if day ~= lastDay then
      lastDay, lastOut, lastFrom = day, nil, nil
      days = days + 1
      local pill = DayPill(days)
      SetFont(pill.text, size - 2)
      pill.text:SetText(DayLabel(line.time))
      TextColor(pill.text, theme.dim)
      Color(pill.bg, theme.header, 0.95)
      pill:SetSize((Measure(pill.text) or 60) + 20, size + 10)
      pill:ClearAllPoints()
      pill:SetPoint("TOP", view.content, "TOP", 0, -y)
      pill:Show()
      y = y + size + 10 + GROUP_GAP
    end
    used = used + 1
    local bubble = Bubble(used)
    local out = line.out and true or false
    if lastOut ~= nil and lastOut ~= out then y = y + GROUP_GAP - GAP end
    -- The character it went through, on top of the first bubble of a run
    -- ("to Name" on yours); none for Battle.net lines
    local whoText
    if line.from and (line.from ~= lastFrom or out ~= lastOut) then
      local who = Chat(line.from)
      local name = Readable(who.name) and who.name or "?"
      whoText = out and L["to %s"]:format(name) or name
      local coords = who.class and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[who.class]
      if coords then
        local iconSize = math.max(8, size - 1)
        whoText = ("|T%s:%d:%d:0:0:256:256:%d:%d:%d:%d|t "):format(ns.CLASS_ICONS, iconSize, iconSize,
          coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)..whoText
      end
      SetFont(bubble.who, math.max(8, size - 2), true)
      bubble.who:SetText(whoText)
      bubble.who:SetWidth(0)
      if who.class then
        bubble.who:SetTextColor(ns.ClassColor(who.class))
      else
        TextColor(bubble.who, theme.accent)
      end
    end
    bubble.who:SetShown(whoText ~= nil)
    lastOut, lastFrom = out, line.from
    local readable = not line.secret and Readable(line.text) and type(line.text) == "string"
    -- (secret text: drawn by the game, unread; its size is a guess)
    local drawn = not readable and line.hasHidden
    SetFont(bubble.text, size)
    bubble.text:SetWidth(0)
    if readable then
      bubble.text:SetText(line.text)
    elseif drawn then
      bubble.text:SetText(line.hidden)
    else
      bubble.text:SetText(L["Message (hidden in instances) – the chat shows it"])
    end
    SetFont(bubble.time, timeSize)
    bubble.time:SetText(date("%H:%M", line.time))
    local timeWidth = (Measure(bubble.time) or 30) + 6
    local natural = Measure(bubble.text) or maxText
    local textWidth = math.min(maxText, natural)
    bubble.text:SetWidth(textWidth)
    local textHeight = bubble.text:GetStringHeight()
    if not Readable(textHeight) then textHeight = size * 2.4 end
    local whoHeight, whoWidth = 0, 0
    if whoText then
      whoHeight = size + 1
      whoWidth = math.min(maxText, Measure(bubble.who) or 60)
      bubble.who:SetWidth(whoWidth)
    end
    bubble.text:ClearAllPoints()
    bubble.text:SetPoint("TOPLEFT", BUBBLE_PAD_X, -BUBBLE_PAD_Y - whoHeight)
    -- (the time beside the text's last line if it fits, else below it)
    local lineHeight = size + 2
    local beside = natural + timeWidth <= maxText
    local boxWidth = math.max(whoWidth, beside and (textWidth + timeWidth) or math.max(textWidth, timeWidth)) + BUBBLE_PAD_X * 2
    local boxHeight = textHeight + BUBBLE_PAD_Y * 2 + (beside and 0 or (timeSize + 2))
    if beside and textHeight < lineHeight then boxHeight = lineHeight + BUBBLE_PAD_Y * 2 end
    boxHeight = boxHeight + whoHeight
    bubble:SetSize(boxWidth, boxHeight)
    Color(bubble.bg, out and theme.outgoing or theme.incoming)
    TextColor(bubble.text, out and theme.outText or theme.text)
    if not readable and not drawn then bubble.text:SetTextColor(0.6, 0.6, 0.6) end
    TextColor(bubble.time, out and theme.outDim or theme.dim)
    bubble:ClearAllPoints()
    if out then
      bubble:SetPoint("TOPRIGHT", view.content, "TOPRIGHT", -12, -y)
    else
      bubble:SetPoint("TOPLEFT", view.content, "TOPLEFT", 12, -y)
    end
    bubble:Show()
    y = y + boxHeight + GAP
  end
  for i = used + 1, #view.bubbles do view.bubbles[i]:Hide() end
  for i = days + 1, #view.days do view.days[i]:Hide() end

  local total = y + 10
  local wasAtBottom = view.atBottom ~= false
  view.content:SetSize(width, total)
  view:UpdateScrollChildRect()
  local most = math.max(0, total - (view:GetHeight() or 0))
  if wasAtBottom or view.chatShown ~= selected then
    view:SetVerticalScroll(most)
    view.atBottom = true
  else
    view:SetVerticalScroll(math.min(view:GetVerticalScroll(), most))
  end
  view.chatShown = selected
  view.empty:SetShown(used == 0)
end

----
-- Colors of the whole window (the theme)

local function Paint()
  local theme = Theme()
  Color(frame.bg, theme.list, 0.97)
  Color(frame.chatBg, theme.chat, 0.97)
  Color(frame.header.bg, theme.header, 1)
  Color(frame.listDivider, theme.line, 1)
  Color(frame.inputBar.field, theme.field, 1)
  Color(frame.search.bg, theme.field, 1)
  TextColor(frame.title, theme.text)
  TextColor(frame.input.placeholder, theme.dim)
  TextColor(frame.search.placeholder, theme.dim)
  TextColor(frame.placeholderNote, theme.dim)
  TextColor(frame.list.empty, theme.dim)
  TextColor(frame.view.empty, theme.dim)
  frame.input:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
  frame.search:SetTextColor(theme.text[1], theme.text[2], theme.text[3])
  local size = S().messengerFontSize or 13
  SetFont(frame.title, size + 5, true)
  for _, fs in ipairs({ frame.input.placeholder, frame.search.placeholder, frame.placeholderNote,
    frame.list.empty, frame.view.empty }) do
    SetFont(fs, size)
  end
  frame.input:SetFont(FontFile(), size, "")
  frame.search:SetFont(FontFile(), size - 1, "")
  frame.close.icon:SetVertexColor(theme.dim[1], theme.dim[2], theme.dim[3])
end

local function Layout()
  local width = S().messengerListWidth or 210
  frame.listPane:SetWidth(width)
end

function Render()
  if not frame or not frame:IsShown() then return end
  groups = nil
  RenderList(ChatKeys())
  RenderChat()
end

----
-- The window

local function SavePlace()
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  db.messenger = db.messenger or {}
  local place = db.messenger
  place.point, place.relativePoint, place.x, place.y = point, relativePoint, x, y
  place.width, place.height = frame:GetSize()
end

local function Draggable(region)
  region:EnableMouse(true)
  region:RegisterForDrag("LeftButton")
  region:SetScript("OnDragStart", function () frame:StartMoving() end)
  region:SetScript("OnDragStop", function ()
    frame:StopMovingOrSizing()
    SavePlace()
  end)
end

local function EditBox(parent, placeholderText)
  local box = CreateFrame("EditBox", nil, parent)
  box:SetAutoFocus(false)
  box:SetFontObject(_G.ChatFontNormal)
  box:SetTextInsets(12, 12, 0, 0)
  box.placeholder = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.placeholder:SetPoint("LEFT", 12, 0)
  box.placeholder:SetText(placeholderText)
  local function Update()
    box.placeholder:SetShown(box:GetText() == "" and not box:HasFocus())
  end
  box:SetScript("OnEditFocusGained", Update)
  box:SetScript("OnEditFocusLost", Update)
  box:SetScript("OnTextChanged", function (self, userInput)
    Update()
    if self.OnText then self:OnText(userInput) end
  end)
  box:SetScript("OnEscapePressed", function (self) self:ClearFocus() end)
  return box
end

local function CreateMessenger()
  frame = CreateFrame("Frame", "GlassWhisperInfoMessenger", UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(460, 260, 1400, 1000) end
  frame:EnableMouse(true)
  local place = db.messenger or {}
  frame:SetSize(place.width or 680, place.height or 420)
  if place.point then
    frame:SetPoint(place.point, UIParent, place.relativePoint or place.point, place.x or 0, place.y or 0)
  else
    frame:SetPoint("CENTER", 0, 60)
  end
  frame:Hide()

  frame.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
  frame.bg:SetAllPoints()
  Rounded(frame.bg)

  -- The list pane
  local listPane = CreateFrame("Frame", nil, frame)
  listPane:SetPoint("TOPLEFT")
  listPane:SetPoint("BOTTOMLEFT")
  frame.listPane = listPane
  Draggable(listPane)

  frame.title = listPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 16, -14)
  frame.title:SetText(L["Chats"])

  local searchBox = EditBox(listPane, L["Search"])
  searchBox:SetPoint("TOPLEFT", 10, -LIST_HEADER)
  searchBox:SetPoint("TOPRIGHT", -10, -LIST_HEADER)
  searchBox:SetHeight(SEARCH_HEIGHT)
  searchBox.bg = searchBox:CreateTexture(nil, "BACKGROUND")
  searchBox.bg:SetAllPoints()
  Rounded(searchBox.bg)
  function searchBox:OnText()
    search = self:GetText() or ""
    listOffset = 0
    Render()
  end
  searchBox:SetScript("OnEnterPressed", function (self) self:ClearFocus() end)
  frame.search = searchBox

  local list = CreateFrame("Frame", nil, listPane)
  list:SetPoint("TOPLEFT", 0, -LIST_HEADER - SEARCH_HEIGHT - 8)
  list:SetPoint("BOTTOMRIGHT", 0, 8)
  list:SetClipsChildren(true)
  list.content = CreateFrame("Frame", nil, list)
  list.content:SetPoint("TOPLEFT")
  list.content:SetPoint("TOPRIGHT")
  list.content:SetHeight(1)
  list.rows = {}
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function (_, delta)
    listOffset = math.max(0, listOffset - delta)
    Render()
  end)
  list:SetScript("OnSizeChanged", function () Render() end)
  list.empty = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  list.empty:SetPoint("TOP", 0, -30)
  list.empty:SetText(L["No chats yet"])
  frame.list = list

  frame.listDivider = frame:CreateTexture(nil, "BORDER")
  frame.listDivider:SetWidth(1)
  frame.listDivider:SetPoint("TOPLEFT", listPane, "TOPRIGHT")
  frame.listDivider:SetPoint("BOTTOMLEFT", listPane, "BOTTOMRIGHT")
  Flat(frame.listDivider)

  -- The edge between list and chat: dragged, the list gets wider or narrower
  local grip = CreateFrame("Frame", nil, frame)
  grip:SetPoint("TOPLEFT", listPane, "TOPRIGHT", -4, 0)
  grip:SetPoint("BOTTOMRIGHT", listPane, "BOTTOMRIGHT", 4, 0)
  grip:EnableMouse(true)
  grip.line = grip:CreateTexture(nil, "OVERLAY")
  grip.line:SetPoint("TOP")
  grip.line:SetPoint("BOTTOM")
  grip.line:SetWidth(2)
  Flat(grip.line)
  grip.line:Hide()
  grip:SetScript("OnEnter", function (self)
    local c = Theme().accent
    self.line:SetVertexColor(c[1], c[2], c[3], 0.8)
    self.line:Show()
  end)
  grip:SetScript("OnLeave", function (self)
    if not self.dragging then self.line:Hide() end
  end)
  grip:SetScript("OnMouseDown", function (self, mouse)
    if mouse ~= "LeftButton" then return end
    self.dragging = true
    local scale = frame:GetEffectiveScale()
    local startX = GetCursorPosition() / scale
    local startWidth = S().messengerListWidth or 210
    self:SetScript("OnUpdate", function ()
      local x = GetCursorPosition() / scale
      local most = math.min(ns.LIST_MAX, (frame:GetWidth() or 600) - 260)
      local width = math.floor(math.max(ns.LIST_MIN, math.min(most, startWidth + x - startX)) + 0.5)
      if width ~= S().messengerListWidth then
        S().messengerListWidth = width
        listPane:SetWidth(width)
      end
    end)
  end)
  grip:SetScript("OnMouseUp", function (self)
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    if not self:IsMouseOver() then self.line:Hide() end
    Render()
  end)
  frame.grip = grip

  -- The chat pane
  local chatPane = CreateFrame("Frame", nil, frame)
  chatPane:SetPoint("TOPLEFT", listPane, "TOPRIGHT", 1, 0)
  chatPane:SetPoint("BOTTOMRIGHT")
  frame.chatPane = chatPane
  grip:SetFrameLevel(chatPane:GetFrameLevel() + 20)
  frame.chatBg = chatPane:CreateTexture(nil, "BACKGROUND", nil, -7)
  frame.chatBg:SetAllPoints()
  Rounded(frame.chatBg)

  local close = IconButton(frame, "buttonIgnore", 14)
  close.icon:SetTexture(GLASS_ASSETS.."Buttons\\close")
  close.outline:SetTexture(GLASS_ASSETS.."Buttons\\closeOutline")
  close:SetPoint("TOPRIGHT", -12, -18)
  close:SetFrameLevel(chatPane:GetFrameLevel() + 10)
  close:SetScript("OnClick", function () frame:Hide() end)
  close:SetScript("OnEnter", function (self) self.icon:SetVertexColor(1, 1, 1) end)
  close:SetScript("OnLeave", function () Paint() end)
  frame.close = close

  -- Header
  local header = CreateFrame("Frame", nil, chatPane)
  header:SetPoint("TOPLEFT")
  header:SetPoint("TOPRIGHT")
  header:SetHeight(HEADER_HEIGHT)
  header.bg = header:CreateTexture(nil, "BACKGROUND")
  header.bg:SetAllPoints()
  Rounded(header.bg)
  Draggable(header)
  header:SetScript("OnEnter", function (self)
    if frame.chatInfo then ns.ShowTooltip(self, frame.chatInfo) end
  end)
  header:SetScript("OnLeave", function () GameTooltip:Hide() end)
  header.avatar = Avatar(header, 34)
  header.avatar:SetPoint("LEFT", 12, 0)
  header.name = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header.name:SetPoint("TOPLEFT", header.avatar, "TOPRIGHT", 10, -1)
  header.name:SetJustifyH("LEFT")
  header.name:SetWordWrap(false)
  header.info = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header.info:SetPoint("BOTTOMLEFT", header.avatar, "BOTTOMRIGHT", 10, 1)
  header.info:SetJustifyH("LEFT")
  header.info:SetWordWrap(false)
  header.buttons = {}
  for _, def in ipairs(ns.BUTTONS) do
    local b = IconButton(header, def.icon, 20)
    b.def = def
    b:SetScript("OnEnter", function (self)
      self.hover = true
      RenderChat()
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(def.title, 1, 1, 1)
      if self.note then GameTooltip:AddLine(self.note, 0.7, 0.7, 0.7, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function (self)
      self.hover = false
      RenderChat()
      GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function (self)
      if not self.usable or not frame.chatInfo then return end
      def.action(frame.chatInfo)
      ns.TryWho()
      RenderChat()
    end)
    table.insert(header.buttons, b)
  end
  frame.header = header

  -- Messages
  local view = CreateFrame("ScrollFrame", nil, chatPane)
  view:SetPoint("TOPLEFT", 0, -HEADER_HEIGHT)
  view:SetPoint("BOTTOMRIGHT", 0, INPUT_BAR)
  view.content = CreateFrame("Frame", nil, view)
  view.content:SetSize(1, 1)
  view:SetScrollChild(view.content)
  view.bubbles, view.days = {}, {}
  view:EnableMouseWheel(true)
  view:SetScript("OnMouseWheel", function (self, delta)
    local most = math.max(0, (self.content:GetHeight() or 0) - (self:GetHeight() or 0))
    local value = math.max(0, math.min(most, self:GetVerticalScroll() - delta * 40))
    self:SetVerticalScroll(value)
    self.atBottom = value >= most - 2
  end)
  view:SetScript("OnSizeChanged", function () RenderChat() end)
  view.empty = view:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  view.empty:SetPoint("CENTER")
  view.empty:SetText(L["No messages yet – say hello!"])
  frame.view = view

  frame.placeholderNote = chatPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.placeholderNote:SetPoint("CENTER")
  frame.placeholderNote:SetText(L["Choose a chat on the left"])

  -- The box to write in
  local inputBar = CreateFrame("Frame", nil, chatPane)
  inputBar:SetPoint("BOTTOMLEFT")
  inputBar:SetPoint("BOTTOMRIGHT")
  inputBar:SetHeight(INPUT_BAR)
  inputBar.field = inputBar:CreateTexture(nil, "BACKGROUND")
  inputBar.field:SetPoint("TOPLEFT", 12, -8)
  inputBar.field:SetPoint("BOTTOMRIGHT", -26, 8)
  Rounded(inputBar.field)
  frame.inputBar = inputBar

  local input = EditBox(inputBar, L["Write a message"])
  input:SetAllPoints(inputBar.field)
  input:SetMaxLetters(255)
  input:SetScript("OnEnterPressed", function (self)
    local text = self:GetText()
    if not text or text == "" or not selected then
      self:ClearFocus()
      return
    end
    Send(Chat(selected), text)
    self:AddHistoryLine(text)
    self:SetText("")
  end)
  input:HookScript("OnKeyDown", function () ns.TryWho() end)
  frame.input = input

  -- Resize corner
  local resize = CreateFrame("Button", nil, frame)
  resize:SetSize(14, 14)
  resize:SetPoint("BOTTOMRIGHT", -3, 3)
  resize.icon = resize:CreateTexture(nil, "OVERLAY")
  resize.icon:SetAllPoints()
  resize.icon:SetTexture(GLASS_ASSETS.."Buttons\\buttonResize")
  resize.icon:SetVertexColor(0.6, 0.6, 0.6, 0.6)
  resize:SetFrameLevel(chatPane:GetFrameLevel() + 10)
  resize:SetScript("OnMouseDown", function () frame:StartSizing("BOTTOMRIGHT") end)
  resize:SetScript("OnMouseUp", function ()
    frame:StopMovingOrSizing()
    SavePlace()
    Render()
  end)

  -- Shift-click links go into the box while it has the keys
  local function InsertLink(link)
    if frame.input:HasFocus() and type(link) == "string" then frame.input:Insert(link) end
  end
  local Util = _G.ChatFrameUtil
  if Util and Util.InsertLink then hooksecurefunc(Util, "InsertLink", InsertLink)
  elseif _G.ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", InsertLink) end

  frame:SetScript("OnShow", function ()
    ns.AskLists()
    Paint()
    Layout()
    Render()
    if button then button.Update() end
  end)
  frame:SetScript("OnHide", function ()
    frame.input:ClearFocus()
    frame.search:ClearFocus()
    if button then button.Update() end
  end)
  frame:SetScript("OnMouseDown", function () ns.TryWho() end)
  Paint()
  Layout()
end

----
-- Showing chats

-- Opens the messenger on this chat (focus: the keys go to its box)
function ns.SelectChat(key, focus)
  if not On() then return end
  if not frame then CreateMessenger() end
  groups = nil
  key = Canonical(key)
  selected = key
  unread[key] = nil
  db.hiddenChats[key] = nil
  if key and key:sub(1, 2) == "w:" then
    local chat = Chat(key)
    if chat.target then ns.QueueWho(chat.target) end
  end
  if not frame:IsShown() then frame:Show() else Render() end
  frame:Raise()
  if frame.view then frame.view.atBottom = true end
  RenderChat()
  if focus then frame.input:SetFocus() end
  ns.TryWho()
  if button then button.Update() end
end

local function Toggle()
  if not frame then CreateMessenger() end
  if frame:IsShown() then
    frame:Hide()
    return
  end
  -- (the first chat with something new, else the one shown last, else the newest)
  local target = selected
  for key, count in pairs(unread) do
    if count > 0 then target = key break end
  end
  if not target then
    local chats = ChatKeys()
    target = chats[1] and chats[1].key
  end
  if target then ns.SelectChat(target) else frame:Show() end
end

----
-- The envelope: always there, where Glass has its own; the number of new
-- messages on it. Click: the messenger; right click: the style.

local function GlassEnvelope()
  local UIManager = Glass.GetModule and Glass:GetModule("UIManager", true)
  local dock = UIManager and UIManager.dock
  if not dock then return nil, nil end
  if button and button.glass then return button.glass, dock end
  for _, child in ipairs({ dock:GetChildren() }) do
    if child.animations and child.glowPulse then return child, dock end
  end
  return nil, dock
end

local function StyleMenu(owner)
  local MenuUtil = _G.MenuUtil
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function (_, root)
    root:CreateTitle(L["Whisper window style"])
    for _, entry in ipairs({ { "glass", L["Glass (windows)"] }, { "messenger", L["Messenger (chat list)"] } }) do
      root:CreateRadio(entry[2], function () return S().whisperStyle == entry[1] end, function ()
        S().whisperStyle = entry[1]
        ns.Apply()
      end)
    end
  end)
end

local function CreateButton()
  button = CreateFrame("Button", nil, UIParent)
  button:SetSize(20, 20)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(20)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button.glow = button:CreateTexture(nil, "BACKGROUND")
  button.glow:SetTexture(GLASS_ASSETS.."Buttons\\whisperGlow")
  button.glow:SetBlendMode("ADD")
  button.glow:SetPoint("CENTER")
  button.glow:SetSize(34, 34)
  button.outline = button:CreateTexture(nil, "ARTWORK")
  button.outline:SetTexture(GLASS_ASSETS.."Buttons\\buttonWhisperOutline")
  button.outline:SetAllPoints()
  button.outline:SetVertexColor(0, 0, 0, 0.85)
  button.icon = button:CreateTexture(nil, "OVERLAY")
  button.icon:SetTexture(GLASS_ASSETS.."Buttons\\buttonWhisper")
  button.icon:SetAllPoints()
  button.count = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  button.count:SetPoint("LEFT", button, "RIGHT", 2, 0)
  button.pulse = button.glow:CreateAnimationGroup()
  button.pulse:SetLooping("BOUNCE")
  local breath = button.pulse:CreateAnimation("Alpha")
  breath:SetFromAlpha(0.7)
  breath:SetToAlpha(0.2)
  breath:SetDuration(0.8)
  breath:SetSmoothing("IN_OUT")

  function button.Update()
    if not On() then button:Hide() return end
    local glass, dock = GlassEnvelope()
    button.glass = glass
    button:ClearAllPoints()
    local size = Glass.db and Glass.db.profile and Glass.db.profile.whisperIconSize or 20
    button:SetSize(size, size)
    if glass then
      -- (on Glass' icon itself, not its frame, which has room for the number;
      -- and the same picture: envelope or speech bubble, Glass' options)
      local ref = glass.outline or glass
      button:SetPoint("CENTER", ref, "CENTER")
      button:SetScale(glass:GetEffectiveScale() / UIParent:GetEffectiveScale())
      if glass.icon and glass.icon.GetTexture and glass.icon:GetTexture() then
        button.icon:SetTexture(glass.icon:GetTexture())
        button.outline:SetTexture(glass.outline:GetTexture())
      end
    elseif dock then
      button:SetPoint("RIGHT", dock, "RIGHT", -6, 0)
    else
      button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 380, 220)
    end
    local total = UnreadTotal()
    local gold = { 0.875, 0.729, 0.412 }
    local c = total > 0 and Theme().accent or gold
    button.icon:SetVertexColor(c[1], c[2], c[3], (total > 0 or button.hover or (frame and frame:IsShown())) and 1 or 0.75)
    button.count:SetText(total > 0 and total or "")
    TextColor(button.count, c)
    button.glow:SetVertexColor(c[1], c[2], c[3], 1)
    button.glow:SetShown(total > 0)
    if total > 0 then
      if not button.pulse:IsPlaying() then button.pulse:Play() end
    else
      button.pulse:Stop()
    end
    button:Show()
  end

  button:SetScript("OnClick", function (self, mouse)
    if mouse == "RightButton" then StyleMenu(self) return end
    Toggle()
  end)
  button:SetScript("OnEnter", function (self)
    self.hover = true
    self.Update()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Whispers"], 1, 1, 1)
    GameTooltip:AddLine(L["Click: open the messenger"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Right click: style"], 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function (self)
    self.hover = false
    self.Update()
    GameTooltip:Hide()
  end)
end

----
-- Glass' own windows and envelope, hidden while the messenger is on

local hooked = {}
local function HookGlassWindow(window)
  if hooked[window] then return end
  hooked[window] = true
  window:HookScript("OnShow", function (self)
    if not On() then return end
    self:Hide()
    local conversation = self.conversation
    local key = conversation and conversation.key
    if not key then return end
    -- (opened to type in: Glass gives its box the keys right after showing)
    -- (a whisper that just came in: Glass opening it by itself, which
    -- doesn't change the chat you're reading; else you opened it)
    C_Timer.After(0, function ()
      local byWhisper = heardAt[key] and GetTime() - heardAt[key] < 1
      if focusWanted == self or not byWhisper then
        focusWanted = nil
        ns.SelectChat(key, true)
      elseif not (frame and frame:IsShown()) and S().messengerAutoOpen then
        ns.SelectChat(key)
      end
    end)
  end)
  if window.input then
    window.input:HookScript("OnEditFocusGained", function (box)
      if not On() then return end
      box:ClearFocus()
      focusWanted = window
    end)
  end
  if On() and window:IsShown() then window:Hide() end
end

local function HideGlassEnvelope()
  local glass = GlassEnvelope()
  if not glass then return end
  if button then button.glass = glass end
  glass:SetAlpha(On() and 0 or 1)
  glass:EnableMouse(not On())
end

local function Watch()
  for _, window in ipairs(ns.GlassWindows and ns.GlassWindows() or {}) do HookGlassWindow(window) end
  -- (Glass windows the plugin hasn't found yet)
  local i = 1
  while _G["GlassWhisperWindow"..i] do
    HookGlassWindow(_G["GlassWhisperWindow"..i])
    i = i + 1
  end
  HideGlassEnvelope()
  if button then button.Update() end
end

----
-- Whispers

local EVENTS = {
  CHAT_MSG_WHISPER = { bn = false, out = false },
  CHAT_MSG_WHISPER_INFORM = { bn = false, out = true },
  CHAT_MSG_BN_WHISPER = { bn = true, out = false },
  CHAT_MSG_BN_WHISPER_INFORM = { bn = true, out = true },
}

-- The same keys as Glass: "w:name" and "bn:BattleTag"
local function KeyOf(kind, sender, bnID)
  if kind.bn then
    if not Readable(bnID) then return nil end
    local tag = BNetTag(bnID)
    if tag then return "bn:"..tag end
    -- (an entry with no BattleTag: a character, in its own chat)
    local key = TaglessCharacter(BNetFriendByID(bnID))
    return key or (bnID and ("bnid:"..bnID)) or nil
  end
  return "w:"..WhisperTarget(sender):lower()
end

-- In instances (a boss fight, a key, rated PvP) the game can hide even who
-- whispered, not just the text: such a whisper waits here, with the game's
-- number for its line, and goes in its chat once the game tells again who it
-- was (after the fight). Secret text is filled in the same way.
local pendingWhispers = {} -- { time, out, kind, lineID, guid, text }
local PENDING_FOR = 3 * 3600

local function LineValue(api, lineID)
  local get = C_ChatInfo and C_ChatInfo[api]
  if not get or lineID == nil then return nil end
  local ok, value = pcall(get, lineID)
  if not ok or not Readable(value) or type(value) ~= "string" or value == "" then return nil end
  return value
end

local function ReadableID(value)
  return Readable(value) and type(value) == "number" and value or nil
end

-- Who whispered, from what the game tells by now: a chat key, or nil
local function PendingKey(entry)
  local sender = entry.sender or LineValue("GetChatLineSenderName", entry.lineID)
  if not sender and not entry.kind.bn and entry.guid and _G.GetPlayerInfoByGUID then
    local ok, _, _, _, _, _, name, realm = pcall(_G.GetPlayerInfoByGUID, entry.guid)
    if ok and Readable(name) and type(name) == "string" and name ~= "" then
      sender = name
      if Readable(realm) and type(realm) == "string" and realm ~= "" then sender = name.."-"..realm end
    end
  end
  if not sender then return nil end
  if not entry.kind.bn then return KeyOf(entry.kind, sender) end
  -- (Battle.net: the sender is the friend's account name)
  if not (C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return nil end
  for i = 1, (_G.BNGetNumFriends and _G.BNGetNumFriends() or 0) do
    local info = C_BattleNet.GetFriendAccountInfo(i)
    if info and Readable(info.accountName) and info.accountName == sender then
      return KeyOf(entry.kind, sender, ReadableID(info.bnetAccountID))
    end
  end
  return nil
end

-- A line that was secret, now readable: also kept by Glass for next time
local function SaveLine(raw, line)
  local glassDB = Glass.db
  if not (glassDB and glassDB.char) then return end
  if glassDB.profile and glassDB.profile.keepHistory == false then return end
  glassDB.char.whisperConversations = glassDB.char.whisperConversations or {}
  local list = glassDB.char.whisperConversations
  if type(list[raw]) ~= "table" then list[raw] = { lines = {} } end
  if type(list[raw].lines) ~= "table" then list[raw].lines = {} end
  local lines = list[raw].lines
  local at = #lines + 1
  while at > 1 and (tonumber(lines[at - 1].time) or 0) > line.time do at = at - 1 end
  table.insert(lines, at, { time = line.time, out = line.out, text = line.text })
end

local function AddSessionLine(raw, line)
  session[raw] = session[raw] or {}
  local own = session[raw]
  -- (in time order: a whisper that waited goes where it belongs)
  local at = #own + 1
  while at > 1 and own[at - 1].time > line.time do at = at - 1 end
  table.insert(own, at, line)
  while #own > 300 do table.remove(own, 1) end
  groups = nil
end

local function ResolvePending()
  if ChatLocked() then return end
  local changed = false
  -- Secret text in lines whose sender was known
  for raw, own in pairs(session) do
    for _, line in ipairs(own) do
      if line.secret and line.lineID then
        local text = LineValue("GetChatLineText", line.lineID)
        if text then
          line.text, line.secret, line.lineID = text, false, nil
          line.hidden, line.hasHidden = nil, nil
          SaveLine(raw, line)
          changed = true
        elseif time() - line.time > PENDING_FOR then
          line.lineID = nil
        end
      end
    end
  end
  -- Whispers from someone the game hid
  for i = #pendingWhispers, 1, -1 do
    local entry = pendingWhispers[i]
    local raw = PendingKey(entry)
    if raw then
      table.remove(pendingWhispers, i)
      local text = Readable(entry.text) and type(entry.text) == "string" and entry.text
        or LineValue("GetChatLineText", entry.lineID)
      local line = { time = entry.time, out = entry.kind.out, text = text or nil, secret = not text }
      -- (Readable first: even comparing secret text with nil is an error)
      if not text and not Readable(entry.text) then
        line.hidden, line.hasHidden = entry.text, true
        line.lineID = entry.lineID
      end
      AddSessionLine(raw, line)
      if text then SaveLine(raw, line) end
      local key = Canonical(raw)
      db.hiddenChats[key] = nil
      if not entry.kind.out and not (frame and frame:IsShown() and selected == key) then
        unread[key] = (unread[key] or 0) + 1
      end
      changed = true
    elseif time() - entry.time > PENDING_FOR then
      table.remove(pendingWhispers, i)
      changed = true
    end
  end
  if changed and On() then
    Render()
    if button then button.Update() end
  end
end

local function HasPending()
  if #pendingWhispers > 0 then return true end
  for _, own in pairs(session) do
    for _, line in ipairs(own) do
      if line.secret and line.lineID then return true end
    end
  end
  return false
end

function ns.PendingWhisperCount()
  local count = 0
  for _, entry in ipairs(pendingWhispers) do
    if not entry.kind.out then count = count + 1 end
  end
  return count
end

local function OnWhisper(event, text, sender, ...)
  local kind = EVENTS[event]
  if not kind then return end
  local lineID = ReadableID((select(9, ...)))
  if not Readable(sender) then
    -- (who it was: hidden for now, see above)
    local guid = select(10, ...)
    table.insert(pendingWhispers, {
      time = time(), kind = kind, lineID = lineID, text = text,
      guid = Readable(guid) and type(guid) == "string" and guid ~= "" and guid or nil,
    })
    if On() and button then button.Update() end
    return
  end
  if type(sender) ~= "string" or sender == "" then return end
  local bnID = select(11, ...)
  local raw = KeyOf(kind, sender, bnID)
  if not raw then
    -- (a Battle.net friend whose account id the game hid: by name, later)
    if kind.bn then
      table.insert(pendingWhispers, { time = time(), kind = kind, lineID = lineID, text = text, sender = sender })
      if On() and button then button.Update() end
    end
    return
  end
  local line = { time = time(), out = kind.out }
  if Readable(text) then
    line.text = text
  else
    -- (secret: kept only to be drawn; never tested, as that's an error)
    line.secret, line.hidden, line.hasHidden, line.lineID = true, text, true, lineID
  end
  AddSessionLine(raw, line)
  -- (a friend's character: in the friend's chat)
  local key = Canonical(raw)
  db.hiddenChats[key] = nil
  if not kind.out then heardAt[raw] = GetTime() end

  if not On() then return end
  local open = frame and frame:IsShown()
  if not kind.out and not (open and selected == key) then
    unread[key] = (unread[key] or 0) + 1
  end
  if not kind.out and not open and S().messengerAutoOpen then
    ns.SelectChat(key)
    unread[key] = nil
  end
  -- (Glass makes its window after this event: hidden at once)
  C_Timer.After(0, Watch)
  Render()
  if button then button.Update() end
end

----
-- Whispering someone from the game (the friends list, a name clicked in the
-- chat, "Whisper" in a menu): the messenger opens on them, a new chat if
-- there's none yet. Glass opens its window for characters (hidden then);
-- Battle.net friends it leaves to the game's chat box, which is closed.

local function CloseGameBox()
  local Util = _G.ChatFrameUtil
  local Active = (Util and Util.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
  local box = Active and Active()
  if not box then return end
  box:SetText("")
  local Deactivate = (Util and Util.DeactivateChat) or _G.ChatEdit_DeactivateChat
  if Deactivate then pcall(Deactivate, box) else box:ClearFocus() end
end

-- A chat with nobody to read yet: an entry in Glass' saved conversations,
-- as Glass makes them (Glass fills it in once something is said)
local function OpenNew(key, fields)
  if Glass.db and Glass.db.char then
    Glass.db.char.whisperConversations = Glass.db.char.whisperConversations or {}
    local list = Glass.db.char.whisperConversations
    if type(list[key]) ~= "table" then list[key] = { lines = {} } end
    for field, value in pairs(fields) do
      if list[key][field] == nil then list[key][field] = value end
    end
  end
  -- (after Glass opened its window: hidden, and the messenger takes the keys)
  C_Timer.After(0, function ()
    Watch()
    CloseGameBox()
    ns.SelectChat(key, true)
  end)
end

local function OnTell(name)
  if not On() or not Readable(name) or type(name) ~= "string" or name == "" then return end
  local target = WhisperTarget(name)
  local short = (_G.Ambiguate and _G.Ambiguate(target, "none")) or target
  OpenNew("w:"..target:lower(), { bn = false, target = target, short = short:match("^[^-]+") or short })
end

local function OnBNetTell(name)
  if not On() or name == nil or not Readable(name) then return end
  if not (C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return end
  local account
  for i = 1, (_G.BNGetNumFriends and _G.BNGetNumFriends() or 0) do
    local info = C_BattleNet.GetFriendAccountInfo(i)
    if info and Readable(info.accountName) and info.accountName == name then
      account = info
      break
    end
  end
  if not account then return end
  local tag = Tag(account.battleTag)
  if tag then
    OpenNew("bn:"..tag, { bn = true, tag = tag, short = tag:match("^[^#]+") })
    return
  end
  -- (no BattleTag: a character, whispered as one)
  local key, target = TaglessCharacter(account)
  if key then OpenNew(key, { bn = false, target = target, short = target:match("^[^-]+") }) end
end

local function HookTells()
  local Util = _G.ChatFrameUtil
  -- (both ways in: some menus call one, some the other; twice is harmless)
  if Util and Util.SendTell then hooksecurefunc(Util, "SendTell", OnTell) end
  if _G.ChatFrame_SendTell then hooksecurefunc("ChatFrame_SendTell", OnTell) end
  if Util and Util.SendBNetTell then hooksecurefunc(Util, "SendBNetTell", OnBNetTell) end
  if _G.ChatFrame_SendBNetTell then hooksecurefunc("ChatFrame_SendBNetTell", OnBNetTell) end
end

----
-- Settings

function ns.MessengerApply()
  if not db then return end
  groups = nil
  charsAt = -10
  if selected then selected = Canonical(selected) end
  if On() then
    -- Glass' whisper windows must be on: they keep whispers out of the chat
    local Whispers = Glass.GetModule and Glass:GetModule("Whispers", true)
    if Whispers and Whispers.GetMode then
      local mode = Whispers:GetMode()
      if mode ~= "separate" and mode ~= "one" and Whispers.SetMode then
        Whispers:SetMode("separate")
        print("|cffdfba69Glass Whisper Info|r:", L["Glass' whisper windows were turned on (Glass › Whispers), the messenger needs them."])
      end
    end
    if not button then CreateButton() end
    Watch()
    if frame then
      Paint()
      Layout()
      Render()
    end
  else
    if frame then frame:Hide() end
    HideGlassEnvelope()
    if button then button:Hide() end
  end
end

-- Called when WhisperInfo learned something about someone
function ns.OnInfoChanged(key)
  if not (frame and frame:IsShown() and selected) then return end
  if key == nil or ns.Key(Chat(selected).target) == key or Chat(selected).bn then RenderChat() end
end

----
-- Start

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function (self, event, ...)
  if event == "PLAYER_LOGIN" then
    db = ns.db
    if not db then return end
    db.hiddenChats = db.hiddenChats or {}
    db.bnetChars = db.bnetChars or {}
    -- (remembered with an empty BattleTag before: forgotten)
    for key, tag in pairs(db.bnetChars) do
      if not Tag(tag) then db.bnetChars[key] = nil end
    end
    for name in pairs(EVENTS) do self:RegisterEvent(name) end
    self:RegisterEvent("BN_FRIEND_INFO_CHANGED")
    HookTells()
    -- (Glass makes its envelope and restores its windows a few seconds in)
    C_Timer.After(1, ns.MessengerApply)
    C_Timer.After(4, ns.MessengerApply)
    C_Timer.NewTicker(1, function ()
      if On() then Watch() end
      if HasPending() then ResolvePending() end
    end)
    _G.SLASH_GLASSMESSENGER1 = "/chats"
    _G.SlashCmdList.GLASSMESSENGER = function ()
      if not On() then
        print("|cffdfba69Glass Whisper Info|r:", L["The messenger style is off: /gwi > Whisper window style."])
        return
      end
      Toggle()
    end
  elseif EVENTS[event] then
    OnWhisper(event, ...)
  else
    Render()
  end
end)
