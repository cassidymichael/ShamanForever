-- Totem bar
-- Every click is a secure button set up out of combat, so it works in combat (slot buttons, pickers
-- opened by a secure header's snippets, "multispell" popout buttons: spell 0 is "No totem"). Anything
-- that shows, hides or moves one waits for combat's end; what the player sees is plain frames over them.
-- Verbs: apply (settings changed), layout (out of combat), refresh (read the slots), draw (ten times a second).
-- In combat a slot's totem is secret: its icon goes straight to SetTexture, timers and warnings take the
-- slot's duration object, and which totem it is comes from our own casts (ns.Totems).

local _, ns = ...
local W = ns.Widgets
local E, MOD, Bars, P = ns.Elements, ns.Modules, ns.Bars, ns.Profiles
local PR = ns.Pressed

local TB = { name = "totem bar" }
ns.TotemBar = TB

local ELEMENTS = { "earth", "fire", "water", "air" }
local SLOT = { fire = 1, earth = 2, water = 3, air = 4 }
local NAME = { earth = "Earth", fire = "Fire", water = "Water", air = "Air" }
TB.ELEMENTS, TB.NAME, TB.SLOT = ELEMENTS, NAME, SLOT
-- Each slot's icon where the client gives none
local TOTEM_ICON = { earth = 136098, fire = 135825, water = 135127, air = 136114 }
TB.TOTEM_ICON = TOTEM_ICON

TB.DEFAULTS = {
	mode = "everything",   -- blizzard | active | everything
	point = "CENTER", x = -353, y = -182,
	scale = 1,
	alpha = 1,
	-- always | active (in combat or a totem down) | combat | target (in combat or with an enemy target)
	show = "always",
	fadeAfter = 0,   -- seconds it stays once combat ends (0: none)
	order = { "fire", "earth", "water", "air" },
	hidden = {},
	dir = "row",
	pop = "up",   -- up | down (row), right | left (column)
	spacing = 2,
	-- The Buttons settings apply only in Everything
	cast = true,
	arrows = true,
	arrowSize = 20,
	tips = "ooc",   -- always | ooc | never
	keys = false,
	keySize = 13,
	keyX = 0, keyY = 0,
	keyColor = { 0.85, 0.85, 0.85, 1 },
	call = true,
	recall = true,
	setSwitch = "popout",   -- popout | cycle
	setHover = true,
	setNumber = true,
	extras = "after",   -- ends | before | after the slots
	extrasScale = 0.8,
	extrasGap = 8,   -- pixels from the slots to Call and Recall
	extrasSpacing = 2,   -- between Call and Recall on one side
	sizeFollow = true,
	empty = "pick",   -- pick | frame | blank
	idleGrey = false,
	idleAlpha = 0.35,
	offPick = true,
	badgeSide = "auto",   -- auto (away from the pickers) | above | below | left | right
	badgeSize = 0.45,
	badgeAlpha = 0.75,
	badgeSat = 0.5,
	badgeX = 0, badgeY = 0,
	-- The element settings' shapes (_Profiles). expire.secs: before the end (0: off); expire.over:
	-- totem -> seconds, instead of secs, keyed by the client's rank-less spell name (cfg() fills the
	-- defaults in the client's language)
	expire = { secs = 10, grey = false, ring = false, fade = true, glow = false, over = {} },
	ended = { pop = true, sound = "none" },
	killed = { flash = true, pop = true, glow = true, mark = true },
	mana = { on = true },   -- a slot's pick it can't pay for, in Global's style for it
	pressed = { use = "global" },   -- global | on | off: lit while its spell is held, its own style beside
	range = true,
	rangeHeight = 7,
	rangeOut = { 0.9, 0.12, 0.08, 0.8 },
	rangeShow = "out",   -- out | both: out of range only, or in range too
	rangeInColor = { 0.2, 0.8, 0.25, 0.8 },
	rangeShape = "strip",   -- strip | dot | none
	rangeGrey = false,   -- the whole icon greyed while out of range, with the mark or alone
	rangeDotSize = 12,   -- screen pixels
	rangeDotX = 0, rangeDotY = 0,   -- from the dot's place, kept in or beside the icon
	rangePlace = "in",   -- in | out (beside the icon)
	rangeGap = 3,   -- beside: from what's inside it
	rangeOrder = "after",   -- beside: the mark after (past) the time bar, or before it
	pickHover = true,
	pickAway = true,   -- without hover: a click on the world closes an open picker, and is taken by it
	dropWith = "shift",   -- shift | alt | ctrl | off: the key that makes a click in a picker drop the totem
	skin = "default",
	pixelTray = true,
	pixelEdge = 1,
	stonePlinth = "normal",   -- slim | normal | grand
	stoneExtrasScale = 1,
	barPlace = "in",   -- in | out
}

local isSecret = ns.isSecret

-- { min, max, step, soft = { low, high } }: clamped as the settings load; the page's sliders, their bar over soft
local EXPIRE_SECS = { 0, 30, 1 }
local RANGES = {
	scale = { 0.5, 3, 0.05 }, alpha = { 0.1, 1, 0.05 }, spacing = { -500, 500, 1, soft = { -10, 20 } },
	size = { 24, 96, 1 },
	arrowSize = { 8, 32, 1 }, extrasScale = { 0.5, 1.5, 0.05 }, stoneExtrasScale = { 0.5, 1.5, 0.05 },
	extrasGap = { -500, 500, 1, soft = { -10, 30 } }, extrasSpacing = { -500, 500, 1, soft = { -10, 20 } },
	idleAlpha = { 0.1, 1, 0.05 }, badgeSize = { 0.25, 0.8, 0.05 }, badgeAlpha = { 0.1, 1, 0.05 },
	badgeSat = { 0, 1, 0.05 }, badgeX = { -500, 500, 1, soft = { -30, 30 } },
	badgeY = { -500, 500, 1, soft = { -30, 30 } }, rangeHeight = { 1, 12, 1 },
	rangeGap = { 0, 500, 1, soft = { 0, 20 } }, rangeDotSize = { 3, 30, 1 }, rangeDotX = { -48, 48, 1 },
	rangeDotY = { -48, 48, 1 },
	fadeAfter = { 0, 10, 1 }, keySize = { 6, 30, 1 }, keyX = { -500, 500, 1, soft = { -20, 20 } },
	keyY = { -500, 500, 1, soft = { -20, 20 } },
	pixelEdge = { 1, 4, 1 },
	expire = { secs = EXPIRE_SECS },
}
TB.RANGES = RANGES
local CHOICES = { mode = { "blizzard", "active", "everything" }, show = { "always", "active", "combat", "target" },
	barPlace = { "in", "out" }, setSwitch = { "popout", "cycle" }, stonePlinth = { "slim", "normal", "grand" },
	rangeShow = { "out", "both" }, rangeShape = { "strip", "dot", "none" }, rangePlace = { "in", "out" },
	rangeOrder = { "after", "before" }, badgeSide = { "auto", "above", "below", "left", "right" },
	dropWith = { "shift", "alt", "ctrl", "off" }, pressed = { use = PR.USES } }
local function clamp(v, r) return math.min(math.max(v, r[1]), r[2]) end

local EXPIRE_OVER = { earthbind = 5, stoneclaw = 5, manaTide = 3 }

function TB.overDefaults()
	local out = {}
	for key, secs in pairs(EXPIRE_OVER) do out[ns.Spells.name(key)] = secs end
	return out
end

function TB.overChanged(over)
	local seen = {}
	for key, secs in pairs(EXPIRE_OVER) do
		local name = ns.Spells.name(key)
		if over[name] ~= secs then return true end
		seen[name] = true
	end
	for name in pairs(over) do
		if not seen[name] then return true end
	end
	return false
end

-- What the profile's cleaning can't declare, once per saved table
local cfgTable
local function cfg()
	local t = P.getDB().totemBar
	if t ~= cfgTable then
		if type(t.expire) ~= "table" then t.expire = {} end
		if type(t.expire.over) ~= "table" then t.expire.over = TB.overDefaults() end
		P.fillParts(t, TB.DEFAULTS)
		if not ns.POINTS[t.point] then t.point, t.x, t.y = TB.DEFAULTS.point, TB.DEFAULTS.x, TB.DEFAULTS.y end
		local seen, order = {}, {}
		for _, el in ipairs(t.order) do
			if SLOT[el] and not seen[el] then seen[el] = true; table.insert(order, el) end
		end
		for _, el in ipairs(ELEMENTS) do if not seen[el] then table.insert(order, el) end end
		t.order = order
		local over = t.expire.over
		for name, v in pairs(over) do
			if type(name) ~= "string" or type(v) ~= "number" or v ~= v then over[name] = nil
			else over[name] = clamp(v, EXPIRE_SECS) end
		end
		if type(t.size) ~= "number" then t.size = nil end
		cfgTable = t
	end
	return t
end
TB.cfg = cfg

-- Only the class gets the bar: other classes leave Blizzard's frames alone
local function barOn() return ns.isClass() and cfg().mode ~= "blizzard" end
local function feat(key) local c = cfg(); return barOn() and c.mode == "everything" and c[key] or false end
TB.barOn, TB.feat = barOn, feat
-- No tooltips by the player's choice, and none while off (the bar may be there, invisible, in combat)
local function noTips()
	local c = cfg()
	return ns.isOff() or c.tips == "never" or (c.tips == "ooc" and InCombatLockdown())
end

-- The player's settings, or the theme's where it owns one
local effective = setmetatable({}, { __index = function(_, k)
	local v = TB.skin.owned(k)
	if v ~= nil then return v end
	return cfg()[k]
end })
function TB.eff() return effective end

local function look()
	local c, db = cfg(), P.getDB()
	local border = TB.skin.border() or E.borderFor("totembar")
	return (not c.sizeFollow and c.size) or db.iconSize, border, TB.skin.extrasBorder() or border
end
function TB.setSizeFollow(follow)
	local c = cfg()
	if not follow and not c.size then c.size = P.getDB().iconSize end
	c.sizeFollow = follow
end

-- Totem sets (ns.TotemSets): the bar uses one at a time
local TS = ns.TotemSets
local SET_CALL = TS.CALLS

local function multiAction(slot, set)
	local ok, bar = ns.try("totem bar: multi-cast page", C_ActionBar.GetMultiCastBarIndex)
	if not ok or type(bar) ~= "number" or isSecret(bar) then bar = 12 end
	return (bar - 1) * 12 + ((set or TS.active()) - 1) * 4 + slot
end
TB.actionFor = multiAction

-- Geometry, shared with the options' preview of the bar
local POP_STEP = 3
TB.POP_FILL = { 0, 0, 0, 0.72 }

function TB.along(n, size, px)
	local c = TB.eff()
	local before, after = TB.extraSides()
	local function round(v) return px and W.roundPx(v, px) or math.floor(v + 0.5) end
	local esz, gap, extraGap, pair = round(size * c.extrasScale), c.spacing, c.extrasGap, c.extrasSpacing
	local own, ownExtra = TB.skin.spacing(size)
	if own then gap, extraGap, pair = own, ownExtra, own end
	if px then gap, extraGap, pair = round(gap), round(extraGap), round(pair) end
	local list, long = {}, 0
	local function put(key, space, sz, extra)
		if #list > 0 then long = long + space end
		table.insert(list, { key = key, offset = long, size = sz, extra = extra })
		long = long + sz
	end
	for _, k in ipairs(before) do put(k, pair, esz, true) end
	for i = 1, n do put(i, i == 1 and extraGap or gap, size) end
	for i, k in ipairs(after) do put(k, i == 1 and extraGap or pair, esz, true) end
	-- Negative spacing overlaps buttons: the bar spans them all
	local lo, hi = 0, 0
	for _, it in ipairs(list) do
		lo = math.min(lo, it.offset)
		hi = math.max(hi, it.offset + it.size)
	end
	if lo < 0 then for _, it in ipairs(list) do it.offset = it.offset - lo end end
	local line = (#before + #after > 0) and math.max(size, esz) or size
	return list, math.max(hi - lo, size), line
end

function TB.popButtonSize(size) return math.floor(size * 0.8 + 0.5) end
local function popDims(psz)
	local first, last, gap, thick = TB.skin.popMetrics(psz)
	if first then return first, last, gap, thick end
	return POP_STEP, POP_STEP, POP_STEP, psz + 2 * POP_STEP
end
function TB.popLength(n, psz)
	local first, last, gap = popDims(psz)
	return first + last + n * psz + (n - 1) * gap
end
function TB.placePopout(pop, anchor, n, psz)
	local c = TB.eff()
	local len, tab = TB.popLength(n, psz), c.arrowSize
	local thick = select(4, popDims(psz))
	pop:ClearAllPoints()
	if c.pop == "up" then pop:SetSize(thick, len); pop:SetPoint("BOTTOM", anchor, "TOP", 0, tab + 4)
	elseif c.pop == "down" then pop:SetSize(thick, len); pop:SetPoint("TOP", anchor, "BOTTOM", 0, -tab - 4)
	elseif c.pop == "right" then pop:SetSize(len, thick); pop:SetPoint("LEFT", anchor, "RIGHT", tab + 4, 0)
	else pop:SetSize(len, thick); pop:SetPoint("RIGHT", anchor, "LEFT", -tab - 4, 0) end
end
function TB.placePopButton(b, pop, i, psz)
	local c = TB.eff()
	b:SetSize(psz, psz)
	b:ClearAllPoints()
	local first, _, gap = popDims(psz)
	local off = first + (i - 1) * (psz + gap)
	if c.pop == "up" then b:SetPoint("BOTTOM", pop, "BOTTOM", 0, off)
	elseif c.pop == "down" then b:SetPoint("TOP", pop, "TOP", 0, -off)
	elseif c.pop == "right" then b:SetPoint("LEFT", pop, "LEFT", off, 0)
	else b:SetPoint("RIGHT", pop, "RIGHT", -off, 0) end
end

function TB.makeArrowLook(parent)
	local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	t:SetBackdrop(W.BACKDROP)
	t.glyph = t:CreateTexture(nil, "OVERLAY")
	t.glyph:SetPoint("CENTER")
	TB.plainArrow(t)
	return t
end
function TB.plainArrow(t)
	t:SetBackdropColor(0.06, 0.05, 0.03, 0.92)
	t:SetBackdropBorderColor(0.85, 0.71, 0.42, 0.9)
	t.glyph:SetTexture("Interface\\Buttons\\UI-TotemBar")
	t.glyph:SetTexCoord(0.5625, 0.71875, 0.34375, 0.3828125)
	t.glyph:SetBlendMode("ADD")
	t.glyph:SetVertexColor(1, 1, 1, 1)
end
local GLYPH_TURN = { up = 0, down = math.pi, right = -math.pi / 2, left = math.pi / 2 }
function TB.placeArrow(tab, anchor, glyph)
	local c = TB.eff()
	local deep = c.arrowSize
	tab:ClearAllPoints()
	if c.pop == "up" then
		tab:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 1, 1); tab:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", -1, 1)
		tab:SetHeight(deep)
	elseif c.pop == "down" then
		tab:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 1, -1); tab:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", -1, -1)
		tab:SetHeight(deep)
	elseif c.pop == "right" then
		tab:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 1, -1); tab:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", 1, 1)
		tab:SetWidth(deep)
	else
		tab:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -1, -1); tab:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -1, 1)
		tab:SetWidth(deep)
	end
	glyph:SetSize(math.max(deep * 1.1, 10), math.max(deep * 0.6, 6))
	glyph:SetRotation(GLYPH_TURN[c.pop])
