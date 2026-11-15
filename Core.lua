--[[
  ShadowProwl 1.1.0  —  for WoW: Forever
  Cat Form + Prowl  ->  main bar shows your stealth page (bar 3 by default) and
                        sinks into a cool black shadow with crimson war paint.
  Leave stealth     ->  main bar snaps straight back to normal, even in combat.

  How the swap works
  ------------------
  Blizzard's main bar buttons (ActionButton1-12) check for an "actionpage"
  attribute on themselves before falling back to the bar's own page (which is
  where Blizzard puts your cat-form page). A secure state driver watching
  [stealth,form] sets that attribute on the 12 buttons while you prowl and
  clears it the moment you don't. It runs in the secure environment, so the
  swap back is never blocked in combat, and Blizzard's normal cat/bear paging
  keeps working untouched underneath.

  The end caps are replaced with black lions (painted to match a black
  Tauren cat form with a silver mane, horns and red war paint). While you
  prowl they fall into shadow and their eyes glow red.

  The visuals are plain (non-secure) textures layered around the bar, driven by
  the same state change, so they always match what the bar is doing.
]]

local ADDON = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local DEFAULTS = {
	swap  = true, -- swap the main bar page while prowling
	page  = 3,    -- page shown while prowling
	fx    = true, -- shadow visuals
	shade = 40,   -- icon shadow strength, 0-80 (%)
	pulse = true, -- slow crimson breathing on the war-paint lines
	label = false, -- small "PROWLING" tag above the bar
	lions = true,  -- black lion end caps
	lionSize = 140, -- % of Blizzard's end-cap height
	lionX = 0,     -- nudge (positive = toward the bar)
	lionY = 0,
}

-- Palette: cool blue-black veil, war-paint crimson.
local VEIL    = { 0.010, 0.016, 0.034 }
local SHADE   = { 0.000, 0.004, 0.022 }
local CRIMSON = { 0.86, 0.09, 0.11 }
local ICE     = { 0.62, 0.71, 0.85 }
local TINT_BORDER = { 0.70, 0.22, 0.24 } -- multiplies the button frame art -> blood red rims
local TINT_BAR    = { 0.36, 0.38, 0.48 } -- multiplies bar art + end caps -> cold, shadowed
local TINT_LION   = { 0.55, 0.56, 0.68 } -- lions sink into shadow, silhouette still reads

-- Vehicles/override bars always win; otherwise stealth while in a form = prowling.
local STATE_DRIVER = "[overridebar][vehicleui][possessbar] off; [stealth,form] on; off"

local APPLY_SNIPPET = [[
	local state = ...
	local page = nil
	if state == "on" and self:GetAttribute("sp-swap") then
		page = self:GetAttribute("sp-page")
	end
	for i = 1, 12 do
		local b = self:GetFrameRef("ab" .. i)
		if b and b:GetAttribute("actionpage") ~= page then
			b:SetAttribute("actionpage", page)
		end
	end
	self:CallMethod("SP_OnState", state, page or 0)
]]

local db
local handler
local secureReady, pendingSecure = false, false
local prowling, prowlPage = false, 0
local testing = false

local function Print(msg)
	print("|cffc41e24Shadow|r|cff9fb4d8Prowl|r: " .. msg)
end

local function CurrentBarPage()
	if C_ActionBar and C_ActionBar.GetActionBarPage then return C_ActionBar.GetActionBarPage() end
	return GetActionBarPage and GetActionBarPage() or 1
end

---------------------------------------------------------------------------
-- Visuals
---------------------------------------------------------------------------
local Visual = { built = false, alpha = 0, target = 0 }
local shades, tinted, lions = {}, {}, {}

