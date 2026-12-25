----
-- Glass Forever - Whisper Info: the settings page
--
-- In the game's Options window (Options > AddOns), under Glass Forever as
-- "Whisper Info", with the game's own controls like Glass' pages. On top:
-- the plugin's logo, name and version. If Glass' page isn't there, the page
-- is on its own in the AddOns list.

local _, ns = ...
local L = ns.L
local Glass = _G.Glass
if not Glass then return end

local TITLE = "Whisper Info"
local LOGO = "Interface\\AddOns\\Glass_WhisperInfo\\Media\\logo"
local VERSION = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata)("Glass_WhisperInfo", "Version") or ""
if VERSION:find("@", 1, true) then VERSION = "dev" end -- (not packaged: run from the source)

local categoryID

local function S() return ns.db.settings end

----
-- Controls

-- The top of the page: logo, name, version and what the plugin does
local function LogoHeader(layout)
  -- (the searchable mixin too: the game's list asks every row ShouldShow)
  local Initializer = CreateFromMixins(
    _G.ScrollBoxFactoryInitializerMixin, _G.SettingsElementHierarchyMixin, _G.SettingsSearchableElementMixin
  )

  function Initializer:Init()
    _G.ScrollBoxFactoryInitializerMixin.Init(self, "SettingsListElementTemplate")
    self.data = { name = TITLE }
    self:AddSearchTags(TITLE)
  end

  -- (always shown, also if the game's mixins don't have it)
  function Initializer:ShouldShow() return true end

  function Initializer:GetExtent() return 86 end

  function Initializer:InitFrame(frame)
    frame:SetSize(600, 86)
    frame.Text:SetText("")
    if not frame.wiLogo then
      frame.wiLogo = frame:CreateTexture(nil, "ARTWORK")
      frame.wiLogo:SetSize(60, 60)
      frame.wiLogo:SetPoint("LEFT", 37, 0)
      frame.wiLogo:SetTexture(LOGO)
      frame.wiTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
      frame.wiTitle:SetPoint("TOPLEFT", frame.wiLogo, "TOPRIGHT", 14, -4)
      frame.wiSub = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      frame.wiSub:SetPoint("TOPLEFT", frame.wiTitle, "BOTTOMLEFT", 0, -4)
      frame.wiNote = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      frame.wiNote:SetPoint("TOPLEFT", frame.wiSub, "BOTTOMLEFT", 0, -6)
      frame.wiNote:SetPoint("RIGHT", frame, "RIGHT", -20, 0)
      frame.wiNote:SetJustifyH("LEFT")
    end
    frame.wiTitle:SetText("|cffdfba69Glass Forever|r – "..TITLE)
    frame.wiSub:SetText(L["Plugin for Glass · Version %s"]:format(VERSION))
    frame.wiNote:SetText(L["Class, level, guild and zone in the whisper window, plus buttons like WIM."])
    for _, region in ipairs({ frame.wiLogo, frame.wiTitle, frame.wiSub, frame.wiNote }) do region:Show() end
  end

  function Initializer:Resetter(frame)
    if frame.wiLogo then
      for _, region in ipairs({ frame.wiLogo, frame.wiTitle, frame.wiSub, frame.wiNote }) do region:Hide() end
    end
  end

  local initializer = CreateFromMixins(Initializer)
  initializer:Init()
  layout:AddInitializer(initializer)
end

local function Header(layout, text)
  if _G.CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(_G.CreateSettingsListSectionHeaderInitializer(text))
  end
end

-- A row with a label and a button (Glass' button, like on Glass' pages)
-- label: a function giving the label's text, when it changes (else name)
local countFrame
local function Button(layout, name, buttonText, onClick, tooltip, label)
  local Initializer = CreateFromMixins(
    _G.ScrollBoxFactoryInitializerMixin, _G.SettingsElementHierarchyMixin, _G.SettingsSearchableElementMixin
  )

  function Initializer:Init()
    _G.ScrollBoxFactoryInitializerMixin.Init(self, "SettingsListElementTemplate")
    self.data = { name = name, tooltip = tooltip }
    self:AddSearchTags(name, buttonText)
  end

  function Initializer:GetExtent() return 30 end

  function Initializer:InitFrame(frame)
    frame:SetSize(280, 30)
    frame.data = self.data
    frame.Text:SetFontObject("GameFontNormal")
    frame.Text:SetText(label and label() or name)
    frame.wiLabel = label
    frame.Text:SetPoint("LEFT", 37, 0)
    frame.Text:SetPoint("RIGHT", frame, "CENTER", -85, 0)
    if not frame.wiButton then
      local create = Glass.Components and Glass.Components.CreateButton
      if create then
        frame.wiButton = create(frame)
      else
        frame.wiButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        frame.wiButton:SetSize(140, 22)
      end
      frame.wiButton:SetPoint("LEFT", frame, "CENTER", -80, 0)
    end
    frame.wiButton:SetText(buttonText)
    frame.wiButton:SetScript("OnClick", function () onClick(frame) end)
    frame.wiButton:Show()
  end

  function Initializer:Resetter(frame)
    if frame.wiButton then frame.wiButton:Hide() end
  end

  local initializer = CreateFromMixins(Initializer)
  initializer:Init()
  layout:AddInitializer(initializer)
end

local function Setting(category, key, varType, name, default, get, set)
  return _G.Settings.RegisterProxySetting(category, "GLASSWI_"..key:upper(), varType, name, default, get, set)
end

local function Checkbox(category, key, name, tooltip)
  local Settings = _G.Settings
  local setting = Setting(category, key, Settings.VarType.Boolean, name, ns.DEFAULTS[key],
    function () return S()[key] end,
    function (value) S()[key] = value; ns.Apply() end)
  local create = Settings.CreateCheckbox or Settings.CreateCheckBox
  create(category, setting, tooltip)
end

local function ButtonCheckbox(category, def)
  local Settings = _G.Settings
  local setting = Setting(category, "button_"..def.id, Settings.VarType.Boolean, def.title, true,
    function () return S().buttons[def.id] ~= false end,
    function (value) S().buttons[def.id] = value; ns.Apply() end)
  local create = Settings.CreateCheckbox or Settings.CreateCheckBox
  create(category, setting, L["Show the button “%s” on the right side of the window"]:format(def.title))
end

-- zeroLabel: shown instead of 0 (e.g. "wie der Titel")
local function Slider(category, key, name, minValue, maxValue, step, tooltip, unit, zeroLabel)
  local Settings = _G.Settings
  local setting = Setting(category, key, Settings.VarType.Number, name, ns.DEFAULTS[key],
    function () return S()[key] end,
    function (value) S()[key] = math.floor(value + 0.5); ns.Apply() end)
  local options = Settings.CreateSliderOptions(minValue, maxValue, step)
  options:SetLabelFormatter(_G.MinimalSliderWithSteppersMixin.Label.Right, function (value)
    if zeroLabel and value < 0.5 then return zeroLabel end
    return math.floor(value + 0.5)..(unit or "")
  end)
  Settings.CreateSlider(category, setting, options, tooltip)
end

-- values: { { value, label }, ... }
local function Dropdown(category, key, name, values, tooltip)
  local Settings = _G.Settings
  local setting = Setting(category, key, Settings.VarType.String, name, ns.DEFAULTS[key],
    function () return S()[key] or ns.DEFAULTS[key] end,
    function (value) S()[key] = value; ns.Apply() end)
  local create = Settings.CreateDropdown or Settings.CreateDropDown
  create(category, setting, function ()
    local container = Settings.CreateControlTextContainer()
    for _, entry in ipairs(values) do container:Add(entry[1], entry[2]) end
    return container:GetData()
  end, tooltip)
end

-- The channel you type in when this chat window is open (ChatChannels.lua)
local function ChannelDropdown(category, window)
  local Settings = _G.Settings
  local setting = Setting(category, "channel_"..window.id, Settings.VarType.String, window.name, "NONE",
    function () return ns.GetWindowChannel(window.id) end,
    function (value) ns.SetWindowChannel(window.id, value) end)
  local create = Settings.CreateDropdown or Settings.CreateDropDown
  create(category, setting, function ()
    local container = Settings.CreateControlTextContainer()
    for _, entry in ipairs(ns.ChannelChoices(window.id)) do container:Add(entry[1], entry[2]) end
    return container:GetData()
  end, L["The channel you type in when the window “%s” is open. Unchanged: the channel stays as it is. Also by right-clicking the window's tab. Not changed in instances and in combat; set when you're out again."]:format(window.name))
end

_G.StaticPopupDialogs["GLASS_WHISPERINFO_CLEAR"] = {
  text = L["Glass Forever – Whisper Info:\nDelete all stored player info?"],
  button1 = _G.YES or "Ja",
  button2 = _G.NO or "Nein",
  OnAccept = function ()
    ns.ClearPlayers()
    if countFrame and countFrame.wiLabel then countFrame.Text:SetText(countFrame.wiLabel()) end
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}

----
-- The page

local function Fill(category, layout)
  LogoHeader(layout)

  Header(layout, L["Whisper window style"])
  Dropdown(category, "whisperStyle", L["Style"], {
    { "glass", L["Glass (windows)"] },
    { "messenger", L["Messenger (chat list)"] },
  }, L["Glass: Glass' own whisper windows. Messenger: one window like WhatsApp or iMessage, your chats on the left, the conversation on the right; the whisper button stays visible all the time (also /chats)."])
  Dropdown(category, "messengerTheme", L["Messenger colors"], {
    { "whatsapp", L["WhatsApp (green)"] },
    { "imessage", L["iMessage (blue)"] },
  }, L["The colors of the messenger window."])
  Slider(category, "messengerListWidth", L["Width of the chat list"], ns.LIST_MIN or 150, ns.LIST_MAX or 420, 5,
    L["How wide the list of chats on the left of the messenger is. Also by dragging the edge between list and chat."], " px")
  Slider(category, "messengerFontSize", L["Messenger font size"], 10, 20, 1,
    L["The size of the text in the messenger."], " px")
  Checkbox(category, "bnetMerge", L["Battle.net friends: one chat for all their characters"],
    L["Whispers with any character of a Battle.net friend go into that friend's one chat, and you write to them via Battle.net. Off: every character has a chat of its own."])
  Checkbox(category, "messengerAutoOpen", L["Open the messenger for a new whisper"],
    L["A new whisper opens the messenger on that chat. If it's open on another chat, that chat stays and the new one shows a count."])

  Header(layout, L["Main chat"])
  Dropdown(category, "chatOrder", L["Order of the messages"], {
    { "bottom", L["Newest at the bottom"] },
    { "top", L["Newest on top"] },
  }, L["Where new messages appear in Glass' chat tabs. Newest on top: a new message comes in at the top and pushes the older ones down; scroll down for older messages. Separate windows and the combat log stay as they are; the fade at the top is off then."])
  Checkbox(category, "rollWindow", L["Roll tab"],
    L["A chat tab “Roll” that shows the rolls: yours in gold, 1-99 marked as offspec; the other tabs leave them out. The first click opens the tab, a click while it's open rolls; its right-click menu has other ranges. Turning it on creates the tab, the interface reloads for that. Closing the tab turns it off."])

  Header(layout, L["Whisper windows"])
  Dropdown(category, "infoPlace", L["Show the info"], {
    { "line", L["On its own line under the name"] },
    { "title", L["In the title, after the name"] },
    { "off", L["Off"] },
  }, L["Where level, race, guild and zone are shown. In the title they need no line of their own, so the messages get more room; the tooltip over the title shows the details."])
  Checkbox(category, "icon", L["Class icon in front of the name"], L["The round class icon in the window's title"])
  Slider(category, "classIconSize", L["Class icon size"], 10, 32, 1,
    L["Size of the class icon in front of the name. The title bar gets taller when needed."], " px")
  Slider(category, "titleSize", L["Title font size"], 0, 24, 1,
    L["Size of the name in the title. All the way left: as in Glass' settings. The title bar gets taller when needed."],
    "", L["as Glass"])
  Checkbox(category, "classText", L["Class as text too"],
    L["The class as a word in the info as well. Without the class icon it's always shown as text."])
  Slider(category, "infoSize", L["Info font size"], 0, 24, 1,
    L["Size of the info. All the way left: as the title font in Glass' settings. In the title at most what fits."],
    "", L["as the title"])

  Header(layout, L["Buttons on the right side"])
  Slider(category, "buttonSize", L["Button size"], 16, 40, 1,
    L["Size of the buttons on the right side. If the window is too low for all of them in one column, a second column is added. The messages always move far enough left that the buttons cover nothing."], " px")
  for _, def in ipairs(ns.BUTTONS) do ButtonCheckbox(category, def) end

  Header(layout, L["Loading info"])
  Checkbox(category, "auto", L["Automatic /who for whispers"],
    L["Whoever whispers you (or whom you whisper) is looked up with /who by itself: with your next key press or click, as the game doesn't allow /who from addons without one. Not for guild members, and at most every 15 minutes per person."])
  Checkbox(category, "hideWho", L["Hide automatic /who lines in the chat"],
    L["Don't show the chat lines “[Name]: Level 60 …” of an automatic lookup. Your own /who stays visible."])

  if ns.ChatWindows then
    local windows = ns.ChatWindows()
    if #windows > 0 then
      Header(layout, L["Default channel per chat window"])
      for _, window in ipairs(windows) do ChannelDropdown(category, window) end
    end
  end

  Header(layout, L["Stored info"])
  Slider(category, "keepDays", L["Keep info"], 7, 365, 1,
    L["How long the plugin remembers level, guild etc. of people you whispered with (cleaned up at the next login)"], L[" days"])
  Button(layout, L["Stored players"], L["Delete all"], function (frame)
    countFrame = frame
    _G.StaticPopup_Show("GLASS_WHISPERINFO_CLEAR")
  end, L["Deletes all stored info about players"],
  function () return L["Stored players: %d"]:format(ns.CountPlayers()) end)
end

local function Build()
  if categoryID then return end
  local Settings = _G.Settings
  if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then return end

  -- Under Glass Forever, if its page is there
  local config = Glass.GetModule and Glass:GetModule("Config", true)
  local parent = config and config.categoryID and Settings.GetCategory and Settings.GetCategory(config.categoryID)
  local category, layout
  if parent and Settings.RegisterVerticalLayoutSubcategory then
    category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, TITLE)
  else
    category, layout = Settings.RegisterVerticalLayoutCategory("Glass Forever – "..TITLE)
  end
  local ok, problem = pcall(Fill, category, layout)
  if not ok then
    print("|cffdfba69Glass Whisper Info|r:", L["The settings page couldn't be created:"], problem)
    return
  end
  if not parent then Settings.RegisterAddOnCategory(category) end
  categoryID = category:GetID()
end

-- (after Glass made its page: at login)
function ns.BuildSettings()
  if _G.IsLoggedIn and _G.IsLoggedIn() then
    Build()
  else
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_LOGIN")
    frame:SetScript("OnEvent", function (self)
      self:UnregisterAllEvents()
      C_Timer.After(0, Build)
    end)
  end
end

-- /gwi: the page (not in combat: the game doesn't allow it)
function ns.OpenSettings()
  local Settings = _G.Settings
  if not categoryID or not (Settings and Settings.OpenToCategory) or _G.InCombatLockdown() then return false end
  return pcall(Settings.OpenToCategory, categoryID)
end
