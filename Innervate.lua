-- Pints Shield Arcs: Innervate. Someone puts Innervate on you: a big announcement across the screen ("Innervate from
-- Drood!"), a chime, and a glowing Innervate icon above the arcs with the seconds left - so you keep casting through it.
--   Read from your own buffs: by spell where the game allows it (it asks for Innervate itself, which WoW Forever still
--   answers in a fight), else by name. Who cast it shows when the game says.
-- /sarc innervate turns it on or off; /sarc innervate test shows it.
local SA = _G.ShieldArcs
if not SA then return end
local SECRET = type(issecretvalue) == "function"
local function IsSecret(v) return SECRET and issecretvalue(v) end
local IDS = { 29166 }
local function SpellInfo(s)
  if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(s); if i then return i.name, i.iconID end end
  if GetSpellInfo then local n, _, ic = GetSpellInfo(s); return n, ic end
end
local I_NAME, I_ICON = SpellInfo(29166)
I_NAME = I_NAME or "Innervate"
I_ICON = I_ICON or "Interface\\Icons\\Spell_Nature_Lightning"
local SIZE = 36

local b = CreateFrame("Frame", nil, _G.ShieldArcsFrame or UIParent)
b:SetSize(SIZE, SIZE); b:Hide()
b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
b.edge:SetColorTexture(0.3, 0.6, 1, 0.95)
b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexture(I_ICON); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
b.glow = b:CreateTexture(nil, "OVERLAY"); b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); b.glow:SetBlendMode("ADD")
b.glow:SetSize(SIZE * 1.9, SIZE * 1.9); b.glow:SetPoint("CENTER"); b.glow:SetVertexColor(0.4, 0.7, 1)
b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); b.time:SetPoint("CENTER", 0, 0)
b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.label:SetPoint("BOTTOM", b, "TOP", 0, 3); b.label:SetShadowOffset(1, -1)
local pulse = b.glow:CreateAnimationGroup(); pulse:SetLooping("BOUNCE")
local an = pulse:CreateAnimation("Alpha"); an:SetFromAlpha(1); an:SetToAlpha(0.35); an:SetDuration(0.5)

-- the banner: a wide dark band across the top of the screen with Innervate's icon, gold edges, "INNERVATE" big and who
-- cast it under it - it fades in, stays a few seconds and fades out
local banner
local function Splash(who)
  if not banner then
    banner = CreateFrame("Frame", nil, UIParent); banner:SetSize(520, 78); banner:SetPoint("TOP", 0, -64)
    banner:SetFrameStrata("HIGH"); banner:EnableMouse(false); banner:Hide()
    banner.bg = banner:CreateTexture(nil, "BACKGROUND"); banner.bg:SetAllPoints()
    banner.bg:SetColorTexture(0.02, 0.05, 0.12, 0.82)
    for _, side in ipairs({ "TOP", "BOTTOM" }) do
      local l = banner:CreateTexture(nil, "BORDER"); l:SetHeight(2)
      l:SetPoint(side .. "LEFT", 0, 0); l:SetPoint(side .. "RIGHT", 0, 0); l:SetColorTexture(0.45, 0.75, 1, 0.9)
    end
    banner.icon = banner:CreateTexture(nil, "ARTWORK"); banner.icon:SetSize(56, 56); banner.icon:SetPoint("LEFT", 14, 0)
    banner.icon:SetTexture(I_ICON); banner.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    banner.t1 = banner:CreateFontString(nil, "OVERLAY"); banner.t1:SetFont(STANDARD_TEXT_FONT, 32, "THICKOUTLINE")
    banner.t1:SetPoint("TOPLEFT", banner.icon, "TOPRIGHT", 16, -2); banner.t1:SetTextColor(0.5, 0.8, 1)
    banner.t2 = banner:CreateFontString(nil, "OVERLAY"); banner.t2:SetFont(STANDARD_TEXT_FONT, 17, "OUTLINE")
    banner.t2:SetPoint("TOPLEFT", banner.t1, "BOTTOMLEFT", 2, -4); banner.t2:SetTextColor(1, 1, 1)
    banner:SetScript("OnUpdate", function(self, el)
      self.age = (self.age or 0) + el
      local a = self.age
      if a < 0.25 then self:SetAlpha(a / 0.25) elseif a < 4 then self:SetAlpha(1)
      elseif a < 5.5 then self:SetAlpha(1 - (a - 4) / 1.5) else self:Hide() end
    end)
  end
  banner.t1:SetText("INNERVATE")
  banner.t2:SetText(who and ("from " .. who .. " - 20 seconds of mana") or "20 seconds of mana")
  banner.age = 0; banner:SetAlpha(0); banner:Show()
  pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
