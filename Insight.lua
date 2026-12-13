-- Pints Shield Arcs: Insight (WoW Forever's weapon enchant: casting a spell can grant Insight - Spirit +100% for 10 sec).
-- When it procs, a glowing icon sits at the top of the arcs, beside Clearcasting, with the seconds left - a good moment
-- for a big heal or to drink less.
--   Read from your own buffs (by spell where the game allows it - WoW Forever still answers that in a fight); if the
--   buff is hidden, a sudden jump in your Spirit right after you cast is taken as the proc - only while your weapon
--   carries the Insight enchant (so a Spirit buff like Mangletooth's Rising Spirit doesn't set it off).
-- /sarc insight turns it on or off; /sarc insight test shows it.
local SA = _G.ShieldArcs
if not SA then return end
local SECRET = type(issecretvalue) == "function"
local function IsSecret(v) return SECRET and issecretvalue(v) end
local function SpellInfo(s)
  if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(s); if i then return i.name, i.iconID end end
  if GetSpellInfo then local n, _, ic = GetSpellInfo(s); return n, ic end
end
local IDS = { 1299796 }
local NAME, ICON = SpellInfo(1299796)
NAME = NAME or "Insight"
ICON = ICON or "Interface\\Icons\\Spell_Holy_MindVision"
local DUR, SIZE = 10, 36

local b = CreateFrame("Frame", nil, _G.ShieldArcsFrame or UIParent)
b:SetSize(SIZE, SIZE); b:Hide()
b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", -2, 2); b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
b.edge:SetColorTexture(0.75, 0.55, 1, 0.95)
b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexture(ICON); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
b.glow = b:CreateTexture(nil, "OVERLAY"); b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); b.glow:SetBlendMode("ADD")
b.glow:SetSize(SIZE * 1.9, SIZE * 1.9); b.glow:SetPoint("CENTER"); b.glow:SetVertexColor(0.8, 0.6, 1)
b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge"); b.time:SetPoint("CENTER", 0, 0)
b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
b.label:SetText("|cffc89bffInsight|r"); b.label:SetShadowOffset(1, -1)
local pulse = b.glow:CreateAnimationGroup(); pulse:SetLooping("BOUNCE")
local an = pulse:CreateAnimation("Alpha"); an:SetFromAlpha(1); an:SetToAlpha(0.35); an:SetDuration(0.5)

local function On() local db = SA.db; return db and db.insight ~= false end
local expires
local function Place()
  -- the top of the arcs, to the right of the Clearcasting icon
  local db = SA.db
  local top = (db and db.radius or 150) * math.sin(math.rad(db and db.arc or 42)) + 14
  b:ClearAllPoints(); b:SetPoint("BOTTOM", _G.ShieldArcsFrame or UIParent, "CENTER", 46, top + 52)
end
local function Show(exp)
  if not On() then b:Hide(); return end
  expires = exp
  Place()
  if not b:IsShown() then b:Show(); pulse:Play() end
end
local function Hide() expires = nil; pulse:Stop(); b:Hide() end

-- the buff: found (true/false), or nil when the game won't say
local function FromAura()
  local readable = true
  if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
    for _, id in ipairs(IDS) do
      local ok, d = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
      if not ok then readable = false
      elseif d then
        if IsSecret(d) then return true end
        local exp = d.expirationTime
        return true, (not IsSecret(exp) and exp and exp > 0) and exp or nil
      end
    end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    local ok, d = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", NAME, "HELPFUL")
    if ok and d and not IsSecret(d) then
      local exp = d.expirationTime
      return true, (not IsSecret(exp) and exp and exp > 0) and exp or nil
    elseif not ok then readable = false end
  elseif UnitBuff and not SECRET then
    for i = 1, 40 do
      local name, _, _, _, _, exp = UnitBuff("player", i)
      if not name then break end
      if name == NAME then return true, (exp and exp > 0) and exp or nil end
    end
  end
  return readable and false or nil
end
-- (the buff hidden: Spirit doubling just after a cast is Insight - when the weapon has the enchant)
local baseSpirit, jumpAt, castAt
local enchanted                                   -- the main-hand weapon has Insight (read out of combat; nil = can't tell)
local function ReadEnchant()
  if InCombatLockdown() or not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return end
  local ok, d = pcall(C_TooltipInfo.GetInventoryItem, "player", 16)
  if not ok then return end
  enchanted = false
  for _, l in ipairs(d and d.lines or {}) do
    local t = l.leftText
    if t and not IsSecret(t) and t:find(NAME, 1, true) then enchanted = true; return end
  end
end
local function Spirit()
  local ok, s = pcall(UnitStat, "player", 5)
  if not ok or IsSecret(s) then return nil end
  return s
end

local function Check()
  if not On() then Hide(); return end
  local yes, exp = FromAura()
  if yes then Show(exp or expires or (GetTime() + DUR)); return end
  if yes == false then Hide(); return end
  -- the game won't say: watch Spirit (only with the enchant on, and only a jump that comes right after a cast)
  local s = Spirit()
  if not s then return end
  if not enchanted then baseSpirit = s; jumpAt = nil; if expires then Hide() end; return end
  if jumpAt then
    if GetTime() < jumpAt + DUR then Show(jumpAt + DUR); return end
    jumpAt = nil; baseSpirit = s; return                -- its 10 seconds are up: whatever Spirit is now is the new normal
  end
  if baseSpirit and s >= baseSpirit * 1.8 and castAt and GetTime() - castAt < 1.5 then
    jumpAt = GetTime(); Show(jumpAt + DUR)
  else
    baseSpirit = s; if expires then Hide() end
  end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
pcall(ev.RegisterUnitEvent, ev, "UNIT_STATS", "player")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "PLAYER_EQUIPMENT_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
ev:SetScript("OnEvent", function(_, e)
  if e == "UNIT_SPELLCAST_SUCCEEDED" then castAt = GetTime(); return end
  if e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_EQUIPMENT_CHANGED" or e == "PLAYER_REGEN_ENABLED" then C_Timer.After(1, ReadEnchant) end
  C_Timer.After(0.05, Check)
end)

local acc = 0
b:SetScript("OnUpdate", function(_, el)
  acc = acc + el
  if acc < 0.2 then return end
  acc = 0
  if expires then
    local left = expires - GetTime()
    if left <= 0 then Hide(); if jumpAt then jumpAt = nil; baseSpirit = Spirit() end; Check(); return end
    b.time:SetText(math.ceil(left))
  else b.time:SetText("") end
end)

-- /sarc insight: on or off   /sarc insight test: an example
SA.InsightTest = function() Show(GetTime() + DUR) end
SA.InsightToggle = function()
  SA.db.insight = (SA.db.insight == false) and true or false
  print("|cff66ccffPints Shield Arcs|r Insight icon " .. (SA.db.insight and "on." or "off."))
  Check()
end