end

function TB.saturate(tex, sat)
	if not pcall(tex.SetDesaturation, tex, 1 - sat) then tex:SetDesaturated(sat < 0.5) end
end

function TB.badgeSize(size) return math.max(math.floor(size * cfg().badgeSize + 0.5), 8) end
function TB.layoutBadge(bd, anchor, size, border)
	local c = TB.eff()
	local usesColor = border and border.show and ns.StyleArt.uses(ns.Style.look("border", border.look), "color")
	local color = usesColor and border.color or { 0, 0, 0, 1 }
	local inset = ns.StyleArt.fit(bd, border and border.show and { show = true, size = 1, color = color } or border,
		TB.badgeSize(size))
	bd:SetAlpha(c.badgeAlpha)
	TB.saturate(bd.icon, c.badgeSat)
	bd:ClearAllPoints()
	local gap = inset + TB.skin.badgeGap(size, anchor)
	local x, y = c.badgeX, c.badgeY
	local side = TB.skin.badgeSide()
	if side == "below" then bd:SetPoint("TOP", anchor, "BOTTOM", x, y - gap)
	elseif side == "above" then bd:SetPoint("BOTTOM", anchor, "TOP", x, y + gap)
	elseif side == "left" then bd:SetPoint("RIGHT", anchor, "LEFT", x - gap, y)
	else bd:SetPoint("LEFT", anchor, "RIGHT", x + gap, y) end
end

function TB.fitLook(v, b, border, size)
	local o = ns.StyleArt.inset(v, border, size)
	v:ClearAllPoints()
	v:SetPoint("TOPLEFT", b, "TOPLEFT", o, -o)
	v:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -o, o)
	ns.StyleArt.applyBorder(v, border)
	if v.art then ns.StyleArt.overlay(v.art, border) end
	return o
end

-- Frames: created at file load, allowed even during a /reload in combat
local bar = CreateFrame("Frame", "ShamanForeverTotemBar", Bars.parent(true))
bar:SetSize(1, 1)
bar:SetPoint("CENTER", 0, -120)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

-- The pickers' header: popouts are protected frames it references; buttons carry their index
-- ("sf-pick") and run its open and close snippets
local picker = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
-- An open picker draws over the bars and windows; its catch button and hover strip stay under them
local POP_STRATA, POP_LEVEL, CATCH_STRATA, STRIP_STRATA, ARROW_LEVEL = "DIALOG", 10, "BACKGROUND", "LOW", 4
picker:SetAttribute("sf-open", [[
	local open = ...
	for i = 1, 5 do
		local pop = self:GetFrameRef("pop" .. i)
		if i == open then pop:Show() else pop:Hide() end
	end
	-- Hover mode: HOVER_LEAVE closes the picker as the mouse leaves its slot and
	-- strip. Blizzard's secure hover driver is a second way: it hides the picker once the mouse has
	-- been off both for a moment (registering again restarts it). It never counts down if the mouse
	-- was already gone at its first update (a fast flick), so it can't be the only way.
	if open > 0 and self:GetAttribute("sf-hover" .. open) then
		local pop = self:GetFrameRef("pop" .. open)
		pop:RegisterAutoHide(0.3)
		pop:AddToAutoHide(self:GetFrameRef("slot" .. open))
		pop:AddToAutoHide(self:GetFrameRef("strip" .. open))
	end
]])
picker:SetAttribute("sf-close", [[ self:GetFrameRef("pop" .. (...)):Hide() ]])
TS.prime(picker)
-- Snippets run round each click (SecureHandlerWrapScript): returning false skips the button's action
local ARROW_CLICK = [[
	local i = self:GetAttribute("sf-pick")
	if button == "RightButton" then owner:RunAttribute("sf-open", 0)   -- closes any open picker
	elseif owner:GetFrameRef("pop" .. i):IsShown() then owner:RunAttribute("sf-close", i)
	else owner:RunAttribute("sf-open", i) end
	return false
]]
local CATCH_CLICK = [[
	owner:RunAttribute("sf-close", self:GetAttribute("sf-pick"))
	return false
]]
-- Alt+click opens the picker on the release; both halves of the click skip the slot's action
local SLOT_CLICK = [[
	if button == "LeftButton" and IsAltKeyDown() and self:GetAttribute("sf-altpick") then
		if not down then owner:RunAttribute("sf-open", self:GetAttribute("sf-pick")) end
		return false
	end
]]
local PICK_CLICK = [[ return nil, self:GetAttribute("sf-pick") ]]
local PICK_AFTER = [[ owner:RunAttribute("sf-close", message) ]]
local HOVER_ENTER = [[
	local i = self:GetAttribute("sf-pick")
	if i and owner:GetAttribute("sf-hover" .. i) then owner:RunAttribute("sf-open", i) end
]]
-- Hover leave closes the picker unless still over the slot or strip. A leave runs only on a frame
-- whose enter is wrapped too
local HOVER_LEAVE = [[
	local i = self:GetAttribute("sf-pick")
	if not i or not owner:GetAttribute("sf-hover" .. i) then return end
	local pop = owner:GetFrameRef("pop" .. i)
	if pop:IsShown() and not owner:GetFrameRef("slot" .. i):IsUnderMouse()
			and not owner:GetFrameRef("strip" .. i):IsUnderMouse() then
		pop:Hide()
	end
]]
local HOVER_NONE = [[ return ]]
local function wrapHover(b, enter)
	SecureHandlerWrapScript(b, "OnEnter", picker, enter or HOVER_NONE)
	SecureHandlerWrapScript(b, "OnLeave", picker, HOVER_LEAVE)
end
local function wrapClick(b, pre, post) SecureHandlerWrapScript(b, "OnClick", picker, pre, post) end
-- As SLOT_CLICK decides: an Alt+click that opens the picker casts nothing
local function picksOnly(b, mouseButton)
	return mouseButton == "LeftButton" and IsAltKeyDown() and b:GetAttribute("sf-altpick") and true or false
end

