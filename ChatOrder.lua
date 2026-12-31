----
-- Glass Forever - Whisper Info: the order of the messages in the main chat
--
-- Settings: Main chat > Order of the messages. "Newest at the bottom" is
-- Glass as it is. "Newest on top": the newest message is at the top of the
-- chat, older ones go down below it; a new one slides in from the top and
-- pushes the others down, and scrolling down goes back in time.
--
-- Glass draws the docked chat tabs itself (SlidingMessageFrame): each tab is
-- a scroll frame whose scroll child (the slider) holds the messages, stacked
-- from the slider's bottom upward, each anchored on top of the one below it.
-- With the newest on top the stack is the same, only in the other order: the
-- oldest message sits on the slider's bottom and the newest on top of the
-- chain. The slider keeps Glass' size (the chat's height plus Glass'
-- overflow, plus all messages), so the newest message's top is always at
-- that same height from the slider's top: scrolled to it, it's at the top of
-- the chat.
--
-- For that the plugin takes over five methods of each of Glass' chat frames
-- (Update, ScrollMessages, SnapToBottom, FadeTop, ShowHiddenMessages); with
-- "Newest at the bottom" they're Glass' own. "Glass' state.scrollAtBottom"
-- means "at the newest message" here, so the overlay, the "new messages"
-- alert and the keys (Chat Bottom: to the newest) work as in Glass.
--
-- Separate windows (moved out of the dock) are the game's own chat windows
-- and stay as they are, as does the combat log.

local _, ns = ...
local Glass = _G.Glass
if not Glass then return end

local HISTORY_LIMIT = 128 -- as Glass: messages kept in each tab
local SNAP_TIME = 0.3     -- as Glass: back to the newest message

local function S() return ns.db and ns.db.settings end

local function NewestOnTop()
  local settings = S()
  return settings and settings.chatOrder == "top"
end

local function Easing() return Glass.Libs and Glass.Libs.LibEasing end

local function Profile() return Glass.db and Glass.db.profile or {} end

-- Where the newest message's top is, from the slider's top: scrolled there
-- it's at the top of the chat
local function TopScroll(smf)
  return smf.config.height + smf.config.overflowHeight
end

-- The slider's height as set (the game answers with the old one until it
-- has laid it out, and can answer with a secret value)
local function SliderHeight(smf)
  return smf.glassSliderHeight or smf.slider:GetHeight()
end

local function Scroll(smf)
  return smf.glassScroll or TopScroll(smf)
end

local function StopSlide(smf)
  local easing = Easing()
  if smf.state.prevEasingHandle ~= nil and easing then
    easing:StopEasing(smf.state.prevEasingHandle)
  end
  smf.state.prevEasingHandle = nil
end

local function Slide(smf, from, to, duration, done)
  local easing = Easing()
  StopSlide(smf)
  if not easing or not duration or duration <= 0 then
    smf:SetVerticalScroll(to)
    if done then done() end
    return
  end
  smf.state.prevEasingHandle = easing:Ease(
    function (value) smf:SetVerticalScroll(value) end,
    from, to, duration, easing.OutCubic,
    function ()
      smf.state.prevEasingHandle = nil
      if done then done() end
    end
  )
end

-- (Glass' chat used to be a ScrollFrame; now it's a plain frame that Glass
-- scrolls itself, with nothing to lay out)
local function UpdateRect(smf)
  if smf.UpdateScrollChildRect then smf:UpdateScrollChildRect() end
end

local function ShowAll(smf)
  for _, message in ipairs(smf.state.messages) do message:Show() end
end

local function AtNewest(smf)
  smf.state.scrollAtBottom = true
  smf.state.unreadMessages = false
  if smf.overlay then
    smf.overlay:Hide()
    smf.overlay:HideNewMessageAlert()
  end
end

-- Puts each message on the one below it: the newest at the bottom (Glass)
-- or the oldest at the bottom (newest on top)
local function Anchor(smf, top)
  local messages = smf.state.messages
  local count = #messages
  local below
  for n = 1, count do
    local message = top and messages[n] or messages[count + 1 - n]
    message:ClearAllPoints()
    if below then
      local anchor, x, y = below:TopAnchor()
      message:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
    else
      message:SetPoint("BOTTOMLEFT")
    end
    below = message
  end
  smf.state.head = messages[count]
  smf.state.tail = messages[1]
end

