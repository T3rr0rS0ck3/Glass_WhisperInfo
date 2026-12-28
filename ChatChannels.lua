----
-- Glass Forever - Whisper Info: a default channel per chat window
--
-- Every chat window (tab) can get a channel of its own: switch to the
-- "Guild" tab and what you type goes to the guild, switch to "Chat" and it
-- goes to /1 or to Say. Every window also remembers the channel you last
-- typed in there (this session): type /1 in "Chat", switch to "Guild" and
-- back, and "Chat" is on /1 again. A window set to "unchanged" starts with
-- whatever channel was on, and from then on keeps its own as well.
--
-- Chosen in the settings page or by right-clicking a tab. Saved per
-- character, as the game keeps the chat windows per character.
--
-- The channel is set on the chat box (its chatType / stickyType). A value
-- an addon puts there counts as the addon's ("tainted"), and in instances,
-- where the game guards chat with secret values and a messaging lockdown,
-- that can make the game's chat code fail. So the channel is only set
-- outside instances, out of combat and without a lockdown; inside one the
-- box is left alone and the window's channel is set when you're out again.

local _, ns = ...
local L = ns.L
local Glass = _G.Glass
if not Glass then return end

local NONE = "NONE"
local CHANNEL = "CHANNEL:"

local cdb      -- GlassWhisperInfoCharDB: channels[window id] = "GUILD" / "CHANNEL:Name"
local pending  -- a window whose channel couldn't be set yet (instance, combat, not in a group...)
local lastUsed = {} -- window id -> the channel last typed in there (this session)
local current  -- the window that's open
local arrived  -- the box's channel when it opened (changed since: typed in another one)

local function Text(value)
  if value == nil or (_G.issecretvalue and _G.issecretvalue(value)) then return nil end
  if type(value) ~= "string" or value == "" then return nil end
  return value
end

-- The game's own (localized) names for the chat types
local TYPES = {
  { "SAY", _G.CHAT_MSG_SAY or L["Say"] },
  { "YELL", _G.CHAT_MSG_YELL or L["Yell"] },
  { "GUILD", _G.CHAT_MSG_GUILD or L["Guild"] },
  { "OFFICER", _G.CHAT_MSG_OFFICER or L["Officer"] },
  { "PARTY", _G.CHAT_MSG_PARTY or L["Party"] },
  { "RAID", _G.CHAT_MSG_RAID or L["Raid"] },
  { "INSTANCE_CHAT", _G.INSTANCE_CHAT or L["Instance"] },
}

----
-- Channels (/1, /2, ...): by name, the number can differ per character

-- id, name of every channel you're in
local function JoinedChannels()
  local list = {}
  if not _G.GetChannelList then return list end
  local data = { _G.GetChannelList() }
  for i = 1, #data, 3 do
    local id, name, disabled = data[i], Text(data[i + 1]), data[i + 2]
    if type(id) == "number" and name and not disabled then table.insert(list, { id, name }) end
  end
  return list
end

local function ChannelNumber(name)
  for _, channel in ipairs(JoinedChannels()) do
    if channel[2] == name then return channel[1] end
  end
  return nil
end

----
-- The chat windows

local function IsCombatLog(frame)
  if _G.IsCombatLog then
    local ok, yes = pcall(_G.IsCombatLog, frame)
    if ok and yes then return true end
  end
  return frame == _G.COMBATLOG
end

local function Usable(frame)
  return frame and not frame.isTemporary and not IsCombatLog(frame) and frame.GetID ~= nil
end

local function SelectedWindow()
  local dock = _G.GENERAL_CHAT_DOCK
  if dock and _G.FCFDock_GetSelectedWindow then return _G.FCFDock_GetSelectedWindow(dock) end
  return nil
end

----
-- Setting the channel

local function Unsafe()
  if _G.InCombatLockdown() then return true end
  if _G.IsInInstance and _G.IsInInstance() then return true end
  local C_ChatInfo = _G.C_ChatInfo
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
    local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
    if ok and locked then return true end
  end
  return false
end