end

local function On() local db = SA.db; return db and db.innervate ~= false end
local function Place()
  local db = SA.db
  local top = (db and db.radius or 150) * math.sin(math.rad(db and db.arc or 42)) + 14
  -- (above the arcs, a little left of the middle - the Clearcasting and Overpower icons sit in the middle)
  b:ClearAllPoints(); b:SetPoint("BOTTOM", _G.ShieldArcsFrame or UIParent, "CENTER", -48, top + 12)
end

-- your Innervate buff: found, seconds left (or nil), caster's name (or nil)
local function Find()
  if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
    for _, id in ipairs(IDS) do
      local ok, d = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
      if ok and d ~= nil then
        if IsSecret(d) then return true end
        local exp = d.expirationTime
        local who = d.sourceUnit
        local name = (who and not IsSecret(who) and UnitName(who)) or nil
        if IsSecret(name) then name = nil end
        return true, (exp and not IsSecret(exp) and exp > 0) and (exp - GetTime()) or nil, name
      end
    end
  end
  local GetAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  for i = 1, 40 do
    local nm, exp, who
    if GetAura then
      local ok, d = pcall(GetAura, "player", i, "HELPFUL")
      if not ok or d == nil then break end
      if not IsSecret(d) then nm, exp, who = d.name, d.expirationTime, d.sourceUnit end
    elseif UnitBuff then
      local a1, _, _, _, _, a6, a7 = UnitBuff("player", i)
      if not a1 then break end
      nm, exp, who = a1, a6, a7
    else break end
    if nm and not IsSecret(nm) and nm == I_NAME then
      local name = (who and not IsSecret(who) and UnitName(who)) or nil
      if IsSecret(name) then name = nil end
      return true, (exp and not IsSecret(exp) and exp > 0) and (exp - GetTime()) or nil, name
    end
  end
  return false
end

local had, endsAt, test
local function Show(left, who, fresh)
  Place()
  endsAt = left and (GetTime() + left) or endsAt or (GetTime() + 20)
  b.label:SetText("|cff73bfffInnervate|r" .. (who and ("|cffffffff - " .. who .. "|r") or ""))
  if not b:IsShown() then b:Show(); pulse:Play() end
  if fresh then
    local me = UnitName("player")
    Splash((who and who ~= me) and who or nil)
    print("|cff66ccffPints Shield Arcs|r Innervate on you" .. ((who and who ~= me) and (" from " .. who) or "") .. ".")
  end
end
local function Hide() pulse:Stop(); b:Hide(); endsAt = nil end
local function Check()
  if test then return end
  if not On() then if b:IsShown() then Hide() end; had = false; return end
  local on, left, who = Find()
  if on then Show(left, who, not had) elseif b:IsShown() then Hide() end
  had = on
end
b:SetScript("OnUpdate", function(self)
  if endsAt then
    local l = endsAt - GetTime()
    self.time:SetText(l > 0 and ("%.0f"):format(l) or "")
    if test and l <= 0 then test = nil; Hide() end
  end
end)
local ev = CreateFrame("Frame")
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function() pcall(Check) end)

SA.InnervateTest = function() test = true; Show(20, "Drood", true); endsAt = GetTime() + 20 end
SA.InnervateToggle = function()
  SA.db.innervate = (SA.db.innervate == false) and true or false
  print("|cff66ccffPints Shield Arcs|r Innervate announcement " .. (SA.db.innervate and "on." or "off."))
  Check()
end
