----
-- Glass Forever - Whisper Info: the roll tab
--
-- Settings: Main chat > Roll tab (on or off). A chat tab "Roll" in Glass'
-- main window that shows the rolls: yours (in gold) and everyone
-- else's, as the game reports them (CHAT_MSG_SYSTEM, "X rolls 57 (1-100)");
-- a roll of 1-99 is marked as offspec. While the tab is there, the rolls are
-- left out of the other tabs (General...).
--
-- The first click on the tab opens it, a click while it's open rolls (1-100,
-- or the range chosen in its right-click menu, which also rolls other ranges
-- once: 1-99 for offspec, 1-20, 1-6...).
--
-- The tab is a chat window of the game's with no chat types of its own: the
-- game puts nothing in it, the plugin adds the roll lines. Glass shows it
-- like its other tabs and keeps its history. The other tabs leave the rolls
-- out the way Glass leaves whispers out: Glass' frame doesn't show the line
-- (the game's own chat code isn't touched). Separate windows are the game's
-- own and still show them.
--
-- A chat window made by an addon only becomes a regular game window after a
-- reload (until then the game's chat code could run into errors, see Glass'
-- DefaultTabs). Addons can't reload, so turning the tab on asks first, with
-- a secure button that creates the tab and runs /reload in the same click,
-- as Glass does for its default tabs. Closing the tab turns the setting off.

local _, ns = ...
local L = ns.L
local Glass = _G.Glass
if not Glass then return end

local GOLD = { 1, 0.82, 0 }
local OFFSPEC_COLOR = "|cff9d9d9d"
local COOLDOWN = 0.8  -- seconds between two rolls (a double click rolled twice)
local CHOICES = { 100, 99, 20, 10, 6, 2 } -- (99: offspec)

local cdb       -- GlassWhisperInfoCharDB: rollWindow = the tab's name
local wanted    -- the setting as last seen (turned on now: ask)
local dialog
local pattern   -- the game's roll message, as a Lua pattern
local ready     -- the game has loaded the chat windows (a while after login)
local lastRoll = 0

local function S() return ns.db and ns.db.settings end

local function Readable(value)
  return value ~= nil and not (_G.issecretvalue and _G.issecretvalue(value))
end

----
-- Finding the tab

local function WindowName()
  return cdb and cdb.rollWindow or L["Roll"]
end

local function RollFrame()
  local name = WindowName()
  for i = 3, (_G.NUM_CHAT_WINDOWS or 10) do
    local frame = _G["ChatFrame"..i]
    if frame and (frame.isDocked or frame:IsShown()) then
      local frameName = frame.name
      if not Readable(frameName) or not frameName then
        frameName = _G.GetChatWindowInfo(i)
      end
      if Readable(frameName) and frameName == name then return frame end
    end
  end
  return nil
end

local function SelectedWindow()
  local dock = _G.GENERAL_CHAT_DOCK
  if dock and _G.FCFDock_GetSelectedWindow then return _G.FCFDock_GetSelectedWindow(dock) end
  return nil
end

----
-- Rolling

local function Max()
  local settings = S()
  return math.max(2, math.floor(settings and settings.rollMax or 100))
end

local function Roll(high)
  local now = GetTime()
  if now - lastRoll < COOLDOWN then return end
  lastRoll = now
  high = high or Max()
  if _G.RandomRoll then
    _G.RandomRoll(1, high)
  elseif _G.C_RandomRoll and _G.C_RandomRoll.RandomRoll then
    _G.C_RandomRoll.RandomRoll(1, high)
  elseif _G.SlashCmdList and _G.SlashCmdList.RANDOM then
    _G.SlashCmdList.RANDOM("1 "..high)
  end
end

-- The choices, in a menu (root): roll once, or set what a click rolls
local function FillMenu(root)
  root:CreateTitle(L["Roll"])
  for _, high in ipairs(CHOICES) do
    root:CreateButton(L["Roll 1-%d"]:format(high), function () Roll(high) end)
  end
  root:CreateDivider()
  root:CreateTitle(L["Click rolls"])
  for _, high in ipairs(CHOICES) do
    root:CreateRadio(L["1-%d"]:format(high), function () return Max() == high end, function ()
      S().rollMax = high
    end)
  end
end

----
-- Creating it (with a reload)