-- "GUILD" -> "GUILD"; "CHANNEL:Handel" -> "CHANNEL", 2. nil: a channel you
-- aren't in (no number for it yet). Party and raid are set also when you
-- aren't in a group; the game itself turns them into Say then, and the
-- window is put on party again when you join one.
local function Resolve(value)
  if value:sub(1, #CHANNEL) == CHANNEL then
    local number = ChannelNumber(value:sub(#CHANNEL + 1))
    if number then return "CHANNEL", number end
    return nil
  end
  local IsInGroup, IsInRaid = _G.IsInGroup, _G.IsInRaid
  local home = _G.LE_PARTY_CATEGORY_HOME
  local instance = _G.LE_PARTY_CATEGORY_INSTANCE
  if value == "GUILD" or value == "OFFICER" then
    return value
  elseif value == "RAID" then
    if not IsInRaid(home) and IsInGroup(home) then return "PARTY" end
    return "RAID"
  elseif value == "INSTANCE_CHAT" then
    if not (instance and IsInGroup(instance)) and IsInGroup(home) then return "PARTY" end
    return "INSTANCE_CHAT"
  end
  return value -- SAY, YELL
end

local function UpdateHeader(box)
  if box.UpdateHeader then
    pcall(box.UpdateHeader, box)
  else
    local update = (_G.ChatFrameUtil and _G.ChatFrameUtil.UpdateHeader) or _G.ChatEdit_UpdateHeader
    if update then pcall(update, box) end
  end
end

local expected -- party / raid / instance set for the open window (see KeepGroupChannel)

local function Apply(frame)
  pending = nil
  expected = nil
  if not cdb or not Usable(frame) then return end
  local value = lastUsed[frame:GetID()] or cdb.channels[frame:GetID()]
  if not value or value == NONE then return end
  if Unsafe() then pending = frame; return end
  local chatType, target = Resolve(value)
  if not chatType then pending = frame; return end
  if chatType == "PARTY" or chatType == "RAID" or chatType == "INSTANCE_CHAT" then expected = chatType end

  local boxes = {}
  for _, box in ipairs({ frame.editBox, _G.ChatFrame1EditBox }) do
    if box and box.SetAttribute and not boxes[box] then
      boxes[box] = true
      box:SetAttribute("chatType", chatType)
      box:SetAttribute("stickyType", chatType)
      if chatType == "CHANNEL" then box:SetAttribute("channelTarget", target) end
      -- (open right now: its header shows the new channel)
      if box:HasFocus() then UpdateHeader(box) end
    end
  end
end

-- The channel the box is on, as a value ("GUILD", "CHANNEL:Handel"); nil for
-- whispers and what can't be read
local GROUP = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local KNOWN = { SAY = true, YELL = true, GUILD = true, OFFICER = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local function BoxChannel()
  local box = _G.ChatFrame1EditBox
  if not (box and box.GetAttribute) then return nil end
  local chatType = Text(box:GetAttribute("stickyType"))
  if not chatType then return nil end
  if KNOWN[chatType] then return chatType end
  if chatType == "CHANNEL" then
    local target = box:GetAttribute("channelTarget")
    if _G.issecretvalue and _G.issecretvalue(target) then return nil end
    target = tonumber(target)
    for _, channel in ipairs(JoinedChannels()) do
      if channel[1] == target then return CHANNEL..channel[2] end
    end
  end
  return nil
end

-- Another window opens: the one you leave keeps the channel you used in it
local function Select(frame)
  if not Usable(frame) then return end
  -- (only a channel you changed to there: not one that was merely left on)
  if current and current ~= frame and Usable(current) then
    local now = BoxChannel()
    -- (Say after party / raid without a group: the game's doing, not yours)
    local fallback = now == "SAY" and GROUP[arrived] and not _G.IsInGroup()
    if now and now ~= arrived and not fallback then lastUsed[current:GetID()] = now end
  end
  current = frame
  Apply(frame)
  arrived = BoxChannel()
end

----
-- Later changes (group, combat, instance): never while you type, and never
-- over a channel you changed to yourself

local groupState -- "none" / "party" / "raid" / "instance": the last one seen
local deferred   -- a later change waiting for the box to close

local function GroupState()
  local IsInGroup, IsInRaid = _G.IsInGroup, _G.IsInRaid
  local instance = _G.LE_PARTY_CATEGORY_INSTANCE
  if instance and IsInGroup(instance) then return "instance" end
  if IsInRaid(_G.LE_PARTY_CATEGORY_HOME) then return "raid" end
  if IsInGroup(_G.LE_PARTY_CATEGORY_HOME) then return "party" end
  return "none"
end

local function BoxOpen()
  local box = _G.ChatFrame1EditBox
  return box and box.HasFocus and box:HasFocus()
end

-- Typed /ra, /g, /1... since the window opened (wasGrouped: in a group
-- before; without one, Say after party / raid is the game's doing)
local function UserChanged(wasGrouped)
  local now = BoxChannel()
  if not now or now == arrived then return false end
  if now == "SAY" and GROUP[arrived] and not wasGrouped then return false end
  return true
end

-- Puts the window's channel on again, unless you changed it there
local function Reapply(frame, wasGrouped)
  if BoxOpen() then deferred = { frame = frame, wasGrouped = wasGrouped }; return end
  deferred = nil
  if frame ~= SelectedWindow() and frame ~= current then return end
  if UserChanged(wasGrouped) then pending = nil; return end
  Apply(frame)
  arrived = BoxChannel()
end

-- Tried again when what was missing may be there now
local function Retry()
  if pending and pending == SelectedWindow() then Reapply(pending, groupState ~= "none") end
end

-- Without a group the game turns party / raid into Say when the box opens
-- (typed /p stays, as it's typed into the open box). So a party window gets
-- its channel again right after the box opened. Only without a group: in
-- one, the game leaves party alone, and Say there is what you chose.
local function InGroupFor(chatType)
  if chatType == "RAID" then return _G.IsInRaid(_G.LE_PARTY_CATEGORY_HOME) end
  if chatType == "INSTANCE_CHAT" then return _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) end
  return _G.IsInGroup(_G.LE_PARTY_CATEGORY_HOME)
end

local function KeepGroupChannel(box)
  -- (after the game's own code for opening the box)
  C_Timer.After(0, function ()
    if not expected or not box:HasFocus() or Unsafe() or InGroupFor(expected) then return end
    if box:GetAttribute("chatType") ~= "SAY" then return end
    box:SetAttribute("chatType", expected)
    UpdateHeader(box)
  end)
end

-- The box closed (sent or left): what waited for it is done now
local function BoxClosed()
  if not deferred then return end
  -- (after the game's own code for sending and closing)
  C_Timer.After(0, function ()
    local waiting = deferred
    if waiting and not BoxOpen() then Reapply(waiting.frame, waiting.wasGrouped) end
  end)
end

local function WatchBoxes()
  for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
    local box = _G["ChatFrame"..i.."EditBox"]
    if box and not box.gwiChannelHooked then
      box.gwiChannelHooked = true
      -- (the game's own HookScript: Glass mixes AceHook's into the box)
      local HookScript = getmetatable(box).__index.HookScript
      HookScript(box, "OnEditFocusGained", KeepGroupChannel)
      HookScript(box, "OnEditFocusLost", BoxClosed)
    end
  end
end

-- A group joined, left or turned into a raid: a party / raid window gets
-- its channel again. Not when someone merely joins or leaves (in a raid
-- that's all the time), and not over a channel you typed yourself.
local function GroupChanged()
  local before = groupState
  groupState = GroupState()
  if before == groupState then return end
  local wasGrouped = before ~= nil and before ~= "none"
  if not (current and cdb) or current ~= SelectedWindow() then return Retry() end
  local id = current:GetID()
  local value = lastUsed[id] or cdb.channels[id]
  if value and GROUP[value] then
    Reapply(current, wasGrouped)
  else
    Retry()
  end
end

----
-- For the settings page (Options.lua) and the tab's menu

-- The chat windows that can get a channel: { id, name }
function ns.ChatWindows()
  local list = {}
  for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
    local frame = _G["ChatFrame"..i]
    local name, _, _, _, _, _, shown, _, docked = _G.GetChatWindowInfo(i)
    name = Text(name)
    if name and (shown or docked) and Usable(frame) then
      table.insert(list, { id = i, name = name })
    end
  end
  return list
end

function ns.GetWindowChannel(id)
  return cdb and cdb.channels[id] or NONE
end

function ns.SetWindowChannel(id, value)
  if not cdb then return end
  cdb.channels[id] = (value and value ~= NONE) and value or nil
  -- (a new default: it counts, not what was typed there before)
  lastUsed[id] = nil
  local frame = _G["ChatFrame"..id]
  if frame and (frame == SelectedWindow() or (not frame.isDocked and frame:IsShown())) then Apply(frame) end
end

-- The choices: { value, label }; channels you're in, plus the window's own
-- if you aren't in it right now
function ns.ChannelChoices(id)
  local list = { { NONE, L["Unchanged"] } }
  for _, entry in ipairs(TYPES) do table.insert(list, entry) end
  local current = ns.GetWindowChannel(id)
  local found = false
  for _, channel in ipairs(JoinedChannels()) do
    local value = CHANNEL..channel[2]
    if value == current then found = true end
    table.insert(list, { value, channel[1]..". "..channel[2] })
  end
  if not found and current:sub(1, #CHANNEL) == CHANNEL then
    table.insert(list, { current, L["%s (not joined)"]:format(current:sub(#CHANNEL + 1)) })
  end
  return list
end

-- Right-click on a tab: "Default channel" with the choices
local function ExtendTabMenu()
  local Menu = _G.Menu
  if not (Menu and Menu.ModifyMenu) then return end
  pcall(Menu.ModifyMenu, "MENU_FCF_TAB", function (owner, root)
    local id = owner and owner.GetID and owner:GetID()
    local frame = id and _G["ChatFrame"..id]
    if not Usable(frame) or not root or not root.CreateButton then return end
    root:CreateDivider()
    local sub = root:CreateButton(L["Default channel"])
    for _, entry in ipairs(ns.ChannelChoices(id)) do
      local value = entry[1]
      sub:CreateRadio(entry[2],
        function () return ns.GetWindowChannel(id) == value end,
        function () ns.SetWindowChannel(id, value) end)
    end
  end)
end

----
-- Start

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function (self, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= "Glass_WhisperInfo" then return end
    self:UnregisterEvent("ADDON_LOADED")
    _G.GlassWhisperInfoCharDB = _G.GlassWhisperInfoCharDB or {}
    cdb = _G.GlassWhisperInfoCharDB
    cdb.channels = cdb.channels or {}

    -- Switching tabs: docked ones through the dock, the others by their tab
    if _G.FCFDock_SelectWindow then
      hooksecurefunc("FCFDock_SelectWindow", function (dock, frame)
        if dock == _G.GENERAL_CHAT_DOCK then Select(frame) end
      end)
    end
    if _G.FCF_Tab_OnClick then
      hooksecurefunc("FCF_Tab_OnClick", function (tab, button)
        if button ~= "LeftButton" or not tab or not tab.GetID then return end
        local frame = _G["ChatFrame"..tab:GetID()]
        if frame and not frame.isDocked then Select(frame) end
      end)
    end
    ExtendTabMenu()
    WatchBoxes()
    for _, name in ipairs({
      "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE",
      "CHANNEL_UI_UPDATE", "ZONE_CHANGED_NEW_AREA",
    }) do
      pcall(self.RegisterEvent, self, name)
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- (at login the tab that's open; after an instance, the one that waited)
    C_Timer.After(1, function ()
      if not groupState then groupState = GroupState() end
      if pending then Retry() elseif not current then Select(SelectedWindow()) end
    end)
  elseif event == "GROUP_ROSTER_UPDATE" then
    GroupChanged()
  else
    Retry()
  end
end)