-- The buttons that follow the set (out of combat: frame references)
local follows = {}
local function follow(b)
	table.insert(follows, b)
	SecureHandlerSetFrameRef(picker, "follow" .. #follows, b)
	picker:SetAttribute("sf-follows", #follows)
end
local function followSlot(b, slot)
	for set = 1, #SET_CALL do b:SetAttribute("sf-action" .. set, multiAction(slot, set)) end
end

local slots = {}
local bySlot = {}
TB.slots, TB.frame = slots, bar

-- A slot's layers, frame levels over its button, bottom up: a theme's plate under the picture; the
-- picture (look: its background, No mana tint and ring); the Different-totem badge, outside it; the
-- out of range mark, over the picture; the border's art and a theme's ring, over the mark so it
-- never covers the frame; the expiring warning (+13 to +15); Pressed, under the time bar so a bar inside
-- the icon stays plain; the time bar, over both (a bar along the mark's edge hides it: a missed mark,
-- never a false one); the GCD sweep, the timer's swipe and its numbers, the key text and the end flashes
-- over everything. The options header's icons take the same levels over their picture (less look).
TB.LAYER = { plate = 1, look = 2, badge = 6, mark = 9, art = 10, warn = 13, pressed = 16, bar = 17, sweep = 18,
	swipe = 19, key = 20, flash = 21 }
local L = TB.LAYER
-- Over the picture's own level
local function overLook(name) return L[name] - L.look end

local KEY_HIGHLIGHT = "UI-HUD-ActionBar-IconFrame-Mouseover"
local function keyLayer(v)
	local f = CreateFrame("Frame", nil, v)
	f:SetAllPoints()
	f:SetFrameLevel(v:GetFrameLevel() + overLook("key"))
	f.text = W.makeKeyText(f)
	f.glow = f:CreateTexture(nil, "OVERLAY")
	f.glow:SetAllPoints()
	if ns.StyleArt.hasAtlas(KEY_HIGHLIGHT) then f.glow:SetAtlas(KEY_HIGHLIGHT)
	else f.glow:SetColorTexture(1, 0.82, 0, 0.3) end
	f.glow:Hide()
	return f
end

local function gcdSweep(v)
	local cd = W.makeGCDSweep(v)
	cd:SetFrameLevel(v:GetFrameLevel() + overLook("sweep"))
	return cd
end

-- A picker's parts for a button (s.button, s.index): its arrow, the popout (protected, so the
-- snippets can show and hide it in combat), a catch button and a hover strip
local function makePicker(s, name)
	local ar = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
	ar:RegisterForClicks("AnyUp")
	ar:SetAttribute("sf-pick", s.index)
	wrapClick(ar, ARROW_CLICK)
	s.arrow = ar
	local av = TB.makeArrowLook(bar)
	av:SetAllPoints(ar)
	av:SetFrameLevel(ar:GetFrameLevel() + 2)
	av:EnableMouse(false)
	av:SetAlpha(0)
	s.arrowVis = av
	local pop = CreateFrame("Frame", "ShamanForeverTotemPopout" .. name, bar, "SecureFrameTemplate")
	pop:Hide()
	pop:SetSize(1, 1)
	pop.bg = pop:CreateTexture(nil, "BACKGROUND")
	pop.bg:SetAllPoints()
	pop.bg:SetColorTexture(TB.POP_FILL[1], TB.POP_FILL[2], TB.POP_FILL[3], TB.POP_FILL[4])
	pop:SetFrameStrata(POP_STRATA)
	pop:SetFrameLevel(POP_LEVEL)
	-- A click between its totems stops here; the mouse leaving it closes a hover picker, as leaving its strip does
	pop:EnableMouse(true)
	pop:SetAttribute("sf-pick", s.index)
	wrapHover(pop)
	pop.buttons = {}
	s.popout = pop
	SecureHandlerSetFrameRef(picker, "pop" .. s.index, pop)
	-- Catch button: screen-wide, closes an open picker at a click on the world ("pickAway")
	local catch = CreateFrame("Button", nil, pop, "SecureActionButtonTemplate")
	catch:SetFrameStrata(CATCH_STRATA)
	catch:SetFixedFrameStrata(true)
	catch:SetAllPoints(UIParent)
	catch:SetFrameLevel(pop:GetFrameLevel() + 1)
	catch:RegisterForClicks("AnyUp")
	catch:SetAttribute("sf-pick", s.index)
	wrapClick(catch, CATCH_CLICK)
	pop.catch = catch
	-- Hover strip: from the slot to the picker's far end so the mouse can cross; hover mode only
	local strip = CreateFrame("Frame", nil, pop, "SecureFrameTemplate")
	strip:SetFrameStrata(STRIP_STRATA)
	strip:SetFixedFrameStrata(true)
	strip:SetFrameLevel(pop:GetFrameLevel() + 1)
	strip:EnableMouse(true)
	strip:SetAttribute("sf-pick", s.index)
	strip:Hide()
	pop.strip = strip
	SecureHandlerSetFrameRef(picker, "strip" .. s.index, strip)
	SecureHandlerSetFrameRef(picker, "slot" .. s.index, s.button)
end

for index, el in ipairs(ELEMENTS) do
	local slot = SLOT[el]
	local s = { el = el, slot = slot, index = index }
	slots[el], bySlot[slot] = s, s

	-- The click area: right-click dismisses, left-click casts the pick, Alt+click opens the picker
	local b = CreateFrame("Button", "ShamanForeverTotem" .. NAME[el], bar, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("pressAndHoldAction", true)
	-- "*" matches any modifier (a plain "type2" only works with none held)
	b:SetAttribute("*type2", "destroytotem")
	b:SetAttribute("totem-slot", slot)
	b:SetAttribute("sf-pick", index)
	wrapClick(b, SLOT_CLICK)
	follow(b)
	PR.own(b, picksOnly)
	s.button = b

	local v = CreateFrame("Frame", nil, bar)
	v:SetAllPoints(b)
	v:SetFrameLevel(b:GetFrameLevel() + L.look)
	v:EnableMouse(false)
	s.vis = v
	v.school = el
	local badge = CreateFrame("Frame", nil, bar)
	badge:SetFrameLevel(b:GetFrameLevel() + L.badge)
	badge.icon = badge:CreateTexture(nil, "ARTWORK")
	badge.icon:SetAllPoints()
	W.cropIcon(badge.icon)
	badge:Hide()
	s.badge = badge
	-- End flashes on their own frames (the slot's look can be invisible); each has its own secret gate
	local kf = ns.Effects.endFlash(bar, b, "totembar", v, 8)
	s.expired = ns.Effects.endFlash(bar, b, "totembar", v, 8)
	s.killed = kf
	kf:SetFrameLevel(b:GetFrameLevel() + L.flash)
	s.expired:SetFrameLevel(b:GetFrameLevel() + L.flash)
	for _, flash in ipairs({ kf, s.expired }) do flash:ClearAllPoints(); flash:SetAllPoints(v) end
	v.bg = v:CreateTexture(nil, "BACKGROUND")
	v.bg:SetAllPoints()
	v.icon = v:CreateTexture(nil, "ARTWORK")
	v.icon:SetAllPoints()
	W.cropIconExact(v.icon)
	s.timer = ns.Timer.new(v, "totembar", "uptime", { anchor = v, school = el })
	s.timer.cd:SetFrameLevel(v:GetFrameLevel() + overLook("swipe"))
	s.timer.bar:SetFrameLevel(b:GetFrameLevel() + L.bar)
	v.cd = s.timer.cd
	s.keys = keyLayer(v)
	s.gcd = gcdSweep(v)
	s.command = "CLICK ShamanForeverKeyCast" .. NAME[el] .. ":LeftButton"
	-- The border's art and a theme's ring, over the out of range mark
	v.art = CreateFrame("Frame", nil, v)
	v.art:SetAllPoints()
	v.art:SetFrameLevel(b:GetFrameLevel() + L.art)
	v.noOverlay = true

	makePicker(s, NAME[el])
end

-- Key bindings: each a CLICK binding to its own invisible secure button, so keys work with the bar
-- off. "Dismiss all" runs a macro that /clicks four dismiss helpers (a click sends a release, so
-- those act on release): no spell, so no global cooldown and no mana back.
local CALL, RECALL = SET_CALL[1], ns.Spells.DEFS.recall.ids[1]
local function knows(spell)
	local ok, v = ns.try("totem bar: spell known", C_SpellBook.IsSpellKnown, spell)
	return ok and v == true
end
_G.BINDING_HEADER_SHAMANFOREVER_TOTEMS = "Totems"
_G["BINDING_NAME_CLICK ShamanForeverKeyDismissAll:LeftButton"] = "Dismiss all totems"
_G["BINDING_NAME_CLICK ShamanForeverKeyNextSet:LeftButton"] = "Next totem set"
local function nameBindings()
	local callName = knows(SET_CALL[2]) and "Call the active totem set" or ns.Spells.name("call")
	_G["BINDING_NAME_CLICK ShamanForeverKeyCall:LeftButton"] = callName
	_G["BINDING_NAME_CLICK ShamanForeverKeyRecall:LeftButton"] = ns.Spells.name("recall")
end
nameBindings()

local function keyButton(name, kind)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyDown", "AnyUp")
	b:SetAttribute("type", kind)
	return b
end
local castKeys = {}
local dismissAll = {}
for _, el in ipairs(ELEMENTS) do
	local slot = SLOT[el]
	castKeys[el] = keyButton("ShamanForeverKeyCast" .. NAME[el], "action")
	castKeys[el]:SetAttribute("action", multiAction(slot))
	follow(castKeys[el])
	PR.own(castKeys[el])
	_G["BINDING_NAME_CLICK ShamanForeverKeyCast" .. NAME[el] .. ":LeftButton"] = "Cast " .. NAME[el] .. " totem"
	keyButton("ShamanForeverKeyDismiss" .. NAME[el], "destroytotem"):SetAttribute("totem-slot", slot)
	_G["BINDING_NAME_CLICK ShamanForeverKeyDismiss" .. NAME[el] .. ":LeftButton"] = "Dismiss " .. NAME[el] .. " totem"
	local h = keyButton("ShamanForeverKeyDismissAll" .. slot, "destroytotem")
	h:SetAttribute("useOnKeyDown", false)
	h:SetAttribute("totem-slot", slot)
	table.insert(dismissAll, "/click ShamanForeverKeyDismissAll" .. slot)
end
local callKey = keyButton("ShamanForeverKeyCall", "spell")
callKey:SetAttribute("spell", CALL)
local recallKey = keyButton("ShamanForeverKeyRecall", "spell")
recallKey:SetAttribute("spell", RECALL)
PR.own(callKey)
PR.own(recallKey)
local DISMISS_ALL = table.concat(dismissAll, "\n")
keyButton("ShamanForeverKeyDismissAll", "macro"):SetAttribute("macrotext", DISMISS_ALL)

-- Call of the Elements (the active set's Call) and Totemic Recall: Recall always shows, greyed
-- until learned
local extras = {}
for _, e in ipairs({ { "Call", CALL }, { "Recall", RECALL } }) do
	local key, spell = e[1], e[2]
	local b = CreateFrame("Button", "ShamanForeverTotem" .. key, bar, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("spell", spell)
	local v = CreateFrame("Frame", nil, bar)
	v:SetAllPoints(b)
	v:SetFrameLevel(b:GetFrameLevel() + L.look)
	v.icon = v:CreateTexture(nil, "ARTWORK")
	v.icon:SetAllPoints()
	W.cropIconExact(v.icon)
	extras[key] = { key = key, spell = spell, button = b, vis = v, keys = keyLayer(v), gcd = gcdSweep(v),
		command = "CLICK ShamanForeverKey" .. key .. ":LeftButton" }
	PR.own(b, picksOnly)
end
extras.Recall.button:SetAttribute("*type2", "macro")
extras.Recall.button:SetAttribute("macrotext", DISMISS_ALL)
local call = extras.Call
for set, id in ipairs(SET_CALL) do
	call.button:SetAttribute("sf-spell" .. set, id)
	callKey:SetAttribute("sf-spell" .. set, id)
end
follow(call.button)
follow(callKey)

-- The set picker
local SET_PICK = 5
local setSlot = { index = SET_PICK, button = call.button }
makePicker(setSlot, "Sets")
local SET_CLICK = [[
	if button == "LeftButton" then owner:RunAttribute("sf-switch", self:GetAttribute("sf-set")) end
	owner:RunAttribute("sf-close", self:GetAttribute("sf-pick"))
	return false
]]
for set, id in ipairs(SET_CALL) do
	local p = CreateFrame("Button", nil, setSlot.popout, "SecureActionButtonTemplate")
	p:RegisterForClicks("AnyUp")
	p:SetAttribute("sf-pick", SET_PICK)
	p:SetAttribute("sf-set", set)
	p:Hide()   -- until its Call is known
	wrapClick(p, SET_CLICK)
	p:SetFrameLevel(setSlot.popout:GetFrameLevel() + 5)
	p.icon = p:CreateTexture(nil, "ARTWORK")
	p.icon:SetAllPoints()
	W.cropIcon(p.icon)
	p.on = p:CreateTexture(nil, "OVERLAY")
	p.on:SetAllPoints()
	p.on:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	p.on:SetBlendMode("ADD")
	p:SetScript("OnEnter", function(self)
		if noTips() then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not ns.try("totem bar: tooltip", GameTooltip.SetSpellByID, GameTooltip, id) then
			GameTooltip:SetText(C_Spell.GetSpellName(id) or "")
		end
		GameTooltip:Show()
	end)
	p:SetScript("OnLeave", function() GameTooltip:Hide() end)
	wrapHover(p)   -- after its scripts: setting a script later would drop the wrap
	setSlot.popout.buttons[set] = p
end
wrapClick(call.button, SLOT_CLICK .. [[
	if button ~= "RightButton" then return end
	local i = self:GetAttribute("sf-pick")
	if self:GetAttribute("sf-cycle") then
		if not down then owner:RunAttribute("sf-switch", 0) end
		return false
	end
	if not i then return end
	if not down then
		if owner:GetFrameRef("pop" .. i):IsShown() and not owner:GetAttribute("sf-hover" .. i) then
			owner:RunAttribute("sf-close", i)
		else
			owner:RunAttribute("sf-open", i)
		end
	end
	return false
]])
call.num = W.makeKeyText(call.keys)
call.num:SetTextColor(1, 1, 1)

-- Close every picker (out of combat): one hidden through the bar would come back open
local function closePopouts()
	if InCombatLockdown() then return end
	for _, el in ipairs(ELEMENTS) do slots[el].popout:Hide() end
	setSlot.popout:Hide()
end

-- Next totem set: a key only
local nextSet = CreateFrame("Button", "ShamanForeverKeyNextSet", UIParent,
	"SecureActionButtonTemplate")
nextSet:RegisterForClicks("AnyDown", "AnyUp")
wrapClick(nextSet, [[ if not down then owner:RunAttribute("sf-switch", 0) end return false ]])

local function refreshKeys()
	local on = cfg().keys
	local function draw(layer, command)
		local key = on and GetBindingKey(command)
		layer.text:SetText(W.keyLabel(key))
	end
	for _, el in ipairs(ELEMENTS) do draw(slots[el].keys, slots[el].command) end
	for _, e in pairs(extras) do draw(e.keys, e.command) end
end

-- The GCD on each casting button when the bar's Global cooldown style is on; only while the
-- button's own cooldown is the GCD (isOnGCD, vouched for inside SPELL_UPDATE_COOLDOWN)
local function gcdOf(getInfo, getDuration, id)
	local ok, info = ns.try("totem bar: cooldown", getInfo, id)
	if not ok or type(info) ~= "table" or isSecret(info.isOnGCD) or info.isOnGCD ~= true then return nil end
	local dok, d = ns.try("totem bar: GCD", getDuration, id)
	return dok and d or nil
end
local function refreshGCD()
	local on = ns.Style.value("totembar", "gcd", "show")
	for _, el in ipairs(ELEMENTS) do
		local s = slots[el]
		local action = multiAction(s.slot)
		local d = on and feat("cast") and C_ActionBar.HasAction(action)
			and gcdOf(C_ActionBar.GetActionCooldown, C_ActionBar.GetActionCooldownDuration, action)
		if d then s.gcd:SetCooldownFromDurationObject(d) else s.gcd:Clear() end
	end
	for _, e in pairs(extras) do
		local d = on and e.button:IsShown() and knows(e.spell)
			and gcdOf(C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, e.spell)
		if d then e.gcd:SetCooldownFromDurationObject(d) else e.gcd:Clear() end
	end
end

local keyTexts = {}
for _, el in ipairs(ELEMENTS) do keyTexts[slots[el].button] = slots[el].keys.text end
for _, e in pairs(extras) do keyTexts[e.button] = e.keys.text end

local function extraSides()
	local c = TB.eff()
	local list = {}
	if feat("call") and knows(CALL) then table.insert(list, "Call") end
	if feat("recall") then table.insert(list, "Recall") end
	if c.extras == "before" then return list, {} end
	if c.extras == "after" then return {}, list end
	local before, after = {}, {}
	for _, k in ipairs(list) do table.insert(k == "Call" and before or after, k) end
	return before, after
end
TB.extraSides = extraSides
function TB.extraTexture(key)
	return C_Spell.GetSpellTexture(key == "Call" and SET_CALL[TS.active()] or RECALL)
end
function TB.extraLearned(key) return knows(key == "Call" and CALL or RECALL) end
-- Which Calls and Recall are known: with the known totems (ns.Totems), the spells the layout reads
function TB.resolve()
	local sig = {}
	for _, id in ipairs(SET_CALL) do table.insert(sig, knows(id) and "1" or "0") end
	table.insert(sig, knows(RECALL) and "1" or "0")
	return table.concat(sig)
end

local function hover(s, arrows)
	if arrows == nil then arrows = feat("arrows") end
	local over = s.button:IsMouseOver() or s.arrow:IsMouseOver() or (s.popout:IsShown() and s.popout:IsMouseOver())
	s.arrowVis:SetAlpha((over or s.popout:IsShown()) and arrows and 1 or 0)
end

-- Refreshing the slots (any time, combat included)
local function pickSpell(slot)
	local ok, kind, id = ns.try("totem bar: pick", GetActionInfo, multiAction(slot))
	if not ok or isSecret(kind) or isSecret(id) or kind ~= "spell" or type(id) ~= "number" then return nil end
	return id
end

-- expire.over is keyed by the client's rank-less spell name
local function warnSecs(c, id)
	local x = c.expire
	if not id then return x.secs end
	local name = ns.Spells.nameOf(id)
	return name and x.over[name] or x.secs
end
-- Expiring's options for a slot holding id (nil: the bar's own time), as the bar shows them
local function expireOpts(c, id)
	local x = c.expire
	return { secs = warnSecs(c, id), grey = x.grey, ring = x.ring, fade = x.fade, glow = x.glow }
end
TB.expireOpts = expireOpts
function TB.pickSpell(el) return pickSpell(SLOT[el]) end
function TB.pickOf(slot, set)
	local ok, kind, id = ns.try("totem bar: pick", GetActionInfo, multiAction(slot, set))
	if not ok or isSecret(kind) or isSecret(id) then return nil, true end
	if kind == "spell" and type(id) == "number" and id > 0 then return id end
	return nil
end

-- No mana on v (a slot's look, or the page's header icon): the pick a click casts, in Global's style
-- (the tint on its own icon); its overlay and ring made the first time
function TB.paintLow(v, low)
	if not (low or v.lowOver) then return end
	if not v.lowOver then
		v.lowOver = v:CreateTexture(nil, "ARTWORK", nil, 2)
		v.lowOver:SetAllPoints(v.icon)
		ns.StyleArt.followMask(v, v.lowOver)
		v.lowRing = W.makeRing(v.textFrame or v.art or v, v.icon)
		-- The picture's shape, inside its border's frame
		for _, e in ipairs(v.lowRing.edges) do ns.StyleArt.maskOver(v, e, v.icon) end
	end
	v.lowRing:inset(ns.StyleArt.pictureInset(v))
	local st, k = ns.Style.global("power"), ns.CastStates.STATES.power.color
	local m = 1 - st.tint
	if low and (st.look == "tint" or st.look == "both") then v.icon:SetVertexColor(m, m, 1)
	else v.icon:SetVertexColor(1, 1, 1) end
	v.lowOver:SetColorTexture(k[1], k[2], k[3], st.overlay)
	v.lowOver:SetShown(low and (st.look == "overlay" or st.look == "both"))
	if low then v.lowRing:color(k[1], k[2], k[3], st.ring) end
	v.lowRing:show(low)
end
for _, el in ipairs(ELEMENTS) do
	local s = slots[el]
	ns.CastStates.follow({ label = "totem bar " .. el, owner = "totembar", power = true,
		spells = function() return pickSpell(s.slot) end,
		isOn = function() return cfg().mana.on end,
		enabled = function() return feat("cast") and true or false end,
		draw = function(_, low) TB.paintLow(s.vis, low) end })
end
-- Pressed: lit while its spell is held, by its own buttons and keys or any bar
local function pressedOn() return PR.useOn(cfg().pressed.use) end
function TB.pressedOn() return barOn() and pressedOn() end
local function pressedFollow(label, v, b, spell, shown)
	PR.follow({ owner = "totembar", label = label, host = v, pic = v.icon,
		matches = function(id) local sp = spell(); return sp ~= nil and ns.Spells.same(id, sp) end,
		isOn = pressedOn, enabled = function() return barOn() and shown() end,
		level = function() return b:GetFrameLevel() + L.pressed end })
end
for _, el in ipairs(ELEMENTS) do
	local s = slots[el]
	pressedFollow("totem bar " .. el, s.vis, s.button, function() return pickSpell(s.slot) end,
		function() return s.vis:IsShown() end)
end
for _, e in pairs(extras) do
	pressedFollow("totem bar " .. e.key, e.vis, e.button, function() return e.button:GetAttribute("spell") end,
		function() return e.vis:IsShown() end)
end

local anyDown = false
local kbOpen = false
local preview

-- Values from the duration object may be secret: only ever straight to SetAlpha
function TB.drawTimeLeft(s)
	local d = s.dur
	if not d then return end
	local tbar = s.timer.bar
	if ns.CURVE_LIVE and tbar:IsShown() then
		local ok, a = ns.try("totem bar: time bar", d.EvaluateRemainingDuration, d, ns.CURVE_LIVE)
		if ok then tbar:SetAlpha(a) end
	end
	TB.range.refresh(s)
end

-- The slot's expiring warning at its layer (TB.LAYER), once
local function liftWarning(s)
	local x = s.timer.exp
	if not x or x.sfLifted then return end
	local lv = s.button:GetFrameLevel() + L.warn
	x:SetFrameLevel(lv)
	x.ringHost:SetFrameLevel(lv)
	local g = x.glow
	g:SetFrameLevel(lv + 1)
	if g.inner then g.inner:SetFrameLevel(lv + 2) end
	for _, parts in pairs(g.parts or {}) do
		if parts then ns.StyleArt.levelParts(parts) end
	end
	x.sfLifted = true
end

-- A slot's look with its totem down, and empty (pick: its pick's icon, may be secret); v: the slot's
-- look, or the options header's icon (icon, bg)
function TB.paintDown(v)
	v:SetAlpha(1)
	v.icon:SetDesaturated(false)
	v.icon:SetAlpha(1)
	v.bg:SetColorTexture(0, 0, 0, 1)
end
function TB.paintEmpty(v, c, el, pick)
	if c.empty == "pick" and (isSecret(pick) or pick) then
		ns.try("totem bar: pick icon", v.icon.SetTexture, v.icon, pick)
		v.icon:SetDesaturated(c.idleGrey)
		v.icon:SetAlpha(c.idleAlpha)
		v.bg:SetColorTexture(0, 0, 0, 0.6 * c.idleAlpha)
	elseif c.empty ~= "blank" then
		local col = ns.THEME.color[el]
		v.icon:SetTexture(nil)
		v.bg:SetColorTexture(col[1] * 0.35, col[2] * 0.35, col[3] * 0.35, 0.8)
	else
		v.icon:SetTexture(nil)
		v.bg:SetColorTexture(0, 0, 0, 0)
	end
end

local function refreshSlot(s)
	local c, v = cfg(), s.vis
	local ok, d = ns.try("totem bar: duration", GetTotemDuration, s.slot)
	if ok and d then
		local iok, _, _, _, _, icon = ns.try("totem bar: totem info", GetTotemInfo, s.slot)
		if iok and (isSecret(icon) or icon) then
			ns.try("totem bar: icon", v.icon.SetTexture, v.icon, icon)
			s.killed:setIcon(icon)
			s.expired:setIcon(icon)
			TB.range.setIcon(s, icon)
		end
		s.killed.mark:Hide()
		TB.paintDown(v)
		s.timer:set(d)
		local down = ns.Totems.downSpell(s.slot)
		local pick = down and c.offPick and c.mode == "everything" and pickSpell(s.slot)
		if pick and not ns.Spells.same(down, pick) then
			ns.try("totem bar: badge", s.badge.icon.SetTexture, s.badge.icon, C_ActionBar.GetActionTexture(multiAction(s.slot)))
			s.badge:Show()
		else s.badge:Hide() end
		s.dur = d
		s.timer:setExpire(expireOpts(c, down))
		liftWarning(s)
		if iok and (isSecret(icon) or icon) then s.timer:setExpireIcon(icon) end
		TB.drawTimeLeft(s)
		return true
	end
	s.dur = nil
	s.badge:Hide()
	s.timer:clear()
	-- Active totems: the slot keeps its place (secure buttons can't move in combat); a plain frame's
	-- alpha, so it works in combat
	v:SetAlpha((c.mode == "everything" or kbOpen) and 1 or 0)
	TB.paintEmpty(v, c, s.el, c.empty == "pick" and C_ActionBar.GetActionTexture(multiAction(s.slot)))
	return false
end

local function refreshSlots()
	if preview then return end
	local down = false
	for _, el in ipairs(ELEMENTS) do
		local s = slots[el]
		if barOn() then
			s.down = refreshSlot(s)
			TB.range.refresh(s)
		elseif s.down ~= false then
			-- Blizzard's mode: nothing read or ticking
			s.down, s.dur = false, nil
			s.timer:setExpire(nil)
			s.timer:clear()
		end
		if s.down then down = true end
	end
	anyDown = down
	-- A pick or set may have changed: its cost is read again
	ns.CastStates.reread("totembar")
end

-- The active set: the picker header's sf-set, written by the switch snippet or by writeSet (out of
-- combat); a hook keeps the plain side in step, in combat too
local applying = false
local function paintSets()
	local set = TS.active()
	call.vis.icon:SetTexture(C_Spell.GetSpellTexture(SET_CALL[set]))
	call.num:SetText(set)
	call.num:SetShown(cfg().setNumber and TS.count() > 1)
	for i, p in ipairs(setSlot.popout.buttons) do p.on:SetShown(i == set) end
end
local function setActive(set, chosen)
	TS.setActive(set, chosen)
	call.spell = SET_CALL[set]
	paintSets()
	refreshSlots()
	refreshGCD()
	ns.changed()
end
picker:HookScript("OnAttributeChanged", function(_, name, value)
	if name ~= "sf-set" or isSecret(value) or type(value) ~= "number" then return end
	setActive(value, not applying)
end)
local function writeSet(set)
	applying = true
	for _, b in ipairs(follows) do
		local action, spell = b:GetAttribute("sf-action" .. set), b:GetAttribute("sf-spell" .. set)
		if action then b:SetAttribute("action", action) end
		if spell then b:SetAttribute("spell", spell) end
	end
	picker:SetAttribute("sf-set", set)
	applying = false
end

local layout
local events   -- set(on), from start: the bar's own events, while it's on
local function refresh()
	local wasDown = anyDown
	refreshSlots()
	if anyDown ~= wasDown and cfg().show == "active" then layout() end
end

-- Runs while the bar shows (its holder hides it while off)
local ticker = ns.ticker(0.1, function()
	if not bar:IsVisible() then return end
	local arrows = feat("arrows")
	for _, el in ipairs(ELEMENTS) do
		local s = slots[el]
		hover(s, arrows)
		if s.down and not preview then TB.drawTimeLeft(s) end
	end
	if setSlot.on then hover(setSlot, arrows) end
end)

-- Blizzard's totem frames
-- The totems under the player frame: made invisible and click-through rather than hidden, since
-- hiding it would re-lay out PlayerFrame and PetFrame from addon code. Hidden by alpha, re-applied
-- whenever its alpha is set.
local function totemFrameOurs()
	if not P.getDB() or not TotemFrame then return false end
	local roots = { PlayerFrame or false, _G.PlayerBottomManagedFrameContainer or false }
	local p = TotemFrame:GetParent()
	while p do
		for _, r in ipairs(roots) do if r and p == r then return true end end
		p = p:GetParent()
	end
	return false
end
-- Blizzard's totem frames are hidden only while ours can show: on, and its holder shown (that waits
-- for combat to end after /sf enable)
local function replacesBlizzard() return barOn() and not ns.isOff() and bar:GetParent():IsShown() end
local totemFrameHidden, settingAlpha = false, false
local function setTotemFrameHidden(hide)
	totemFrameHidden = hide
	settingAlpha = true
	TotemFrame:SetAlpha(hide and 0 or 1)
	settingAlpha = false
	for _, child in ipairs({ TotemFrame:GetChildren() }) do
		if child.EnableMouse and not (child.IsProtected and child:IsProtected()) then child:EnableMouse(not hide) end
	end
end
if TotemFrame then
	hooksecurefunc(TotemFrame, "SetAlpha", function(self, a)
		if totemFrameHidden and not settingAlpha and (isSecret(a) or a ~= 0) and totemFrameOurs() then
			settingAlpha = true
			self:SetAlpha(0)
			settingAlpha = false
		end
	end)
end
local function applyTotemFrame()
	if not TotemFrame then return end
	if not totemFrameOurs() then
		-- Another addon took it over: give it back visible (TotemFrame isn't protected: fine in combat)
		if totemFrameHidden then setTotemFrameHidden(false) end
		return
	end
	local hide = replacesBlizzard()
	if not hide and not totemFrameHidden then return end
	setTotemFrameHidden(hide)
end
if TotemFrame and TotemFrame.Update then hooksecurefunc(TotemFrame, "Update", applyTotemFrame) end

-- Where the Totem Action Bar waits while ours replaces it: protected and the size of UIParent, so the
-- on-off toggle can show it in place in combat (the bar's whileOff)
local hiddenParent = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
hiddenParent:SetAllPoints()
hiddenParent:Hide()
local actionBarParent
local function applyActionBar()
	local f = MultiCastActionBarFrame
	if not f or InCombatLockdown() then return end
	local hide = replacesBlizzard() and cfg().mode == "everything"
	if hide and f:GetParent() ~= hiddenParent then
		actionBarParent = f:GetParent()
		f:SetParent(hiddenParent)
	elseif not hide and f:GetParent() == hiddenParent then
		f:SetParent(actionBarParent or UIParent)
	end
end
-- Off and on, and the holder shown or hidden later (ns.offApplied): at once (the Totem Action Bar
-- out of combat). No script hooks on the holder: the toggle's secure click hides it
ns.onOffChange(function()
	applyTotemFrame()
	applyActionBar()
end)

-- Layout (out of combat only)
local movable
local saidWait = false
local hasTotems = false
local paintPreview

-- The popout beside its button, and the hover strip from the button's picker side to the
-- popout's far end
local AHEAD = { up = "TOP", down = "BOTTOM", right = "RIGHT", left = "LEFT" }
local BACK = { up = "BOTTOM", down = "TOP", right = "LEFT", left = "RIGHT" }
local function placePicker(pop, b, n, size, psz)
	TB.placePopout(pop, b, n, psz)
	TB.skin.stylePopout(pop, n, psz)
	local strip, dir = pop.strip, TB.eff().pop
	local across = math.max(size, select(4, popDims(psz)))
	strip:ClearAllPoints()
	strip:SetPoint(BACK[dir], b, AHEAD[dir])
	strip:SetPoint(AHEAD[dir], pop, AHEAD[dir])
	if dir == "up" or dir == "down" then strip:SetWidth(across) else strip:SetHeight(across) end
end

local DROP_KEY = { shift = "shift-", alt = "alt-", ctrl = "ctrl-" }

local function layoutPopout(s, size, known)
	local pop = s.popout
	local slot = s.slot
	local ids = { 0 }
	for _, id in ipairs(known) do table.insert(ids, id) end
	local psz = TB.popButtonSize(size)
	for i, id in ipairs(ids) do
		local p = pop.buttons[i]
		if not p then
			p = CreateFrame("Button", nil, pop, "SecureActionButtonTemplate")
			-- On the release, whatever the cast-on-key-down setting
			p:RegisterForClicks("AnyUp")
			p:SetAttribute("useOnKeyDown", false)
			p:SetAttribute("*type1", "multispell")   -- right-click has no action: it only closes
			p:SetAttribute("sf-pick", s.index)
			wrapClick(p, PICK_CLICK, PICK_AFTER)
			p:SetFrameLevel(pop:GetFrameLevel() + 5)
			p.icon = p:CreateTexture(nil, "ARTWORK")
			p.icon:SetAllPoints()
			W.cropIcon(p.icon)
			p.none = p:CreateFontString(nil, "OVERLAY", "GameFontDisable")
			p.none:SetPoint("CENTER")
			p.none:SetText("X")
			p:SetScript("OnEnter", function(self)
				if noTips() then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				if self.spellID and self.spellID > 0 then GameTooltip:SetSpellByID(self.spellID)
				else GameTooltip:SetText("No totem") end
				GameTooltip:Show()
			end)
			p:SetScript("OnLeave", function() GameTooltip:Hide() end)
			wrapHover(p)   -- after its scripts: setting a script later would drop the wrap
			follow(p)
			-- Its drop key's click casts the totem
			PR.own(p)
			pop.buttons[i] = p
		end
		p.spellID = id
		followSlot(p, slot)
		p:SetAttribute("spell", id)
		-- The drop key's click casts the totem and leaves the pick; No totem has no cast
		for _, key in pairs(DROP_KEY) do p:SetAttribute(key .. "type1", nil) end
		if DROP_KEY[cfg().dropWith] and id ~= 0 then p:SetAttribute(DROP_KEY[cfg().dropWith] .. "type1", "spell") end
		TB.placePopButton(p, pop, i, psz)
		if id ~= 0 then
			p.icon:SetTexture(C_Spell.GetSpellTexture(id))
			p.none:Hide()
		else
			p.icon:SetColorTexture(0.1, 0.1, 0.1, 1)
			p.none:Show()
		end
		p:Show()
	end
	for i = #ids + 1, #pop.buttons do pop.buttons[i]:Hide() end
	placePicker(pop, s.button, #ids, size, psz)
end

local function layoutArrow(s, shown)
	if shown == nil then shown = feat("arrows") end
	local ar = s.arrow
	TB.placeArrow(ar, s.button, s.arrowVis.glyph)
	TB.skin.styleArrow(s.arrowVis)
	ar:SetShown(shown)
	ar:SetFrameLevel(bar:GetFrameLevel() + ARROW_LEVEL)
	s.arrowVis:SetShown(shown)
end

-- The known sets' Calls, at the slots' picker size
local function layoutSetPicker(size)
	local pop, n = setSlot.popout, 0
	local psz = TB.popButtonSize(size)
	for set, p in ipairs(pop.buttons) do
		p:SetShown(TS.known(set))
		if TS.known(set) then
			n = n + 1
			TB.placePopButton(p, pop, n, psz)
			p.icon:SetTexture(C_Spell.GetSpellTexture(SET_CALL[set]))
		end
	end
	placePicker(pop, call.button, n, size, psz)
end

local function ownDriver()
	local c = cfg()
	if preview then return barOn() and (hasTotems or preview.all) and "show" or "hide" end
	if not barOn() or not hasTotems then return "hide" end
	if kbOpen or not P.getAccount().locked then return "show" end
	if c.show == "active" then return "[combat] show; " .. (anyDown and "show" or "hide") end
	return Bars.SHOW_WHEN[c.show] or "show"
end
local afterCombat
local function visibilityDriver()
	if ns.AfterCombat.held(afterCombat) and barOn() and P.getAccount().locked and not kbOpen
		and cfg().show ~= "always" then
		return "show"
	end
	return ownDriver()
end
-- Blizzard's mode: no driver, hidden (out of combat: the layout's)
local function drive()
	local on = barOn()
	ns.setVisibilityDriver(bar, on and visibilityDriver() or nil, "totem bar driver")
	if not on then bar:Hide() end
end

function layout()
	if ns.deferInCombat("totem bar layout", layout) then return end
	-- Any open picker closes first: it would come back open later
	closePopouts()
	local c = cfg()
	local hadSets = TS.count()
	local set = TS.update(picker, knows)
	if TS.count() ~= hadSets then ns.changed() end
	for _, el in ipairs(ELEMENTS) do
		followSlot(slots[el].button, SLOT[el])
		followSlot(castKeys[el], SLOT[el])
	end
	-- At once, so the slots and keys cast whatever follows; again at the end for new picker buttons
	writeSet(set)
	local size, border, extrasBorder = look()
	-- Scale and opacity first: sizes, gaps and position are whole screen pixels at it
	bar:SetScale(c.scale)
	bar:SetAlpha(c.alpha)
	local px = W.pixel(bar)
	size = W.roundPx(size, px)
	-- With no totem known the bar hides (Call and Recall too, in positioning mode as well)
	local shown, known = {}, {}
	local had = hasTotems
	hasTotems = not GetMultiCastTotemSpells
	for _, el in ipairs(ELEMENTS) do
		known[el] = ns.Totems.knownTotems(SLOT[el])
		if #known[el] > 0 then hasTotems = true end
	end
	if hasTotems ~= had then ns.changed() end
	for _, el in ipairs(c.order) do
		local s = slots[el]
		local on = barOn() and not c.hidden[el]
			and (#known[el] > 0 or not GetMultiCastTotemSpells or (preview and preview.all))
		s.button:SetShown(on)
		s.vis:SetShown(on)
		if not on then s.killed.mark:Hide() end
		if on then table.insert(shown, s) else s.arrow:Hide(); s.arrowVis:Hide() end
	end
	local row = c.dir == "row"
	if row and c.pop ~= "up" and c.pop ~= "down" then c.pop = "up" end
	if not row and c.pop ~= "right" and c.pop ~= "left" then c.pop = "right" end
	row = TB.eff().dir == "row"
	local places = shown
	if TB.skin.fixedSlots() and #shown > 0 then
		places = {}
		for _, el in ipairs(c.order) do table.insert(places, slots[el]) end
	end
	local seq, long, across = {}, size, size
	if hasTotems or (preview and preview.all) then seq, long, across = TB.along(#places, size, px) end
	local on = {}
	for _, it in ipairs(seq) do
		local b, sz = it.extra and extras[it.key].button or places[it.key].button, it.size
		if it.extra then on[it.key] = sz end
		b:SetSize(sz, sz)
		local kt = keyTexts[b]
		if kt then
			local k = c.keyColor
			local face = TB.skin.faceSize(it.extra and extrasBorder or border, sz, b)
			ns.Media.setFont(kt, "totembar", W.keyTextSize(face, c.keySize))
			kt:ClearAllPoints()
			kt:SetPoint("TOPRIGHT", c.keyX, c.keyY)
			kt:SetTextColor(k[1], k[2], k[3], k[4] or 1)
		end
		b:ClearAllPoints()
		local side = W.roundPx((across - sz) / 2, px)
		if row then b:SetPoint("TOPLEFT", bar, "TOPLEFT", it.offset, -side)
		else b:SetPoint("TOPLEFT", bar, "TOPLEFT", side, -it.offset) end
	end
	for key, e in pairs(extras) do
		local show = on[key] ~= nil
		e.button:SetShown(show)
		e.vis:SetShown(show)
		if show then
			local learned = knows(e.spell)
			e.button:SetAttribute("*type1", learned and "spell" or nil)
			e.vis.icon:SetTexture(C_Spell.GetSpellTexture(e.spell))
			e.vis.icon:SetDesaturated(not learned)
			e.vis.icon:SetAlpha(learned and 1 or 0.6)
			TB.skin.dressSlot(e.vis, nil, on[key] - 2 * TB.fitLook(e.vis, e.button, extrasBorder, on[key]))
		end
	end
	-- The set switch: with more than one set known
	local switch = on.Call ~= nil and TS.count() > 1
	local pickSet = switch and c.setSwitch == "popout"
	call.button:SetAttribute("sf-pick", pickSet and SET_PICK or nil)
	call.button:SetAttribute("sf-altpick", pickSet)
	call.button:SetAttribute("sf-cycle", switch and c.setSwitch == "cycle")
	setSlot.on = pickSet
	if pickSet then layoutSetPicker(size) end
	layoutArrow(setSlot, pickSet and feat("arrows"))
	if on.Call then
		local face = TB.skin.faceSize(extrasBorder, on.Call, call.button)
		ns.Media.setFont(call.num, "totembar", W.keyTextSize(face, c.keySize))
		call.num:ClearAllPoints()
		call.num:SetPoint("BOTTOMRIGHT", -1, 2)
	end
	local hoverMode = feat("pickHover") and not kbOpen
	local setHover = pickSet and c.setHover and not kbOpen
	picker:SetAttribute("sf-hovermode", hoverMode or setHover)
	for _, s in ipairs({ slots.earth, slots.fire, slots.water, slots.air, setSlot }) do
		local hovers = (s == setSlot and setHover or s ~= setSlot and hoverMode) and true or false
		picker:SetAttribute("sf-hover" .. s.index, hovers)
		s.popout.catch:SetShown(not hovers and c.pickAway)
		s.popout.strip:SetShown(hovers)
	end
	for _, s in ipairs(shown) do
		local b = s.button
		b:SetAttribute("*type1", feat("cast") and "action" or nil)
		b:SetAttribute("sf-altpick", barOn() and cfg().mode == "everything")
		s.inset = TB.fitLook(s.vis, b, border, size)
		TB.skin.dressSlot(s.vis, s.el, size - 2 * s.inset)
		s.killed.fitSize, s.expired.fitSize = size - 2 * s.inset, size - 2 * s.inset
		s.timer:apply()
		TB.skin.styleTimer(s.timer, s.vis, size)
		layoutArrow(s)
		TB.layoutBadge(s.badge, s.button, size, border)
		layoutPopout(s, size, known[s.el])
	end
	if row then bar:SetSize(long, across) else bar:SetSize(across, long) end
	local boxes, sealed = {}, {}
	for i, s in ipairs(places) do
		boxes[i] = s.button
		if not s.button:IsShown() then sealed[s.button] = true end
	end
	TB.skin.layoutBar(bar, boxes, size, row, sealed)
	W.placeOnPixels(bar, c.point, c.x / c.scale, c.y / c.scale)
	TB.range.layout(size)
	ns.Totems.sync()
	if events then events(barOn()) end
	writeSet(set)
	paintSets()
	refreshSlots()
	refreshKeys()
	refreshGCD()
	W.refitRings()
	PR.restyle("totembar")
	drive()
	applyTotemFrame()
	applyActionBar()
	movable.update()
	if preview then paintPreview() end
end
TB.layout = layout
TB.afterGroups = layout

afterCombat = ns.AfterCombat.new({
	secs = function()
		if not P.getDB() or not barOn() or kbOpen or not P.getAccount().locked then return 0 end
		local c = cfg()
		return c.show ~= "always" and c.fadeAfter or 0
	end,
	apply = function() if not InCombatLockdown() then drive() end end,
	shows = function() return SecureCmdOptionParse(ownDriver()) == "show" end,
	frames = function() return { bar } end,
})

function TB.applyTimers()
	local size = look()
	for _, el in ipairs(ELEMENTS) do
		local s = slots[el]
		s.timer:apply()
		TB.skin.styleTimer(s.timer, s.vis, size)
	end
	-- A mark beside the slots keeps its place past a resized time bar
	if not ns.inCombat() and TB.range.band(bar) then TB.range.layout(size) end
	-- Off clears the sweep; on, the next cast shows it (a refresh here could cut one short)
	if not ns.Style.value("totembar", "gcd", "show") then refreshGCD() end
end

function TB.applySettings()
	cfgTable = nil
	local c = cfg()
	if not (c.killed.flash and c.killed.mark) then
		for _, el in ipairs(ELEMENTS) do slots[el].killed.mark:Hide() end
	end
	if InCombatLockdown() then
		-- Once per combat: sliders call this on every step
		if not saidWait then
			saidWait = true
			ns.say("totem bar changes wait until combat ends")
		end
	end
	layout()
end

-- Positioning
movable = ns.Positioning.mover({ frame = bar, label = "Totem bar", cfg = cfg, ranges = RANGES,
	size = { key = "size", step = 2, from = function(c)
		local from = look()
		c.sizeFollow = false
		return from
	end },
	shown = function() return barOn() and (hasTotems or (preview and preview.all)) end,
	place = layout,
	lock = function() ns.retryAfterCombat("totem bar layout", layout) end,
	describe = function()
		local c = cfg()
		return string.format("Totem bar: size %d, scale %.2f, opacity %.0f%%", (look()), c.scale, c.alpha * 100)
	end })

-- Quick Keybind Mode (Blizzard's): the bar shows, empty slots included. Keys are caught on our own
-- plain frame and bound with SetBinding: calling Blizzard's QuickKeybindButtonTemplateMixin from
-- addon code taints its key handling. OK saves (SaveBindings), Cancel undoes (LoadBindings).
local catcher = CreateFrame("Frame", nil, UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:EnableMouse(true)
catcher:EnableKeyboard(true)
catcher:EnableMouseWheel(true)
catcher:Hide()

local function kbTooltip()
	local tip, command = QuickKeybindTooltip, catcher.command
	if not (tip and command) then return end
	tip:SetOwner(catcher, "ANCHOR_RIGHT")
	GameTooltip_AddHighlightLine(tip, GetBindingName(command))
	local key = GetBindingKey(command)
	if key then
		GameTooltip_AddInstructionLine(tip, GetBindingText(key))
		GameTooltip_AddNormalLine(tip, ESCAPE_TO_UNBIND)
	else
		GameTooltip_AddErrorLine(tip, NOT_BOUND)
		GameTooltip_AddNormalLine(tip, PRESS_KEY_TO_BIND)
	end
	tip:Show()
end

local function kbLeave()
	if catcher.layer then catcher.layer.glow:SetAlpha(0.5) end
	catcher.command, catcher.layer = nil, nil
	catcher:Hide()
	if QuickKeybindTooltip then QuickKeybindTooltip:Hide() end
end

local function kbEnter(button, command, layer)
	if not kbOpen or InCombatLockdown() then return false end
	if not catcher.pad then
		catcher.pad = true
		if catcher.EnableGamePadButton then pcall(catcher.EnableGamePadButton, catcher, true) end
	end
	catcher.command, catcher.layer = command, layer
	catcher:ClearAllPoints()
	catcher:SetAllPoints(button)
	catcher:Show()
	layer.glow:SetAlpha(1)
	kbTooltip()
	return true
end

local function kbSay(text)
	if QuickKeybindFrame and QuickKeybindFrame.SetOutputText then QuickKeybindFrame:SetOutputText(text) end
end

local function kbBind(input)
	local command = catcher.command
	if not command or InCombatLockdown() then return end
	local ctx = C_KeyBindings and C_KeyBindings.GetBindingContextForAction
		and C_KeyBindings.GetBindingContextForAction(command)
	local key1, key2 = GetBindingKey(command, nil, ctx)
	if input == "ESCAPE" then
		if not key1 then return end
		SetBinding(key1, nil, ctx)
		if key2 then SetBinding(key2, command, ctx) end
		kbSay(KEY_UNBOUND)
	else
		-- The screenshot key stays the screenshot key; lone modifiers wait for their key
		if GetBindingFromClick and GetBindingFromClick(input) == "SCREENSHOT" then return end
		local key = GetConvertedKeyOrButton and GetConvertedKeyOrButton(input) or input
		if IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key) then return end
		key = CreateKeyChordStringUsingMetaKeyState and CreateKeyChordStringUsingMetaKeyState(key) or key
		local was = GetBindingAction(key)
		if key1 then SetBinding(key1, nil, ctx) end
		if key2 then SetBinding(key2, nil, ctx) end
		if SetBinding(key, command, ctx) then
			if key2 and key2 ~= key then SetBinding(key2, command, ctx) end
			local lost = was and was ~= "" and was ~= command and not GetBindingKey(was, nil, ctx)
			if lost then kbSay(KEY_UNBOUND_ERROR:format(GetBindingName(was))) else kbSay(KEY_BOUND) end
		else
			if key1 then SetBinding(key1, command, ctx) end
			if key2 then SetBinding(key2, command, ctx) end
		end
	end
	refreshKeys()
	kbTooltip()
end

catcher:SetScript("OnLeave", kbLeave)
catcher:SetScript("OnKeyDown", function(_, key)
	-- The screenshot key takes a screenshot: Blizzard's keybind frame underneath takes every key
	if GetBindingFromClick and GetBindingFromClick(key) == "SCREENSHOT" then
		if Screenshot then Screenshot() end
		return
	end
	kbBind(key)
end)
catcher:SetScript("OnGamePadButtonDown", function(_, button) kbBind(button) end)
catcher:SetScript("OnMouseUp", function(_, button)
	if button ~= "LeftButton" and button ~= "RightButton" then kbBind(button) end
end)
catcher:SetScript("OnMouseWheel", function(_, delta) kbBind(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)

local function setKeybindMode(open)
	kbOpen = open
	if not open then kbLeave() end
	for _, el in ipairs(ELEMENTS) do
		slots[el].keys.glow:SetShown(open)
		slots[el].keys.glow:SetAlpha(0.5)
	end
	for _, e in pairs(extras) do
		e.keys.glow:SetShown(open)
		e.keys.glow:SetAlpha(0.5)
	end
	refreshSlots()
	layout()
end

local kbHooked = false
local function hookQuickKeybind()
	local f = QuickKeybindFrame
	if kbHooked or not f then return end
	kbHooked = true
	f:HookScript("OnShow", function() setKeybindMode(true) end)
	f:HookScript("OnHide", function() setKeybindMode(false) end)
	if f:IsShown() then setKeybindMode(true) end
end
local kbEvents = CreateFrame("Frame")
kbEvents:SetScript("OnEvent", function(self, _, name)
	if name ~= "Blizzard_QuickKeybind" then return end
	hookQuickKeybind()
	if kbHooked then self:UnregisterEvent("ADDON_LOADED") end
end)

-- Tooltips and hover on the slot buttons
for _, el in ipairs(ELEMENTS) do
	local s = slots[el]
	s.button:SetScript("OnEnter", function(self)
		hover(s)
		if kbEnter(self, s.command, s.keys) then return end
		if noTips() then return end
		local c = cfg()
		local ok, d = ns.try("totem bar: tooltip", GetTotemDuration, s.slot)
		if not (ok and d) and c.mode ~= "everything" then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if ok and d then
			ns.try("totem bar: tooltip", GameTooltip.SetTotem, GameTooltip, s.slot)
		else
			local action = multiAction(s.slot)
			if not C_ActionBar.HasAction(action) then GameTooltip:SetText(NAME[el] .. ": no totem picked")
			else ns.try("totem bar: tooltip", GameTooltip.SetAction, GameTooltip, action) end
		end
		GameTooltip:Show()
	end)
	s.button:SetScript("OnLeave", function() GameTooltip:Hide(); hover(s) end)
	s.arrow:SetScript("OnEnter", function() hover(s) end)
	s.arrow:SetScript("OnLeave", function() hover(s) end)
end
-- Hover mode: wrapped after the scripts above are set (setting a script later would drop the wrap)
for _, el in ipairs(ELEMENTS) do
	wrapHover(slots[el].button, HOVER_ENTER)
	wrapHover(slots[el].arrow, HOVER_ENTER)
	wrapHover(slots[el].popout.strip)
end
-- Alt+Z hides the whole UI, in combat too, and drops hidden frames from the hover driver: a picker
-- taken along must close when the bar shows again, via an explicitly protected child that stays
-- shown (a wrapped script runs only on such a frame)
local onShow = CreateFrame("Frame", nil, bar, "SecureFrameTemplate")
SecureHandlerWrapScript(onShow, "OnShow", picker, [[
	if owner:GetAttribute("sf-hovermode") then owner:RunAttribute("sf-open", 0) end
]])
-- The holder hidden (off, the on-off toggle in combat too): every picker closes, so none comes back open
SecureHandlerWrapScript(bar:GetParent(), "OnHide", picker, [[ owner:RunAttribute("sf-open", 0) ]])

for _, e in pairs(extras) do
	e.button:SetScript("OnEnter", function(self)
		if e == call then hover(setSlot) end
		if kbEnter(self, e.command, e.keys) then return end
		if noTips() then return end
		local c = cfg()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not ns.try("totem bar: tooltip", GameTooltip.SetSpellByID, GameTooltip, e.spell) then
			GameTooltip:SetText(C_Spell.GetSpellName(e.spell) or e.key)
		end
		if e.key == "Recall" then
			if not knows(e.spell) then GameTooltip:AddLine("Not learned yet", 0.6, 0.6, 0.6) end
			GameTooltip:AddLine("Right-click: dismiss all totems (no GCD, but no mana returned)", 1, 0.82, 0, true)
		elseif TS.count() > 1 then
			if c.setSwitch == "cycle" then
				GameTooltip:AddLine("Right-click: next totem set", 1, 0.82, 0, true)
			else
				GameTooltip:AddLine("Right-click or Alt+click: choose a totem set", 1, 0.82, 0, true)
			end
		end
		GameTooltip:Show()
	end)
	e.button:SetScript("OnLeave", function()
		GameTooltip:Hide()
		if e == call then hover(setSlot) end
	end)
end
setSlot.arrow:SetScript("OnEnter", function() hover(setSlot) end)
setSlot.arrow:SetScript("OnLeave", function() hover(setSlot) end)
-- After the scripts above, as the slots'
wrapHover(call.button, HOVER_ENTER)
wrapHover(setSlot.arrow, HOVER_ENTER)
wrapHover(setSlot.popout.strip)

-- A slot's end flashes as ns.Totems.endOptions says (dur: the totem's last duration object; nil in
-- previews)
local function playEnds(s, dur, ended, killed)
	local c = cfg()
	local o = ended and ns.Totems.endOptions(c.ended, "ended")
	if o then s.expired:play(dur, o) end
	o = killed and ns.Totems.endOptions(c.killed, "killed")
	if o then s.killed:play(dur, o) end
end

-- Killed early: a slot's last duration object says how much time the totem had left; endFlash
-- turns that into a curve, so a totem that ran out shows no flash. Our own dismissals and an
-- immediate recast don't flash. ns.Totems tells the ends while the bar is on (synced from layout).
ns.Totems.wants(barOn)
ns.Totems.subscribe(function(event, slot, was)
	if event ~= "gone" or preview then return end
	local s = bySlot[slot]
	if not s.button:IsShown() then return end
	if s.button:IsVisible() then ns.Sounds.play(cfg().ended.sound, "totembar", nil, true) end
	playEnds(s, was, true, true)
end)

-- Events
-- After one of our casts: refresh once ns.Totems has recorded the slot (its handler may run after ours)
local casts, refreshQueued = {}, false
local function refreshAfterCast(spell)
	casts[spell] = true
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0, function()
		refreshQueued = false
		local totem = false
		for slot = 1, 4 do
			local id = not totem and ns.Totems.spellInSlot(slot)
			if id and casts[id] then totem = true end
		end
		wipe(casts)
		if totem then refresh() end
	end)
end

local function onEvent(_, event, arg1, ...)
	if event == "PLAYER_TOTEM_UPDATE" then
		TB.range.totemChanged(not isSecret(arg1) and arg1 or nil)
		refresh()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local _, spell = ...
		if isSecret(spell) or type(spell) ~= "number" then return end
		refreshAfterCast(spell)
	elseif event == "ACTIONBAR_SLOT_CHANGED" then
		local base = multiAction(1, 1) - 1
		if not isSecret(arg1) and type(arg1) == "number" and (arg1 == 0 or (arg1 > base and arg1 <= base + 12)) then
			refresh()
		end
	elseif event == "UPDATE_BINDINGS" then
		refreshKeys()
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		refreshGCD()
	elseif event == "SPELLS_CHANGED" then
		-- A newly known totem, Call or Recall changes the resolve signatures: main lays out again
		nameBindings()
	else
		layout()
	end
end

-- Only for the class; its first layout comes with the HUD's
function TB.start()
	local ev = CreateFrame("Frame")
	events = ns.eventsWhile(ev, { "PLAYER_ENTERING_WORLD", "PLAYER_TOTEM_UPDATE", "SPELLS_CHANGED",
		"ACTIONBAR_SLOT_CHANGED", "UPDATE_MULTI_CAST_ACTIONBAR", "UPDATE_BINDINGS", "SPELL_UPDATE_COOLDOWN",
		{ "UNIT_SPELLCAST_SUCCEEDED", "player" } })
	ev:SetScript("OnEvent", onEvent)
	-- At start, not at the first layout, which waits out a fight if the load comes in one
	events(barOn())
	-- Never left over the bar in combat, taking the keyboard
	ns.onCombatStart(kbLeave)
	ns.onCombatEnd(function()
		saidWait = false
		closePopouts()
		movable.update()
	end)
	bar:HookScript("OnShow", function() ticker:Show() end)
	bar:HookScript("OnHide", function() ticker:Hide() end)
	ticker:SetShown(bar:IsVisible())
	TB.range.start()
	hookQuickKeybind()
	if not kbHooked then ns.registerEvent(kbEvents, "ADDON_LOADED") end
	nameBindings()
end

TB.MODES = { { "blizzard", "Blizzard's" }, { "active", "Active totems" }, { "everything", "Everything" } }
-- Refused in combat (false): the slots would draw the new mode while their buttons keep the old one
function TB.setMode(mode)
	if ns.inCombat() then return false end
	local c = cfg()
	c.mode = mode
	if mode == "everything" then c.cast, c.arrows, c.call, c.recall = true, true, true, true end
	return true
end
-- Left-click casting and the arrows are secure attributes and buttons, set at layout: refused in
-- combat as the mode is, so the drawn bar never disagrees with what a click does
function TB.setButtonSetting(key, on)
	if ns.inCombat() then return false end
	cfg()[key] = on
	return true
end
function TB.modeName()
	for _, m in ipairs(TB.MODES) do if m[1] == cfg().mode then return m[2] end end
	return "?"
end
function TB.pickTexture(el, set) return C_ActionBar.GetActionTexture(multiAction(SLOT[el], set)) end
function TB.known(el)
	local ids = {}
	for _, p in ipairs(slots[el].popout.buttons) do
		if p:IsShown() and p.spellID and p.spellID ~= 0 then table.insert(ids, p.spellID) end
	end
	if #ids > 0 then return ids end
	return ns.Totems.knownTotems(SLOT[el])
end
TB.look = look
function TB.hasTotems() return hasTotems end

-- Preview mode: slots drawn in the requested states on plain frames; showing slots and the bar
-- happens in layout()
local PREVIEW_STATES = { "down", "expiring", "killed", "ranout", "empty" }
local PREVIEW_WARNING = { earth = { "empty" }, fire = { "empty" }, water = { "down", range = true },
	air = { "down", range = "in" } }
-- Each slot's totem in a preview: seconds left of its length (fire's under Magma Totem's 20 s, the shortest)
TB.PREVIEW_LEFT = { earth = { 250, 300 }, fire = { 12, 30 }, water = { 83, 300 }, air = { 165, 300 } }

local function paintSlot(s, rec)
	local c, v, st = cfg(), s.vis, rec.st
	local shown = s.button:IsShown()
	local pick = C_ActionBar.GetActionTexture(multiAction(s.slot))
	if isSecret(pick) then pick = nil end
	local icon = pick or TOTEM_ICON[s.el]
	s.badge:Hide()
	s.killed:setIcon(icon)
	s.expired:setIcon(icon)
	TB.range.setIcon(s, icon)
	-- The out of range mark where the bar draws it, over a pick that buffs you (or none picked); in range
	-- while it's on
	local id = pickSpell(s.slot)
	local which = rec.range == "in" and "in" or "out"
	TB.range.standIn(s, rec.range and c.range and shown and (id == nil or TB.range.covers(s.el, id))
		and (which == "out" or c.rangeShow == "both" and c.rangeShape ~= "none"), s.button:GetWidth(), which)
	v.icon:SetTexture(icon)
	if st == "down" or st == "expiring" then
		s.killed.mark:Hide()
		TB.paintDown(v)
		local left, life = TB.PREVIEW_LEFT[s.el][1], TB.PREVIEW_LEFT[s.el][2]
		if st == "expiring" then left = 5 end
		s.timer:setExpire(expireOpts(c, pickSpell(s.slot)), icon)
		liftWarning(s)
		s.timer:setTime(rec.at - (life - left), life)
		return rec.at + left
	end
	s.timer:clear()
	v:SetAlpha(c.mode == "everything" and 1 or 0)
	TB.paintEmpty(v, c, s.el, pick)
end

function paintPreview()
	for _, el in ipairs(ELEMENTS) do
		local rec = preview.states[el]
		if rec then paintSlot(slots[el], rec) end
	end
end

-- opts: the preview's (unlearned: show every slot); nil as it ends
local function showPreview(opts)
	if opts then
		preview = { all = opts.unlearned, states = preview and preview.states or {} }
		TB.range.preview(true)
	elseif preview then
		preview = nil
		TB.range.preview(false)
		for _, el in ipairs(ELEMENTS) do
			local s = slots[el]
			s.killed:stop()
			s.expired:stop()
			-- A totem that went meanwhile isn't news: no end flash; ns.Totems forgets it quietly
			if s.dur then
				local ok, d = ns.try("totem bar: duration", GetTotemDuration, s.slot)
				if ok and d == nil then ns.Totems.forget(s.slot) end
			end
			s.dur = nil
		end
	end
end

local function previewSteps(el, mode)
	if mode == "busy" then
		local steps = {}
		for _, st in ipairs(PREVIEW_STATES) do table.insert(steps, { st }) end
		return steps
	end
	return { mode == "warnings" and PREVIEW_WARNING[el] or { "down" } }
end

local function previewSlot(el, st, at, range, moment)
	if not preview then return end
	local rec = { st = st, at = at, range = range }
	preview.states[el] = rec
	local s = slots[el]
	if st ~= "killed" then s.killed:stop() end
	if st ~= "ranout" then s.expired:stop() end
	local ends = paintSlot(s, rec)
	if moment and s.button:IsShown() then playEnds(s, nil, st == "ranout", st == "killed") end
	return ends
end

-- /sf debug
function TB.debug()
	local c = cfg()
	local mc = MultiCastActionBarFrame
	local gok, ginfo = pcall(C_ActionBar.GetActionCooldown, multiAction(SLOT.earth))
	local g = not gok and "error" or type(ginfo) ~= "table" and "none"
		or isSecret(ginfo.isOnGCD) and "secret" or tostring(ginfo.isOnGCD)
	local driver, wants = ns.visibilityDriverOf(bar), visibilityDriver()
	driver = tostring(driver) .. (driver ~= wants and " (wants " .. tostring(wants) .. ")" or "")
	ns.say("totem bar mode %s, show %s, driver %s, shown %s, totems known %s, set %d of %d (header %s, picks %s), "
		.. "earth isOnGCD %s; TotemFrame parent %s alpha %s; Totem Action Bar parent %s",
		c.mode, c.show, driver, tostring(bar:IsShown()), tostring(hasTotems),
		TS.active(), TS.count(), tostring(picker:GetAttribute("sf-set")),
		TS.picksRefused() and "refused" or "allowed", g,
		TotemFrame and TotemFrame:GetParent() and (TotemFrame:GetParent():GetName() or "?") or "none",
		TotemFrame and string.format("%.2f", TotemFrame:GetAlpha()) or "-",
		mc and (mc:GetParent() == hiddenParent and "hidden" or (mc:GetParent() and mc:GetParent():GetName() or "?"))
			or "none")
	TB.range.debug()
end

Bars.register("totembar", { label = "Totem bar", cfg = cfg, saved = "totemBar", defaults = TB.DEFAULTS,
	ranges = TB.RANGES, choices = CHOICES, on = barOn, secure = true,
	whileOff = { frame = hiddenParent, noun = function()
		local f = MultiCastActionBarFrame
		return f and f:GetParent() == hiddenParent and "Blizzard's Totem Action Bar" or nil
	end, stays = function()
		local f = MultiCastActionBarFrame
		return f and replacesBlizzard() and cfg().mode == "everything" and f:GetParent() ~= hiddenParent
			and "Blizzard's Totem Action Bar" or nil
	end },
	parts = { "border", "uptime", "gcd", "text", "bar", "glow", "pop", "pressed" },
	-- Its theme can draw its own border
	ownLabel = function(part)
		if part == "border" and TB.skin.owns("border") then return "Totem bar (its theme)" end
	end,
	movable = movable,
	hud = { show = showPreview, slots = ELEMENTS, steps = previewSteps, step = previewSlot } })
MOD.register(TB)