local function Create()
  if _G.InCombatLockdown() or not _G.FCF_OpenNewWindow or RollFrame() then return end
  local name = L["Roll"]
  -- (no chat types: only the roll lines the plugin adds)
  local ok, frame = pcall(_G.FCF_OpenNewWindow, name, true)
  if not ok or not frame then return end
  cdb.rollWindow = name
  local History = Glass.GetModule and Glass:GetModule("History", true)
  if History and History.Forget then pcall(History.Forget, History, frame) end
  if frame.RemoveAllMessageGroups then
    pcall(frame.RemoveAllMessageGroups, frame)
  elseif _G.ChatFrame_RemoveAllMessageGroups then
    pcall(_G.ChatFrame_RemoveAllMessageGroups, frame)
  end
end

local function Dialog()
  if dialog then return dialog end
  dialog = CreateFrame("Frame", "GlassWhisperInfoRollDialog", UIParent, "DefaultPanelFlatTemplate")
  dialog:SetFrameStrata("DIALOG")
  dialog:SetToplevel(true)
  dialog:SetClampedToScreen(true)
  dialog:SetSize(380, 150)
  dialog:SetPoint("TOP", 0, -120)
  if dialog.SetTitle then dialog:SetTitle("Glass Forever – Whisper Info") end

  local bg = dialog:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", 7, -3)
  bg:SetPoint("BOTTOMRIGHT", -3, 3)
  bg:SetColorTexture(0.08, 0.08, 0.08, 1)

  local text = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  text:SetJustifyV("TOP")
  text:SetJustifyH("LEFT")
  text:SetPoint("TOPLEFT", 18, -34)
  text:SetPoint("BOTTOMRIGHT", -18, 48)
  text:SetText(L["Create the tab “%s” for the rolls?\n\nThe interface reloads to finish."]:format(L["Roll"]))

  local create = Glass.Components and Glass.Components.CreateButton
  local yes = create and create(dialog, "SecureActionButtonTemplate")
    or CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate, SecureActionButtonTemplate")
  if not create then yes:SetSize(120, 22) end
  yes:SetText(L["Create tab"])
  yes:SetPoint("BOTTOMRIGHT", -14, 14)
  yes:SetAttribute("type", "macro")
  yes:SetAttribute("macrotext", "/reload")
  yes:RegisterForClicks("AnyUp", "AnyDown")
  local created = false
  yes:SetScript("PreClick", function ()
    -- (a click comes as a press and a release: created once)
    if created or _G.InCombatLockdown() then return end
    created = true
    Create()
  end)

  local no = create and create(dialog) or CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
  if not create then no:SetSize(120, 22) end
  no:SetText(_G.CANCEL or "Cancel")
  no:SetPoint("RIGHT", yes, "LEFT", -8, 0)
  no:SetScript("OnClick", function ()
    dialog:Hide()
    S().rollWindow = false
    wanted = false
  end)
  return dialog
end

----
-- The roll lines

-- The game's roll message (RANDOM_ROLL_RESULT: name, roll, low, high) as a
-- Lua pattern, and for each capture which of those it is: some clients
-- number them ("%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)"), maybe in
-- another order
local order = {}

