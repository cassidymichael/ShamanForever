-- Pressed: an icon lit while the key or mouse button for its spell is held

local ADDON, ns = ...
local E, MOD, S, W, SA = ns.Elements, ns.Modules, ns.Style, ns.Widgets, ns.StyleArt
local Spells = ns.Spells
local say, isSecret = ns.say, ns.isSecret

local PR = { name = "pressed" }
ns.Pressed = PR

local MIN_SHOWN, UNCHECKED, PUSH = 0.08, 10, 0.15

-- tell(id, key, on) at a spell's first press and its last release (key: its spell key, else its ID): the icons, below
local tell

local function spellOf(slot)
	if type(slot) ~= "number" or isSecret(slot) then return nil end
	local ok, kind, id, sub = ns.try("pressed action", GetActionInfo, slot)
	if not ok or isSecret(kind) or isSecret(id) then return nil end
	if kind == "spell" or (kind == "macro" and sub == "spell") then return id end
end

local function slotOf(button)
	if not button then return nil end
	local slot = button.action
	if slot == nil and button.GetAttribute then slot = button:GetAttribute("action") end
	return slot
end

-- Held presses by source (a button, or a slot's push): { source, spell, key, slot, at, ends, down, mouse }
local held = {}
-- slot -> when a down route last saw it, so UseAction's sight of the same press adds nothing
local recent = {}
local count = {}   -- spell key (an ID where the spell has none) -> holds open

local function hold(h)
	local k = h.key
	count[k] = (count[k] or 0) + 1
	if count[k] == 1 then tell(h.spell, k, true) end
end
local function unhold(h)
	local k = h.key
	local n = (count[k] or 1) - 1
	count[k] = n > 0 and n or nil
	if n <= 0 then tell(h.spell, k, false) end
end

local checker
local function check()
	local now = GetTime()
	for source, h in pairs(held) do
		if h.down and now >= h.at + MIN_SHOWN then
			local d = h.down(h)
			if d == false or (d == nil and now >= h.at + UNCHECKED) then h.ends = now end
		end
		if now >= h.ends then
			held[source] = nil
			unhold(h)
		end
	end
	if next(held) == nil then checker:Hide() end
end
checker = ns.ticker(0.1, check)

-- A tap shows MIN_SHOWN at least
local function release(source)
	local h = held[source]
	if not h then return end
	if h.slot then recent[h.slot] = GetTime() end
	if GetTime() - h.at >= MIN_SHOWN then
		held[source] = nil
		unhold(h)
	else
		h.ends = h.at + MIN_SHOWN
	end
end

-- The base key after any modifiers ("SHIFT--" is the minus key)
local function baseOf(key) return key:match("^.+%-(.+)$") or key end

-- A binding's keys still down: true or false; nil where a read came back secret
local function keyTest(cmd)
	if not cmd then return nil end
	local ok, k1, k2 = ns.try("pressed binding key", GetBindingKey, cmd)
	if not ok then return nil end
	local b1, b2 = k1 and baseOf(k1), k2 and baseOf(k2)
	if not (b1 or b2) then return nil end
	-- nil where the read is refused or secret, or for a name it can't read (a byte over 127): failure is an
	-- answer here, never noted (this runs each tick of a hold)
	local function isDown(b)
		if not b then return false end
		if b:find("[\128-\255]") then return nil end
		local read, v = pcall(IsKeyDown, b)
		if not read or isSecret(v) then return nil end
		return v == true
	end
	return function()
		local d1, d2 = isDown(b1), isDown(b2)
		if d1 or d2 then return true end
		if d1 == nil or d2 == nil then return nil end
		return false
	end
end

-- slot: the action slot it came from; length: a push's; down(h): the press still held; mouse: a click's button
local function press(source, spell, slot, length, down, mouse)
	if not spell then return end
	local old = held[source]
	if old then
		held[source] = nil
		unhold(old)
	end
	local now = GetTime()
	local h = { source = source, spell = spell, key = Spells.keyOf(spell) or spell, slot = slot, at = now,
		down = down, mouse = mouse, ends = down and math.huge or now + (length or UNCHECKED) }
	held[source] = h
	if slot then recent[slot] = now end
	hold(h)
	checker:Show()
	return h
end

-- Off everywhere, nothing is read or held: the hooks can't be taken off
local active = false
local function down(button, cmd)
	if not active then return end
	local slot = slotOf(button)
	press(button, spellOf(slot), slot, nil, keyTest(cmd))
end
local function up(button)
	if active then release(button) end
end

local function blizzardButton(id) return GetActionButtonForID and GetActionButtonForID(id) end
local function multiButton(bar, id) return _G[tostring(bar) .. "Button" .. tostring(id)] end
local MULTIBAR_BINDING = { MultiBarBottomLeft = "MULTIACTIONBAR1BUTTON", MultiBarBottomRight = "MULTIACTIONBAR2BUTTON",
	MultiBarRight = "MULTIACTIONBAR3BUTTON", MultiBarLeft = "MULTIACTIONBAR4BUTTON", MultiBar5 = "MULTIACTIONBAR5BUTTON",
	MultiBar6 = "MULTIACTIONBAR6BUTTON", MultiBar7 = "MULTIACTIONBAR7BUTTON" }
local function multiCommand(bar, id)
	local prefix = MULTIBAR_BINDING[bar]
	return prefix and prefix .. tostring(id) or nil
end

-- Buttons a key clicks: every ordinary key with every modifier is tried, as a key bound straight to a click need be
-- in no binding list
local MODS = { "", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-" }
local BASES = { "ESCAPE", "TAB", "CAPSLOCK", "SPACE", "ENTER", "BACKSPACE", "INSERT", "DELETE", "HOME", "END", "PAGEUP",
	"PAGEDOWN", "UP", "DOWN", "LEFT", "RIGHT", "`", "-", "=", "[", "]", "\\", ";", "'", ",", ".", "/",
	"NUMPADPLUS", "NUMPADMINUS", "NUMPADMULTIPLY", "NUMPADDIVIDE", "NUMPADDECIMAL", "NUMLOCK",
	"MOUSEWHEELUP", "MOUSEWHEELDOWN" }
for c = string.byte("A"), string.byte("Z") do BASES[#BASES + 1] = string.char(c) end
for i = 0, 9 do
	BASES[#BASES + 1] = tostring(i)
	BASES[#BASES + 1] = "NUMPAD" .. i
end
for i = 1, 12 do BASES[#BASES + 1] = "F" .. i end
for i = 3, 12 do BASES[#BASES + 1] = "BUTTON" .. i end

local candidates   -- every key tried, made at the first scan: { key, base, key, base, ... }
local listed = {}   -- those keys as a set
local clicked = {}   -- button -> hooked
local refused = {}   -- a frame a key clicks that took no hook
local keysOf = {}    -- button -> { base key = true }, as the last scan read them
local scans = 0

-- One of the button's keys or its mouse button still down; nil where a read came back secret
local MOUSE = { LeftButton = true, RightButton = true, MiddleButton = true, Button4 = true, Button5 = true }
local function clickHeld(h)
	local unknown = false
	local keys = keysOf[h.source]
	if keys then
		for base in pairs(keys) do
			-- Runs each tick of a hold: a key name the read refuses is an answer, never noted
			local ok, v = pcall(IsKeyDown, base)
			if not ok or isSecret(v) then unknown = true elseif v then return true end
		end
	end
	if h.mouse then
		local v = IsMouseButtonDown(h.mouse)
		if isSecret(v) then unknown = true elseif v then return true end
	end
	if unknown then return nil end
	return false
end

-- As the secure code reads it at a click: the modifier's and the mouse button's own first, a parent's under useparent
local function attribute(button, name, mouseButton)
	if SecureButton_GetModifiedAttribute then
		local ok, v = ns.try("pressed attribute", SecureButton_GetModifiedAttribute, button, name, mouseButton)
		if ok and not isSecret(v) then return v end
		return nil
	end
	return button:GetAttribute(name)
end

-- The spell a click is for, and its action slot where it has one; a button with no type is no action button
local function clickSpell(button, mouseButton)
	local kind = attribute(button, "type", mouseButton)
	if isSecret(kind) then return nil end
	if kind == "action" then
		local slot
		if button.CalculateAction then
			local ok, v = ns.try("pressed slot", button.CalculateAction, button, mouseButton)
			if ok then slot = v end
		end
		if slot == nil then slot = attribute(button, "action", mouseButton) end
		if slot == nil then slot = slotOf(button) end
		return spellOf(slot), slot
	elseif kind == "spell" then
		local spell = attribute(button, "spell", mouseButton)
		if type(spell) == "number" then return spell end
		if type(spell) == "string" and C_Spell and C_Spell.GetSpellInfo then
			local ok, info = ns.try("pressed spell", C_Spell.GetSpellInfo, spell)
			local id = ok and type(info) == "table" and info.spellID
			if type(id) == "number" and not isSecret(id) then return id end
		end
	elseif kind == "macro" and GetMacroSpell then
		local macro = attribute(button, "macro", mouseButton)
		if macro ~= nil then
			local ok, id = ns.try("pressed macro", GetMacroSpell, macro)
			if ok and type(id) == "number" and not isSecret(id) then return id end
		end
	end
end

-- Our own buttons' clicks that cast nothing (PR.own's skip)
local skips = {}
local function postClick(self, mouseButton, isDown)
	if not active then return end
	local skip = skips[self]
	if skip and skip(self, mouseButton) then return end
	if isDown then
		local spell, slot = clickSpell(self, mouseButton)
		local h = press(self, spell, slot, nil, clickHeld, MOUSE[mouseButton] and mouseButton or nil)
		-- Nothing of its own reads down at its down (a key no scan found, the wheel): held to its up edge
		if h and clickHeld(h) ~= true then
			h.down = nil
			h.ends = h.at + UNCHECKED
		end
	elseif held[self] then
		release(self)
	else
		-- Hears only the release: an action slot's push came from UseAction inside this click
		local spell, slot = clickSpell(self, mouseButton)
		if spell and not slot then press(self, spell, nil, PUSH) end
	end
end

local function hookClick(button)
	if clicked[button] then return true end
	if refused[button] or type(button) ~= "table" or type(button.HookScript) ~= "function"
		or type(button.GetAttribute) ~= "function" then
		return false
	end
	if button.IsForbidden and button:IsForbidden() then return false end
	-- Something a key clicks that is no button has no PostClick: the answer, never tried again
	if pcall(button.HookScript, button, "PostClick", postClick) then
		clicked[button] = true
		return true
	end
	refused[button] = true
	return false
end

local function tryKey(key, base)
	local ok, action = ns.try("pressed binding", GetBindingAction, key, true)
	if not ok or type(action) ~= "string" or isSecret(action) then return end
	local name = action:match("^CLICK ([^:]+):")
	local button = name and _G[name]
	if not button or not hookClick(button) then return end
	local keys = keysOf[button]
	if not keys then
		keys = {}
		keysOf[button] = keys
	end
	keys[base] = true
end

-- EllesmereUI moves its keys between Blizzard's commands and its own buttons at each page change, in combat too
local euiNames
local function scanNamed()
	if not euiNames then
		euiNames = {}
		for slot = 1, 180 do euiNames[slot] = "EABButton" .. slot end
	end
	for slot = 1, 180 do
		local b = _G[euiNames[slot]]
		if b then hookClick(b) end
	end
end

local function tryListed(_, _, ...)
	for n = 1, select("#", ...) do
		local key = select(n, ...)
		if type(key) == "string" and key ~= "" and not listed[key] then tryKey(key, baseOf(key)) end
	end
end

-- Our own buttons, hooked as they are made, out of combat; skip(button, mouseButton): true for a click that casts
-- nothing (its secure snippet stops it)
local own = {}
local function hookOwn()
	for _, b in ipairs(own) do hookClick(b) end
end
function PR.own(button, skip)
	table.insert(own, button)
	skips[button] = skip
	if not ns.inCombat() then hookClick(button) end
end

-- Hooks are added out of combat only: a scan asked for in a fight runs at its end
local scanDue = false
local function scan()
	if ns.inCombat() or not active then
		scanDue = true
		return
	end
	scanDue = false
	if not GetBindingAction then return end
	if not candidates then
		candidates = {}
		for _, base in ipairs(BASES) do
			for _, mod in ipairs(MODS) do
				candidates[#candidates + 1] = mod .. base
				candidates[#candidates + 1] = base
				listed[mod .. base] = true
			end
		end
	end
	for _, keys in pairs(keysOf) do wipe(keys) end
	scans = scans + 1
	for i = 1, #candidates, 2 do tryKey(candidates[i], candidates[i + 1]) end
	local n = GetNumBindings and GetBinding and GetNumBindings()
	for i = 1, type(n) == "number" and n or 0 do tryListed(GetBinding(i)) end
	scanNamed()
	hookOwn()
end

-- A scan a moment from now, however often it is asked for (a bar addon binds a hundred keys at once)
local wait = 0
local soon = ns.ticker(1, function(self)
	wait = wait - 1
	if wait > 0 then return end
	self:Hide()
	scan()
end)
local function scanSoon(seconds)
	wait = math.max(wait, seconds)
	soon:Show()
end

-- Started by the first layout that finds Pressed on somewhere: none of it while it is off everywhere
local started = false
local function start()
	if started then return end
	started = true
	if ActionButtonDown then
		hooksecurefunc("ActionButtonDown", function(id) down(blizzardButton(id), "ACTIONBUTTON" .. tostring(id)) end)
		hooksecurefunc("ActionButtonUp", function(id) up(blizzardButton(id)) end)
	end
	if MultiActionButtonDown then
		hooksecurefunc("MultiActionButtonDown", function(bar, id) down(multiButton(bar, id), multiCommand(bar, id)) end)
		hooksecurefunc("MultiActionButtonUp", function(bar, id) up(multiButton(bar, id)) end)
	end
	-- A press no down route saw, as a short push
	hooksecurefunc("UseAction", function(slot)
		if not active or type(slot) ~= "number" or isSecret(slot) then return end
		local seen = recent[slot]
		if seen and GetTime() - seen < 0.5 then return end
		for _, h in pairs(held) do
			if h.slot == slot then return end
		end
		press(slot, spellOf(slot), slot, PUSH)
	end)
	-- A bar addon may build and bind its buttons after us: read again after each world entry and binding change
	local ev = CreateFrame("Frame")
	ns.registerEvent(ev, "PLAYER_ENTERING_WORLD")
	ns.registerEvent(ev, "UPDATE_BINDINGS")
	ev:SetScript("OnEvent", function(_, event)
		if event == "UPDATE_BINDINGS" then scanSoon(1) return end
		scan()
		scanSoon(3)
	end)
	scan()
	scanSoon(3)
end
ns.onCombatEnd(function()
	hookOwn()
	if scanDue then scan() end
end)
-- Switched on (started the first time), or off: every hold dropped
local function setActive(on)
	if on == active then return end
	active = on
	if on then
		if not started then start() elseif scanDue then scan() end
		return
	end
	for source, h in pairs(held) do
		held[source] = nil
		unhold(h)
	end
	checker:Hide()
end

-- What the tracker found, for /sf debug
local function found()
	local bound, keyCount, unbound = 0, 0, 0
	for button in pairs(clicked) do
		local n = 0
		for _ in pairs(keysOf[button] or {}) do n = n + 1 end
		if n > 0 then bound = bound + 1 else unbound = unbound + 1 end
		keyCount = keyCount + n
	end
	local holding = 0
	for _ in pairs(held) do holding = holding + 1 end
	return bound, keyCount, unbound, scans, holding
end

-- The Pressed part
local USES = { "global", "on", "off" }
PR.USES = USES

S.addField("pressed", "look", { name = "Pressed style", where = "Global settings > Pressed style" })
S.addLook("pressed", "none", { name = "None" })
S.addLook("pressed", "edge", { name = "Edge glow", uses = { color = true, strength = true } })
S.addLook("pressed", "blizzard", { name = "Blizzard's", art = { atlas = "UI-HUD-ActionBar-IconFrame-Down" } })
S.addLook("pressed", "classic", { name = "Classic", art = { file = "Interface\\Buttons\\UI-Quickslot-Depress" } })
S.addLook("pressed", "solid", { name = "Solid colour", uses = { color = true, strength = true } })
S.addLook("pressed", "border", { name = "Border", uses = { color = true, size = true } })
local EDGE = "Interface\\AddOns\\" .. ADDON .. "\\Art\\Looks\\Pressed-Edge"
local CLASSIC = S.look("pressed", "classic").art.file

function PR.globalOn()
	local db = ns.Profiles.getDB()
	local g = db and db.pressed
	return not (type(g) == "table" and g.on == false)
end
function PR.setGlobalOn(v)
	local db = ns.Profiles.getDB()
	if not db then return end
	if type(db.pressed) ~= "table" then db.pressed = S.global("pressed") end
	db.pressed.on = v and true or false
end
-- An element's or a bar's use: global | on | off
local function useOn(use)
	if use == "on" then return true end
	if use == "off" then return false end
	return PR.globalOn()
end
PR.useOn = useOn

-- Its look on host over its picture pic, in the picture's shape: a texture and four lines in a frame under parent
local function make(host, pic, parent)
	local f = CreateFrame("Frame", nil, parent)
	local v = { frame = f, tex = f:CreateTexture(nil, "OVERLAY"), lines = {}, used = {} }
	v.tex:Hide()
	SA.maskOver(host, v.tex, pic)
	for i = 1, 4 do
		local l = f:CreateTexture(nil, "OVERLAY")
		l:Hide()
		SA.maskOver(host, l, pic)
		v.lines[i] = l
	end
	f:SetAllPoints(host)
	f:Hide()
	host.pressedFx = v
	return v
end

-- Drawn in style s: v.used, the textures the look shows (they stay shown, the frame showing them)
local function paint(v, host, s)
	local look = S.look("pressed", s.look)
	local key, c = look and look.key or "none", s.color
	local d = SA.pictureInset(host)
	local tex, used = v.tex, v.used
	wipe(used)
	tex:Hide()
	tex:ClearAllPoints()
	tex:SetPoint("TOPLEFT", host, "TOPLEFT", d, -d)
	tex:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -d, d)
	tex:SetVertexColor(1, 1, 1, 1)
	for _, l in ipairs(v.lines) do l:Hide() end
	if key == "edge" then
		tex:SetTexture(EDGE)
		tex:SetVertexColor(c[1], c[2], c[3], s.strength)
		used[1] = tex
	elseif key == "solid" then
		tex:SetColorTexture(c[1], c[2], c[3], s.strength)
		used[1] = tex
	elseif look and look.art then
		local atlas = look.art.atlas
		if atlas and SA.hasAtlas(atlas) then tex:SetAtlas(atlas) else tex:SetTexture(look.art.file or CLASSIC) end
		used[1] = tex
	elseif key == "border" then
		local px, l = W.linePx(host, s.size), v.lines
		l[1]:SetPoint("TOPLEFT", host, "TOPLEFT", d, -d); l[1]:SetPoint("TOPRIGHT", host, "TOPRIGHT", -d, -d)
		l[1]:SetHeight(px)
		l[2]:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", d, d); l[2]:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -d, d)
		l[2]:SetHeight(px)
		l[3]:SetPoint("TOPLEFT", host, "TOPLEFT", d, -d - px); l[3]:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", d, d + px)
		l[3]:SetWidth(px)
		l[4]:SetPoint("TOPRIGHT", host, "TOPRIGHT", -d, -d - px)
		l[4]:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -d, d + px)
		l[4]:SetWidth(px)
		for i, t in ipairs(l) do
			t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
			used[i] = t
		end
	end
	for _, t in ipairs(used) do t:Show() end
end
local function setLit(v, on) v.frame:SetShown(on) end

-- Watches: an element's (frame, keys; cover, aboveText and shownOn where an aura button covers it), a bar's
local WATCHES, HAS = {}, {}
function PR.watch(key, w)
	w.key, w.lit, w.n = key, {}, 0
	w.host, w.pic = w.frame, w.frame.tex
	-- Faded with Idle, moved with a pop
	w.parent = w.frame.idleLayer or w.frame
	HAS[key] = true
	table.insert(WATCHES, w)
	return w
end
function PR.watchRow(def, cover, aboveText, shownOn)
	return PR.watch(def.key, { frame = def.frame, keys = { [def.spellKey] = true }, cover = cover,
		aboveText = aboveText, shownOn = shownOn })
end
function PR.follow(w)
	w.lit, w.n = {}, 0
	w.parent = w.parent or w.host
	table.insert(WATCHES, w)
	return w
end
function PR.has(key) return HAS[key] == true end
function PR.on(key) return HAS[key] == true and useOn(E.setting(key, "pressed", "use")) end

local function wanted(w)
	if w.isOn then return w.isOn() and w.enabled() and true or false end
	return PR.on(w.key) and E.inUse(w.key)
end
local function matches(w, id, key)
	if w.matches then return w.matches(id, key) end
	return w.keys[key] == true
end

-- Over Blizzard's aura button: the cast states' cover, with the icon's look on a plain clip look, one open at a time
local previewing = false
local function gate(w, invert, parent)
	local o = w.cover
	local site = "pressed " .. (invert and "cover " or "icon ") .. w.key
	local g
	g = W.makeClipLook(w.frame, { key = w.key, owner = w.key, invert = invert, glowOnly = true, noGlow = true,
		parent = parent, sensorParent = o.sensorParent or o.parent, unit = o.unit,
		needUnit = invert and o.needUnit or nil, filter = o.filter, ids = o.ids, candidates = o.candidates,
		agrees = invert and o.slot and function() return o.slot.applied ~= nil and o.slot.applied == g.applied end
			or nil,
		sites = { container = site, style = site .. " style", filter = site .. " filter" } })
	return g
end
-- Out of combat: made, attached and pointed while it is on, else detached and pointed at no unit
local function styleCover(w)
	if ns.inCombat() then return end
	local o = w.cover
	if not wanted(w) then
		if w.attached then
			w.attached = false
			for _, g in ipairs(w.gates) do
				o.detach(g)
				g:want(false)
				g:follow("none")
			end
		end
		return
	end
	if not w.gates then
		local f = w.frame
		w.gates = { gate(w, true, o.parent) }
		if not o.opaque then w.gates[2] = gate(w, false, w.shownOn or f.idleLayer or f) end
		w.cv = make(f, f.tex, w.gates[1].look)
		f.pressedCover = w.cv
		w.v = make(f, f.tex, w.gates[2] and w.gates[2].look or w.parent)
	end
	if not w.attached then
		w.attached = true
		local unit = type(o.unit) == "function" and o.unit() or o.unit or "player"
		for _, g in ipairs(w.gates) do
			o.attach(g)
			g:follow(unit)
		end
	end
	local text = w.frame.textFrame:GetFrameLevel()
	-- Over the button, its count and countdown too, as No mana's cover is; the icon's under the button
	local over = text + (o.level or 10)
	local under = w.aboveText and text + w.aboveText or w.frame:GetFrameLevel() + W.LEVELS.pressed
	w.gates[1]:setLevel(over)
	w.cv.frame:SetFrameLevel(over + 1)
	if w.gates[2] then w.gates[2]:setLevel(under) end
	w.v.frame:SetFrameLevel(under)
	for _, g in ipairs(w.gates) do
		g:setup()
		g:style()
		g:want(not previewing and (o.shown == nil or o.shown()))
	end
end

local function restyle(w)
	local s = S.get(w.owner or w.key, "pressed")
	local lit = w.n > 0 and wanted(w)
	for _, v in ipairs({ w.v or false, w.cv or false }) do
		if v then
			if not w.cover then
				v.frame:SetFrameLevel(w.level and w.level() or w.frame:GetFrameLevel() + W.LEVELS.pressed)
			end
			paint(v, w.host, s)
			setLit(v, lit)
		end
	end
end

local function light(w, on)
	if w.v then setLit(w.v, on)
	elseif on and not w.cover then
		w.v = make(w.host, w.pic, w.parent)
		restyle(w)
	end
	if w.cv then setLit(w.cv, on) end
end
local function lightAll(id, key, on)
	for _, w in ipairs(WATCHES) do
		if on then
			if not w.lit[key] and matches(w, id, key) and wanted(w) then
				w.lit[key] = true
				w.n = w.n + 1
				if w.n == 1 then light(w, true) end
			end
		elseif w.lit[key] then
			w.lit[key] = nil
			w.n = w.n - 1
			if w.n == 0 then light(w, false) end
		end
	end
end
-- Run from the game's hooks: an error is noted once a site, never repeated per press
function tell(id, key, on) ns.try("pressed draw", lightAll, id, key, on) end

-- The tracker starts once something is on
local function sync()
	for _, w in ipairs(WATCHES) do
		if wanted(w) then return setActive(true) end
	end
	setActive(false)
end
-- Each look is made ahead, out of combat, once it is on
local function relayout(w)
	if w.cover then styleCover(w)
	elseif not w.v and not ns.inCombat() and wanted(w) then w.v = make(w.host, w.pic, w.parent) end
	restyle(w)
end
function PR.applyLayout()
	sync()
	for _, w in ipairs(WATCHES) do relayout(w) end
end
PR.afterGroups = PR.applyLayout
-- A bar's own settings changed
function PR.restyle(owner)
	sync()
	for _, w in ipairs(WATCHES) do
		if w.owner == owner then relayout(w) end
	end
end
-- A cover switched on in combat is made now
ns.onCombatEnd(function()
	for _, w in ipairs(WATCHES) do
		if w.cover then relayout(w) end
	end
end)
-- The preview's stand-in takes the element's place
function PR.onPreview(on)
	previewing = on
	for _, w in ipairs(WATCHES) do
		local o = w.cover
		for _, g in ipairs(w.attached and w.gates or {}) do g:want(not on and (o.shown == nil or o.shown())) end
	end
end

-- On a preview icon or a style tile, in style s while shown, at lvl (else as on the HUD's icons)
function PR.paint(host, pic, s, shown, lvl)
	local v = host.pressedFx
	if not shown then
		if v then setLit(v, false) end
		return
	end
	v = v or make(host, pic or host.tex, host)
	v.frame:SetFrameLevel(lvl or host:GetFrameLevel() + W.LEVELS.pressed)
	paint(v, host, s)
	setLit(v, true)
end
function PR.hide(host)
	if host.pressedFx then setLit(host.pressedFx, false) end
end
-- An element's preview, as the player's settings have it
function PR.preview(ic, key, shown)
	PR.paint(ic, ic.tex, S.get(key, "pressed"), shown and PR.on(key))
end

-- Cooldown and buff rows with the flag pressed
ns.registerPart("pressed", {
	kinds = { cooldown = {}, buff = {} },
	defaults = { pressed = { use = "global" } },
	choices = { pressed = { use = USES } },
	page = { cast = { pressed = true } },
	preview = {
		states = { { "pressed", "Pressed", 92 } },
		render = function(ic, st, def) PR.preview(ic, def.key, st == "pressed") end,
	},
})

function PR.debug()
	local on, lit = 0, 0
	for _, w in ipairs(WATCHES) do
		if wanted(w) then on = on + 1 end
		if w.n > 0 then lit = lit + 1 end
	end
	say("pressed: Global %s, %d of %d elements and totem bar buttons on, %d shown now",
		PR.globalOn() and "on" or "off", on, #WATCHES, lit)
	for _, w in ipairs(WATCHES) do
		if w.attached then
			say("pressed over %s's aura button: %s; its icon: %s", w.key, w.gates[1]:describe(),
				w.gates[2] and w.gates[2]:describe() or "no gate (the button is opaque)")
		end
	end
	if not started then say("pressed: not started (off everywhere)") return end
	say("pressed: %d buttons clicked by %d keys, found from the key bindings; %d more hooked with no key now; "
		.. "%d scans; %d presses held", found())
end

MOD.register(PR)