local function AddTint(tex, color)
	if tex then tinted[#tinted + 1] = { tex = tex, color = color } end
end

function Visual:Build()
	if self.built then return true end
	local bar = _G.MainActionBar
	if not bar then return false end
	self.built = true
	self.bar = bar

	-- The veil sits just behind the bar, so the buttons float in a pool of shadow.
	local veil = CreateFrame("Frame", "ShadowProwlVeil", UIParent)
	veil:SetFrameStrata(bar:GetFrameStrata())
	veil:SetFrameLevel(math.max(1, bar:GetFrameLevel() - 2))
	veil:SetPoint("TOPLEFT", bar, "TOPLEFT", -34, 18)
	veil:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 34, -24)
	veil:SetAlpha(0)
	veil:Hide()
	self.veil = veil

	local smoke = veil:CreateTexture(nil, "BACKGROUND")
	smoke:SetAllPoints()
	smoke:SetTexture(MEDIA .. "Veil")
	if smoke.SetTextureSliceMargins then
		smoke:SetTextureSliceMargins(32, 32, 32, 32)
		if smoke.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
			smoke:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
	end
	smoke:SetVertexColor(VEIL[1], VEIL[2], VEIL[3], 0.90)

	-- War-paint lines along the top and bottom edges of the bar.
	local function Line(edge, yOff, alpha, height)
		local t = veil:CreateTexture(nil, "ARTWORK")
		t:SetTexture(MEDIA .. "Line")
		t:SetBlendMode("ADD")
		t:SetVertexColor(CRIMSON[1], CRIMSON[2], CRIMSON[3], alpha)
		t:SetHeight(height)
		t:SetPoint(edge .. "LEFT", bar, edge .. "LEFT", 10, yOff)
		t:SetPoint(edge .. "RIGHT", bar, edge .. "RIGHT", -10, yOff)
		return t
	end
	self.topLine = Line("TOP", 8, 1.0, 12)
	self.botLine = Line("BOTTOM", -8, 0.55, 10)

	local ag = veil:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	for _, line in ipairs({ self.topLine, self.botLine }) do
		local a = ag:CreateAnimation("Alpha")
		a:SetTarget(line)
		a:SetFromAlpha(1)
		a:SetToAlpha(0.35)
		a:SetDuration(1.8)
		a:SetSmoothing("IN_OUT")
	end
	self.pulse = ag

	-- Optional tag: three claw marks + "PROWLING · bar 3"
	local claw = veil:CreateTexture(nil, "OVERLAY")
	claw:SetTexture(MEDIA .. "Claw")
	claw:SetSize(16, 16)
	claw:SetVertexColor(CRIMSON[1], CRIMSON[2], CRIMSON[3], 1)
	claw:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 4, 4)
	local label = veil:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("LEFT", claw, "RIGHT", 3, 0)
	label:SetShadowColor(0, 0, 0, 1)
	label:SetShadowOffset(1, -1)
	self.claw, self.label = claw, label

	-- Per-button shadow (masked to the rounded icon) + tint targets.
	for i = 1, 12 do
		local b = _G["ActionButton" .. i]
		if b and b.icon then
			local s = b:CreateTexture(nil, "ARTWORK", nil, -2)
			s:SetAllPoints(b.icon)
			s:SetTexture("Interface\\Buttons\\WHITE8x8")
			if b.IconMask then s:AddMaskTexture(b.IconMask) end
			s:Hide()
			shades[#shades + 1] = s
			AddTint(b.NormalTexture or (b.GetNormalTexture and b:GetNormalTexture()), TINT_BORDER)
		end
	end
	AddTint(bar.BorderArt, TINT_BAR)
	if bar.EndCaps then
		AddTint(bar.EndCaps.LeftEndCap and bar.EndCaps.LeftEndCap.Texture, TINT_BAR)
		AddTint(bar.EndCaps.RightEndCap and bar.EndCaps.RightEndCap.Texture, TINT_BAR)

		-- Black lions replace Blizzard's end-cap art (theirs is just made invisible,
		-- so Edit Mode's hide/show and bar scaling still work as normal).
		for _, side in ipairs({ "Left", "Right" }) do
			local cap = bar.EndCaps[side .. "EndCap"]
			local orig = cap and cap.Texture
			if orig then
				local lion = cap:CreateTexture(nil, "ARTWORK", nil, 3)
				lion:SetTexture(MEDIA .. "Lion")
				local eyes = cap:CreateTexture(nil, "OVERLAY", nil, 3)
				eyes:SetTexture(MEDIA .. "LionEyes")
				eyes:SetBlendMode("ADD")
				eyes:SetAllPoints(lion)
				eyes:SetAlpha(0)
				if side == "Right" then -- mirror so both lions face the bar
					lion:SetTexCoord(1, 0, 0, 1)
					eyes:SetTexCoord(1, 0, 0, 1)
				end
				AddTint(lion, TINT_LION)
				lions[#lions + 1] = { side = side, orig = orig, lion = lion, eyes = eyes }
			end
		end
	end
	self:LayoutLions()

	-- Slow breathing on the glowing eyes while prowling.
	local pulser = CreateFrame("Frame")
	pulser:Hide()
	pulser.t = 0
	pulser:SetScript("OnUpdate", function(f, elapsed)
		f.t = f.t + elapsed
		Visual.eyeK = 0.80 + 0.20 * math.sin(f.t * 2.4)
		for _, L in ipairs(lions) do L.eyes:SetAlpha(Visual.alpha * Visual.eyeK) end
	end)
	self.pulser = pulser
	self.eyeK = 1

	-- Fade driver (only runs while fading).
	local driver = CreateFrame("Frame")
	driver:Hide()
	driver:SetScript("OnUpdate", function(f, elapsed)
		local v = Visual
		if v.target > v.alpha then
			v.alpha = math.min(v.target, v.alpha + elapsed / 0.15)
		else
			v.alpha = math.max(v.target, v.alpha - elapsed / 0.12)
		end
		v:Paint(v.alpha)
		if v.alpha == v.target then
			f:Hide()
			if v.alpha == 0 then v:Finish() end
		end
	end)
	self.driver = driver
	return true
end

function Visual:LayoutLions()
	for _, L in ipairs(lions) do
		local on = db.lions
		L.orig:SetAlpha(on and 0 or 1)
		L.lion:SetShown(on)
		L.eyes:SetShown(on)
		if on then
			local h = L.orig:GetHeight() or 0
			if h < 10 then h = 100 end
			local size = h * db.lionSize / 100
			L.lion:SetSize(size, size)
			L.lion:ClearAllPoints()
			if L.side == "Left" then
				L.lion:SetPoint("BOTTOMRIGHT", L.orig, "BOTTOMRIGHT", db.lionX, db.lionY)
			else
				L.lion:SetPoint("BOTTOMLEFT", L.orig, "BOTTOMLEFT", -db.lionX, db.lionY)
			end
		end
	end
end

-- Settings-dependent looks (shade strength, label, pulse).
function Visual:Style(page)
	local s = math.max(0, math.min(80, db.shade)) / 100
	local bottom = CreateColor(SHADE[1], SHADE[2], SHADE[3], math.min(0.92, s * 1.3))
	local top = CreateColor(SHADE[1], SHADE[2], SHADE[3], s * 0.45)
	for _, t in ipairs(shades) do
		t:SetGradient("VERTICAL", bottom, top)
	end

	local showLabel = db.label
	self.claw:SetShown(showLabel)
	self.label:SetShown(showLabel)
	self.label:SetText("|cffd8262bPROWLING|r")
end

function Visual:Paint(a)
	self.veil:SetAlpha(a)
	for _, L in ipairs(lions) do L.eyes:SetAlpha(a * (self.eyeK or 1)) end
	for _, t in ipairs(shades) do
		t:SetAlpha(a)
		t:SetShown(a > 0)
	end
	for _, entry in ipairs(tinted) do
		local o, c = entry.orig, entry.color
		if o then
			entry.tex:SetVertexColor(
				o[1] + (o[1] * c[1] - o[1]) * a,
				o[2] + (o[2] * c[2] - o[2]) * a,
				o[3] + (o[3] * c[3] - o[3]) * a,
				o[4])
		end
	end
end

function Visual:Finish()
	self.veil:Hide()
	self.pulse:Stop()
	self.pulser:Hide()
	for _, L in ipairs(lions) do L.eyes:SetAlpha(0) end
	for _, t in ipairs(shades) do t:Hide() end
	for _, entry in ipairs(tinted) do
		local o = entry.orig
		if o then entry.tex:SetVertexColor(o[1], o[2], o[3], o[4]) end
		entry.orig = nil
	end
end

function Visual:SetActive(on, page, preview)
	if not self:Build() then return end
	local want = (on and db.fx) and 1 or 0

	if want == 1 then
		-- Remember each texture's own color the first time we darken it.
		for _, entry in ipairs(tinted) do
			if not entry.orig then entry.orig = { entry.tex:GetVertexColor() } end
		end
		self:Style(page)
		self.veil:Show()
		self.pulser:Show()
		if db.pulse then
			if not self.pulse:IsPlaying() then self.pulse:Play() end
		else
			self.pulse:Stop()
		end
	end

	-- Page number next to the bar follows the swap.
	local pn = self.bar.ActionBarPageNumber and self.bar.ActionBarPageNumber.Text
	if pn and not preview then pn:SetText((on and page and page > 0) and page or CurrentBarPage()) end

	if self.target ~= want or self.alpha ~= want then
		self.target = want
		self.driver:Show()
	end
end

---------------------------------------------------------------------------
-- Secure bar swap
---------------------------------------------------------------------------
local function OnStateChanged(on, page)
	prowling, prowlPage = on, page
	if not testing then Visual:SetActive(on, page) end
end

local function PushSettings(reapply)
	if not handler then return true end
	if InCombatLockdown() then
		pendingSecure = true
		return false
	end
	handler:SetAttribute("sp-page", db.page)
	handler:SetAttribute("sp-swap", db.swap and true or false)
	if reapply then
		SecureHandlerExecute(handler, [[ self:RunAttribute("sp-apply", self:GetAttribute("state-prowl") or "off") ]])
	end
	return true
end

local function SetupSecure()
	if secureReady then return true end
	if InCombatLockdown() then
		pendingSecure = true
		return false
	end
	if not _G.ActionButton1 then
		Print("couldn't find the main action bar buttons — is another bar addon replacing them?")
		return false
	end

	handler = CreateFrame("Frame", "ShadowProwlHandler", UIParent, "SecureHandlerStateTemplate")
	for i = 1, 12 do
		local b = _G["ActionButton" .. i]
		if b then SecureHandlerSetFrameRef(handler, "ab" .. i, b) end
	end
	handler.SP_OnState = function(_, state, page)
		OnStateChanged(state == "on", tonumber(page) or 0)
	end
	handler:SetAttribute("sp-apply", APPLY_SNIPPET)
	handler:SetAttribute("_onstate-prowl", [[ self:RunAttribute("sp-apply", newstate) ]])
	PushSettings(false)
	RegisterStateDriver(handler, "prowl", STATE_DRIVER)
	secureReady = true
	return true
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function OnOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end

local function Status()
	Print(("bar swap %s (page %d)  ·  shadow %s (shade %d%%, pulse %s, label %s)  ·  lions %s (%d%%)  ·  %s")
		:format(OnOff(db.swap), db.page, OnOff(db.fx), db.shade, OnOff(db.pulse), OnOff(db.label), OnOff(db.lions), db.lionSize,
			prowling and "|cffd8262bprowling now|r" or "not prowling"))
end

local function Help()
	Print("commands:")
	print("  /sprowl swap  — toggle the bar swap")
	print("  /sprowl page <1-10>  — page to show while prowling (now " .. db.page .. ")")
	print("  /sprowl fx  — toggle the shadow look")
	print("  /sprowl shade <0-80>  — how dark the icons get (now " .. db.shade .. ")")
	print("  /sprowl pulse  — toggle the breathing crimson glow")
	print("  /sprowl label  — toggle the PROWLING tag above the bar")
	print("  /sprowl lions  — toggle the black lion end caps")
	print("  /sprowl lionsize <50-300>  — lion size (now " .. db.lionSize .. "%)")
	print("  /sprowl lionpos <x> <y>  — nudge the lions (x+ = toward the bar; now " .. db.lionX .. " " .. db.lionY .. ")")
	print("  /sprowl test  — preview the look for 6 seconds")
	print("  /sprowl status")
end

local function Refresh(secure)
	if secure then
		if not PushSettings(true) then Print("in combat — will apply the moment combat ends.") end
	end
	if not testing then Visual:SetActive(prowling, prowlPage) end
end

SLASH_SHADOWPROWL1 = "/sprowl"
SLASH_SHADOWPROWL2 = "/shadowprowl"
SlashCmdList.SHADOWPROWL = function(msg)
	if not db then return end
	local cmd, arg = strtrim(strlower(msg or "")):match("^(%S*)%s*(.-)$")
	if cmd == "swap" then
		db.swap = not db.swap
		Print("bar swap " .. OnOff(db.swap))
		Refresh(true)
	elseif cmd == "page" then
		local n = tonumber(arg)
		if n and n >= 1 and n <= 10 and n == math.floor(n) then
			db.page = n
			Print("stealth page set to " .. n)
			Refresh(true)
		else
			Print("usage: /sprowl page <1-10>")
		end
	elseif cmd == "fx" then
		db.fx = not db.fx
		Print("shadow look " .. OnOff(db.fx))
		Refresh(false)
	elseif cmd == "shade" then
		local n = tonumber(arg)
		if n then
			db.shade = math.floor(math.max(0, math.min(80, n)))
			Print("icon shade " .. db.shade .. "%")
			Refresh(false)
		else
			Print("usage: /sprowl shade <0-80>")
		end
	elseif cmd == "pulse" then
		db.pulse = not db.pulse
		Print("pulse " .. OnOff(db.pulse))
		Refresh(false)
	elseif cmd == "label" then
		db.label = not db.label
		Print("label " .. OnOff(db.label))
		Refresh(false)
	elseif cmd == "lions" then
		db.lions = not db.lions
		Print("black lions " .. OnOff(db.lions))
		Visual:LayoutLions()
	elseif cmd == "lionsize" then
		local n = tonumber(arg)
		if n then
			db.lionSize = math.floor(math.max(50, math.min(300, n)))
			Print("lion size " .. db.lionSize .. "%")
			Visual:LayoutLions()
		else
			Print("usage: /sprowl lionsize <50-300>")
		end
	elseif cmd == "lionpos" then
		local x, y = arg:match("^(%-?%d+)%s+(%-?%d+)$")
		x, y = tonumber(x), tonumber(y)
		if x and y then
			db.lionX = math.max(-300, math.min(300, x))
			db.lionY = math.max(-300, math.min(300, y))
			Print(("lions nudged to %d, %d"):format(db.lionX, db.lionY))
			Visual:LayoutLions()
		else
			Print("usage: /sprowl lionpos <x> <y>   (e.g. /sprowl lionpos 10 -5; 0 0 resets)")
		end
	elseif cmd == "test" then
		if not Visual:Build() then return Print("main action bar not found.") end
		testing = true
		local fx = db.fx
		db.fx = true
		Visual:SetActive(true, db.page, true)
		db.fx = fx
		Print("previewing the prowl look (visuals only, bar not swapped)…")
		C_Timer.After(6, function()
			testing = false
			Visual:SetActive(prowling, prowlPage)
		end)
	elseif cmd == "status" then
		Status()
	else
		Help()
	end
end

---------------------------------------------------------------------------
-- Boot
---------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
boot:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		ShadowProwlDB = ShadowProwlDB or {}
		db = ShadowProwlDB
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then db[k] = v end
		end
	elseif event == "PLAYER_LOGIN" then
		local _, class = UnitClass("player")
		if class ~= "DRUID" then
			self:UnregisterAllEvents()
			return
		end
		Visual:Build()
		SetupSecure()
		C_Timer.After(1, function() Visual:LayoutLions() end)
	elseif event == "PLAYER_ENTERING_WORLD" or event == "EDIT_MODE_LAYOUTS_UPDATED" then
		if Visual.built then Visual:LayoutLions() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingSecure then
			pendingSecure = false
			if SetupSecure() then PushSettings(true) end
		end
	end
end)