local function Escape(text)
  return (text:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"))
end

local function Pattern()
  if pattern ~= nil then return pattern end
  local format = _G.RANDOM_ROLL_RESULT
  if type(format) ~= "string" then pattern = false return false end
  local parts, pos, count = { "^" }, 1, 0
  while true do
    local first, last, number, kind = format:find("%%(%d*)%$?([sd])", pos)
    if not first then break end
    table.insert(parts, Escape(format:sub(pos, first - 1)))
    count = count + 1
    order[count] = tonumber(number) or count
    table.insert(parts, kind == "s" and "(.+)" or "(%d+)")
    pos = last + 1
  end
  table.insert(parts, Escape(format:sub(pos)))
  table.insert(parts, "$")
  pattern = count == 4 and table.concat(parts) or false
  return pattern
end

-- A roll line: who, low, high (nil: not a roll)
local function Parse(text)
  if not Readable(text) or type(text) ~= "string" then return nil end
  local match = Pattern()
  if not match then return nil end
  local captures = { text:match(match) }
  if not captures[1] then return nil end
  local values = {}
  for i, value in ipairs(captures) do values[order[i]] = value end
  return values[1], values[3], values[4]
end

local function OnSystemMessage(text)
  local frame = S() and S().rollWindow and RollFrame()
  if not frame then return end
  local who, low, high = Parse(text)
  if not who then return end
  local me = UnitName("player")
  local mine = who == me or who:match("^([^%-]+)") == me
  local line = text
  if tonumber(low) == 1 and tonumber(high) == 99 then
    line = line.." "..OFFSPEC_COLOR..L["(offspec)"].."|r"
  end
  local color = _G.ChatTypeInfo and _G.ChatTypeInfo.SYSTEM
  if mine then
    frame:AddMessage(line, GOLD[1], GOLD[2], GOLD[3])
  else
    frame:AddMessage(line, color and color.r or 1, color and color.g or 1, color and color.b or 0)
  end
end

----
-- The tab: a click while it's open rolls; its menu has the ranges

local function HookTab(frame)
  local tab = _G[frame:GetName().."Tab"]
  if not tab or tab.wiRollHooked then return end
  tab.wiRollHooked = true
  local wasOpen = false
  tab:HookScript("OnMouseDown", function (_, mouse)
    wasOpen = mouse == "LeftButton" and RollFrame() == frame and SelectedWindow() == frame
  end)
  tab:HookScript("OnClick", function (_, mouse)
    if mouse == "LeftButton" and wasOpen and S().rollWindow and RollFrame() == frame then
      Roll()
    end
    wasOpen = false
  end)
end

local function ExtendTabMenu()
  local Menu = _G.Menu
  if not (Menu and Menu.ModifyMenu) then return end
  pcall(Menu.ModifyMenu, "MENU_FCF_TAB", function (owner, root)
    local id = owner and owner.GetID and owner:GetID()
    local frame = id and _G["ChatFrame"..id]
    if not frame or not root or not root.CreateButton then return end
    if not (S() and S().rollWindow) or RollFrame() ~= frame then return end
    root:CreateDivider()
    FillMenu(root:CreateButton(L["Roll"]))
  end)
end

----
-- The rolls left out of the other tabs: Glass' frame of each tab (as for
-- whispers, see the file's top)

local function HidesRoll(smf, text)
  if not (S() and S().rollWindow) then return false end
  local frame = RollFrame()
  if not frame or smf.chatFrame == frame then return false end
  return Parse(text) ~= nil
end

local function PatchFrame(smf)
  if smf.wiRollPatched or not smf.AddMessage then return end
  smf.wiRollPatched = true
  local glass = smf.AddMessage
  smf.AddMessage = function (self, chatFrame, text, ...)
    if HidesRoll(self, text) then return end
    return glass(self, chatFrame, text, ...)
  end
end

local function PatchFrames()
  local UIManager = Glass.GetModule and Glass:GetModule("UIManager", true)
  local state = UIManager and UIManager.state
  if not state then return end
  for _, smf in ipairs(state.frames or {}) do PatchFrame(smf) end
  for _, smf in pairs(state.temporaryFrames or {}) do PatchFrame(smf) end
  local pool = UIManager.slidingMessageFramePool
  if pool and not pool.wiRollHooked then
    pool.wiRollHooked = true
    -- (a new tab, a temporary window: once Glass set it up)
    hooksecurefunc(pool, "Acquire", function () C_Timer.After(0, PatchFrames) end)
  end
end

----
-- After a change in the settings

function ns.RollWindowApply()
  local settings = S()
  if not settings or not cdb or not ready then return end
  local on = settings.rollWindow and true or false
  local frame = RollFrame()
  if on and frame then HookTab(frame) end
  if on == wanted then return end
  local before = wanted
  wanted = on
  if on and not frame then
    if before == nil then
      -- (at login, the tab gone: closed while the plugin wasn't looking)
      settings.rollWindow = false
      wanted = false
    elseif not _G.InCombatLockdown() then
      Dialog():Show()
    end
  elseif not on then
    if dialog then dialog:Hide() end
    if frame and before ~= nil and _G.FCF_Close and not _G.InCombatLockdown() then
      pcall(_G.FCF_Close, frame)
    end
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function (self, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= "Glass_WhisperInfo" then return end
    self:UnregisterEvent("ADDON_LOADED")
    _G.GlassWhisperInfoCharDB = _G.GlassWhisperInfoCharDB or {}
    cdb = _G.GlassWhisperInfoCharDB
  elseif event == "PLAYER_LOGIN" then
    self:UnregisterEvent("PLAYER_LOGIN")
    self:RegisterEvent("CHAT_MSG_SYSTEM")
    ExtendTabMenu()
    C_Timer.After(0, PatchFrames)
    -- Closing the tab turns it off
    if _G.FCF_Close then
      hooksecurefunc("FCF_Close", function (frame)
        local name = frame and frame.name
        if wanted and Readable(name) and name == WindowName() then
          S().rollWindow = false
          wanted = false
        end
      end)
    end
    -- (once the game has loaded the chat windows: as Glass' DefaultTabs)
    C_Timer.After(3, function ()
      ready = true
      PatchFrames()
      ns.RollWindowApply()
    end)
  elseif event == "CHAT_MSG_SYSTEM" then
    OnSystemMessage(...)
  end
end)