-- All messages laid out again in the chosen order, scrolled to the newest
local function Relayout(smf)
  if not (smf.state and smf.slider and smf.config) or smf.state.isCombatLog then return end
  local top = NewestOnTop()
  StopSlide(smf)
  Anchor(smf, top)

  local content = 0
  for _, message in ipairs(smf.state.messages) do content = content + message:LayoutHeight() end
  local height = smf.config.height + smf.config.overflowHeight + content
  smf.slider:SetHeight(height)

  AtNewest(smf)
  UpdateRect(smf)
  if top then
    -- (no overflow below the chat: there it showed older messages under the
    -- edit box; new ones come in at the top, out of the frame's top edge)
    smf:SetHeight(smf.config.height)
    smf:SetVerticalScroll(TopScroll(smf))
  else
    smf:SetHeight(smf.config.height + smf.config.overflowHeight)
    smf:SetVerticalScroll(height - smf.config.height)
  end
  smf:FadeTop()
end

----
-- Glass' methods, the newest on top

local Top = {}

function Top.Update(smf, incoming, reverse)
  local state = smf.state
  local newMessages = {}

  for _, args in ipairs(incoming) do
    smf.pendingTime = args.glassTime
    local ok, message = pcall(smf.CreateMessageFrame, smf, unpack(args))
    smf.pendingTime = nil
    if not ok then
      geterrorhandler()(message)
    else
      message:ClearAllPoints()
      if reverse then
        -- (an older one, from the history: under the oldest)
        message:SetPoint("BOTTOMLEFT")
        if state.tail then
          state.tail:ClearAllPoints()
          local anchor, x, y = message:TopAnchor()
          state.tail:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
        end
        state.tail = message
        state.head = state.head or message
      else
        -- (a new one: on top of the newest)
        if state.head then
          local anchor, x, y = state.head:TopAnchor()
          message:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
        else
          message:SetPoint("BOTTOMLEFT")
        end
        state.head = message
        state.tail = state.tail or message
      end
      table.insert(newMessages, message)
    end
  end

  local added = 0
  local now = GetTime()
  local profile = Profile()
  for _, message in ipairs(newMessages) do
    added = added + message:LayoutHeight()
    message:Show()
    message.glassArrivedAt = now
    if not state.mouseOver and profile.messageFade ~= false then
      message:HideDelay(profile.chatHoldTime)
    end
    if reverse then
      table.insert(state.messages, 1, message)
    else
      table.insert(state.messages, message)
    end
  end

  -- The oldest let go: they're at the bottom, the next one takes their place
  local removed = 0
  while #state.messages > HISTORY_LIMIT do
    local message = table.remove(state.messages, 1)
    removed = removed + message:LayoutHeight()
    smf.messageFramePool:Release(message)
  end
  if removed > 0 and state.messages[1] then
    state.messages[1]:ClearAllPoints()
    state.messages[1]:SetPoint("BOTTOMLEFT")
    state.tail = state.messages[1]
  end

  local sliderHeight = SliderHeight(smf) + added - removed
  smf.slider:SetHeight(sliderHeight)

  if state.scrollAtBottom then
    smf:SetHeight(smf.config.height)
    if reverse or added == 0 then
      StopSlide(smf)
      smf:SetVerticalScroll(TopScroll(smf))
    else
      -- (the chat as it was, the new ones above it: slides down to them)
      Slide(smf, Scroll(smf) + added, TopScroll(smf), profile.chatSlideInDuration)
    end
  else
    -- The same messages stay in sight: the new ones above push them down
    UpdateRect(smf)
    local scroll = Scroll(smf) + (reverse and 0 or added)
    local last = math.max(TopScroll(smf), sliderHeight - smf.config.height)
    smf:SetVerticalScroll(math.min(scroll, last))
    if not reverse and added > 0 then
      state.unreadMessages = true
      smf.overlay:Show()
      smf.overlay:ShowNewMessageAlert()
      if not state.mouseOver then smf.overlay:HideDelay(profile.chatHoldTime) end
    end
  end

  smf:FadeTop()
end

-- Up (under 0): to newer messages, down (over 0): to older ones
function Top.ScrollMessages(smf, amount)
  if amount < 0 and smf.state.scrollAtBottom then
    ShowAll(smf)
    return
  end
  StopSlide(smf)

  local first = TopScroll(smf)
  local last = math.max(first, SliderHeight(smf) - smf.config.height)
  local scroll = math.max(first, math.min(Scroll(smf) + amount, last))
  UpdateRect(smf)
  smf:SetHeight(smf.config.height)
  smf:SetVerticalScroll(scroll)

  if scroll <= first then
    AtNewest(smf)
  else
    smf.state.scrollAtBottom = false
    smf.overlay:Show()
  end
  ShowAll(smf)
end

-- Back to the newest message (Glass' "to the bottom": the arrow, Chat Bottom)
function Top.SnapToBottom(smf)
  ShowAll(smf)
  if smf.state.scrollAtBottom then return end
  AtNewest(smf)
  local first = TopScroll(smf)
  -- (from at most two chat heights away: a long way back doesn't take long)
  local from = math.min(Scroll(smf), first + smf.config.height * 2)
  Slide(smf, from, first, SNAP_TIME)
end

-- Glass' fade at the top would fade the newest messages: off
function Top.FadeTop(smf)
  local view = smf.view
  if view and view.ClearAlphaGradient then view:ClearAlphaGradient() end
  -- (so Glass sets its fade again once its own FadeTop is back)
  smf.glassTopZone = 0
  -- (older Glass faded each message)
  for _, message in ipairs(smf.state.messages) do
    if message.SetTopMask then message:SetTopMask(nil) end
    if message.SetTopAlpha then message:SetTopAlpha(1) end
  end
end

----
-- Taking over Glass' frames

local METHODS = { "Update", "ScrollMessages", "SnapToBottom", "FadeTop", "ShowHiddenMessages" }

local function Patch(smf)
  if smf.wiOrderPatched or not smf.Update then return end
  smf.wiOrderPatched = true
  local glass = {}
  for _, name in ipairs(METHODS) do glass[name] = smf[name] end
  smf.wiGlass = glass

  for _, name in ipairs({ "Update", "ScrollMessages", "SnapToBottom", "FadeTop" }) do
    smf[name] = function (self, ...)
      if NewestOnTop() and self.state and not self.state.isCombatLog then
        return Top[name](self, ...)
      end
      return glass[name](self, ...)
    end
  end

  -- A message the game had hidden, shown now: Glass moves the scroll by the
  -- room it gained, here the newest stays at the top
  if glass.ShowHiddenMessages then
    smf.ShowHiddenMessages = function (self, ...)
      glass.ShowHiddenMessages(self, ...)
      if NewestOnTop() and self.state and self.state.scrollAtBottom then
        self:SetVerticalScroll(TopScroll(self))
      end
    end
  end

  if NewestOnTop() then Relayout(smf) end
end

local function UIManager()
  return Glass.GetModule and Glass:GetModule("UIManager", true)
end

local function EachFrame(action)
  local manager = UIManager()
  local state = manager and manager.state
  if not state then return end
  for _, smf in ipairs(state.frames or {}) do action(smf) end
  for _, smf in pairs(state.temporaryFrames or {}) do action(smf) end
end

local function PatchAll()
  EachFrame(Patch)
end

-- (after a setting of Glass that lays out its chat again: Glass scrolls
-- down then, and sets the overflow below again)
local RELAYOUT_KEYS = {
  font = true, messageFontSize = true, frameWidth = true, frameHeight = true,
  messageLeading = true, messageLinePadding = true, indentWordWrap = true,
  tabBarHeight = true, tabBarPosition = true,
}

local applied -- the order the frames are laid out in

function ns.ChatOrderApply()
  PatchAll()
  local top = NewestOnTop()
  if applied == nil then applied = false end
  if top == applied then return end
  applied = top
  EachFrame(function (smf) if smf.wiOrderPatched then Relayout(smf) end end)
end

local subscribed
local function Start()
  PatchAll()
  ns.ChatOrderApply()

  local manager = UIManager()
  local pool = manager and manager.slidingMessageFramePool
  if pool and not pool.wiOrderHooked then
    pool.wiOrderHooked = true
    -- (a new tab, a temporary window: taken over once Glass set it up)
    hooksecurefunc(pool, "Acquire", function () C_Timer.After(0, PatchAll) end)
  end

  if not subscribed and Glass.Subscribe then
    subscribed = true
    Glass:Subscribe("Glass/UPDATE_CONFIG", function (key)
      if RELAYOUT_KEYS[key] and NewestOnTop() then
        C_Timer.After(0, function () EachFrame(function (smf)
          if smf.wiOrderPatched then Relayout(smf) end
        end) end)
      end
    end)
  end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function (self)
  self:UnregisterAllEvents()
  -- (after Glass made its frames)
  C_Timer.After(0, Start)
  C_Timer.After(2, Start)
end)
