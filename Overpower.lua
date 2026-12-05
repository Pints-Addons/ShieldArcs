-- Pints Shield Arcs: Overpower. When your target dodges you, Overpower can be used for 5 seconds: a gold-rimmed icon of
-- it sits at the top of the arcs with the seconds left, so you catch the window without watching the action bar.
--   Lit (glowing, pulsing): usable right now. Greyed with "Battle Stance": the window is open but you're in another
--   stance (or short of rage / still on its cooldown) - the seconds still count down so you know if a stance swap is worth it.
--   Read two ways: the game saying Overpower is usable (it only is after a dodge), and the combat log seeing your target
--   dodge you (Classic Era only - WoW Forever keeps the combat log from add-ons, so there it shows when usable).
-- /sarc overpower turns it on or off; /sarc overpower test shows it.
local SA = _G.ShieldArcs
if not SA then return end
local _, CLASS = UnitClass("player")
if CLASS ~= "WARRIOR" then return end

local SECRET = type(issecretvalue) == "function"
local function IsSecret(v) return SECRET and issecretvalue(v) end
local SPELL, WINDOW, SIZE = 7384, 5, 34
local function SpellInfo(s)
  if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(s); if i then return i.name, i.iconID end end
  if GetSpellInfo then local n, _, ic = GetSpellInfo(s); return n, ic end
end
local O_NAME, O_ICON = SpellInfo(SPELL)
O_NAME = O_NAME or "Overpower"
O_ICON = O_ICON or "Interface\\Icons\\Ability_MeleeDamage"

local b = CreateFrame("Frame", nil, _G.ShieldArcsFrame or UIParent)
b:SetSize(SIZE, SIZE); b:Hide()
b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexture(O_ICON); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
b.glow = b:CreateTexture(nil, "OVERLAY"); b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); b.glow:SetBlendMode("ADD")
b.glow:SetSize(SIZE * 1.9, SIZE * 1.9); b.glow:SetPoint("CENTER"); b.glow:SetVertexColor(1, 0.8, 0.2)
b.secs = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); b.secs:SetPoint("CENTER", 0, 0)
b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.label:SetPoint("BOTTOM", b, "TOP", 0, 3); b.label:SetShadowOffset(1, -1)
local pulse = b.glow:CreateAnimationGroup(); pulse:SetLooping("BOUNCE")
local an = pulse:CreateAnimation("Alpha"); an:SetFromAlpha(1); an:SetToAlpha(0.35); an:SetDuration(0.4)

local function On() local db = SA.db; return db and db.overpower ~= false end
local function Place()
  local db = SA.db
  local bottom = (db and db.radius or 150) * math.sin(math.rad(db and db.arc or 42)) + 14
  -- (above the top of the arcs, its name over it)
  b:ClearAllPoints(); b:SetPoint("BOTTOM", _G.ShieldArcsFrame or UIParent, "CENTER", 0, bottom + 12)
end

local function Usable()
  local f = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
  if not f then return false end
  local ok, u = pcall(f, SPELL)
  if not ok or IsSecret(u) then return false end
  return u and true or false
end

local dodgeAt, usableSince, test
local function Draw(left, lit)
  Place()
  b.secs:SetText(left and left > 0 and ("%.1f"):format(left) or "")
  b.tex:SetDesaturated(not lit)
  if lit then
    b.edge:SetColorTexture(1, 0.75, 0.15, 0.95); b.glow:Show()
    if not pulse:IsPlaying() then pulse:Play() end
    b.label:SetText("|cffffc040" .. O_NAME .. "!|r")
  else
    b.edge:SetColorTexture(0.45, 0.45, 0.45, 0.9); b.glow:Hide(); pulse:Stop()
    local stance = GetShapeshiftForm and GetShapeshiftForm()
    b.label:SetText("|cffaaaaaa" .. O_NAME .. (stance and stance ~= 1 and " - Battle Stance" or "") .. "|r")
  end
  b:Show()
end
local function Hide() pulse:Stop(); b:Hide() end

local acc = 0
b:SetScript("OnUpdate", nil)
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
  acc = acc + el
  if acc < 0.1 then return end
  acc = 0
  if not On() then if b:IsShown() and not test then Hide() end; return end
  local now = GetTime()
  if test then
    local left = WINDOW - (now - test)
    if left <= 0 then test = nil; Hide() else Draw(left, left > 2) end
    return
  end
  local u = Usable()
  if u then usableSince = usableSince or now else usableSince = nil end
  local start = usableSince or dodgeAt
  if dodgeAt and usableSince and math.abs(usableSince - dodgeAt) < 1 then start = dodgeAt end
  local left = start and (WINDOW - (now - start)) or 0
  if u then Draw(left > 0 and left or nil, true)
  elseif dodgeAt and now - dodgeAt < WINDOW and UnitExists("target") and not UnitIsDeadOrGhost("target") then Draw(WINDOW - (now - dodgeAt), false)
  elseif b:IsShown() then Hide() end
end)

-- the combat log: your target dodging your swing or ability
local me = UnitGUID("player")
local ev = CreateFrame("Frame")
-- (Classic Era only: WoW Forever forbids add-ons the combat log - registering for it is blocked)
if not SECRET then pcall(ev.RegisterEvent, ev, "COMBAT_LOG_EVENT_UNFILTERED") end
pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_TARGET_CHANGED" then dodgeAt = nil; return end
  if not CombatLogGetCurrentEventInfo then return end
  local t = { pcall(CombatLogGetCurrentEventInfo) }
  if not t[1] then return end
  local sub, src = t[3], t[5]
  if IsSecret(sub) or IsSecret(src) or src ~= me then return end
  local miss
  if sub == "SWING_MISSED" then miss = t[13] elseif sub == "SPELL_MISSED" then miss = t[16] end
  if miss and not IsSecret(miss) and miss == "DODGE" then dodgeAt = GetTime() end
end)

-- /sarc overpower: on or off   /sarc overpower test: an example
SA.OverpowerTest = function() test = GetTime() end
SA.OverpowerToggle = function()
  SA.db.overpower = (SA.db.overpower == false) and true or false
  print("|cff66ccffPints Shield Arcs|r Overpower icon " .. (SA.db.overpower and "on." or "off."))
  if not SA.db.overpower then Hide() end
end
