-- Options kit: the standard blocks
local _, ns = ...
local E, G, Bars, P = ns.Elements, ns.Groups, ns.Bars, ns.Profiles
local W = ns.Widgets

local OP, Page = ns.Options, ns.Page
local K = OP.kit
local showWhen, setTip = Page.showWhen, Page.setTip
local LABEL_W = Page.LABEL_W
local pct, int, px = Page.pct, Page.int, Page.px
local perFrame, relayout, retime, reglow = K.perFrame, K.relayout, K.retime, K.reglow

-- Styles
local function resolve(owner) if type(owner) == "function" then return owner() end return owner end

local function globalRow(p, label, tip, get, set, anchor, shown)
	local row = p:checkbox(label, tip, get, set, shown)
	local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	b:SetText("Edit Global styles")
	b:SetSize(math.max(100, (b:GetTextWidth() or 0) + 24), 22)
	b:SetPoint("LEFT", row.check.Text, "RIGHT", 12, 0)
	b:SetScript("OnClick", function() OP.openGlobal(anchor) end)
	setTip(b, "Edit Global styles", "These settings in Global settings.")
	return row
end

local function ownStyle(p, owner, part, after)
	p:owns({ style = part, owner = owner, after = after })
end

local function followRow(p, owner, part, after, label, shown)
	ownStyle(p, owner, part, after)
	return globalRow(p, label or "Same as Global", "Use the global style.",
		function() local o = resolve(owner); return o ~= nil and ns.Style.follows(o, part) end,
		function(v)
			local o = resolve(owner)
			if o == nil then return end
			ns.Style.setFollow(o, part, v)
			after()
		end, part, shown)
end

local function styleRows(p, owner, part, after)
	local S = ns.Style
	ownStyle(p, owner, part, after)
	local r = {}
	function r.style() return S.read(resolve(owner), part) end
	function r.own() local o = resolve(owner); return o == nil or not S.follows(o, part) end
	function r.get(field)
		if type(S.PARTS[part].defaults[field]) == "table" then return function() return r.style()[field] end end
		return function() return S.value(resolve(owner), part, field) end
	end
	function r.set(field) return function(v)
		local o = resolve(owner)
		if o == nil and owner ~= nil then return end
		S.set(o, part, field, v)
		after()
	end end
	return r
end

-- Who can have their own style of part: lead (Elements, Groups or nil), then the bars that can
local function ownersText(lead, part)
	local names = Bars.nouns(function(bar) return tContains(bar.parts, part) end, lead)
	return "This is the default. " .. (ns.OptionsArt.wordList(names):gsub("^%l", string.upper)) .. " may override it."
end

-- A slider over a registered { min, max, step, soft = { low, high } }; styleSlider: a style field's
local function rangeSlider(p, r, label, tip, fmt, get, set, shown)
	return p:slider(label, tip, r[1], r[2], r[3] or 1, fmt, get, set, shown, r.soft)
end
local function styleSlider(p, part, field, label, tip, fmt, get, set, shown)
	return rangeSlider(p, ns.Style.PARTS[part].ranges[field], label, tip, fmt, get, set, shown)
end

local function ownLine(p, part)
	p:text(function() return "Currently using their own: " .. table.concat(ns.Style.ownStyles(part), ", ") end,
		function() return #ns.Style.ownStyles(part) > 0 end)
end

local function choiceRows(p, r, part, field, label, tip, shown)
	local S = ns.Style
	local function now() return S.choice(part, field, r.style()[field]) end
	local function key() return now().key end
	local set = r.set(field)
	local function list()
		local out = {}
		for _, e in ipairs(S.offered(part, field, key())) do table.insert(out, { e.key, e.name }) end
		return out
	end
	local row = p:dropdown(label, tip, list, key, set, shown, 190, function(_, root)
		root:SetScrollMode(400)
		for i, sec in ipairs(S.sections(part, field, key())) do
			if sec.name then
				if i > 1 then root:CreateDivider() end
				root:CreateTitle(sec.name)
			end
			for _, e in ipairs(sec.list) do
				root:CreateRadio(e.name, function() return key() == e.key end, function() set(e.key) end)
			end
		end
	end)
	local f = p:row(22)
	ns.OptionsArt.expBadge(f, S.field(part, field).name):SetPoint("LEFT", f, "LEFT", LABEL_W, 0)
	p:add(f, 22, showWhen(function() return now().experimental end, shown))
	return now, row
end

local function reloadLine(p, keys, verb, shown)
	p:text(function()
		local names = {}
		for _, key in ipairs(keys()) do table.insert(names, ns.OptionsArt.elementName(key)) end
		return table.concat(names, " and ") .. " " .. verb(#names) .. " after a /reload."
	end, showWhen(function() return #keys() > 0 end, shown))
end

local function isElement(owner) return type(owner) == "string" and E.ALL[owner] ~= nil end
local function barOf(owner) return type(owner) == "string" and Bars.get(owner) or nil end

-- Style block tiles: a bar's from its registration, an element's icon, else Global's
local function tilesOf(owner)
	local bar = barOf(resolve(owner))
	return bar and (bar.tiles or {})
end
local function tileIcon(owner)
	local o = resolve(owner)
	local tiles = tilesOf(o)
	if tiles then return tiles.icon end
	return isElement(o) and E.ALL[o].icon or 136026
end
local function tileBorder(owner)
	local o = resolve(owner)
	local tiles = tilesOf(o)
	if tiles and tiles.border then return tiles.border() end
	if isElement(o) then return E.borderFor(o) end
	return ns.Style.read(o, "border")
end

-- A style block's preview: pooled tiles in the owner's styles; framed adds its element frame.
local PREVIEW_SIZE, SCHOOL_GAP = 40, 72
local NO_FRAME = { look = "none" }
local function previewTiles(f, owner, x, bySchool, framed)
	local pool, held = ns.OptionsArt.tilePool, {}
	f:HookScript("OnHide", function()
		while #held > 0 do pool.release(table.remove(held)) end
	end)
	return function()
		local o = resolve(owner)
		local schools = {}
		if not isElement(o) and bySchool() then
			local only = tilesOf(o) and tilesOf(o).schools
			for _, sc in ipairs(ns.OptionsArt.SCHOOLS) do
				if not only or tContains(only, sc.key) then table.insert(schools, sc) end
			end
		end
		local n = math.max(#schools, 1)
		while #held > n do pool.release(table.remove(held)) end
		while #held < n do table.insert(held, pool.acquire(f, PREVIEW_SIZE)) end
		local border = tileBorder(owner)
		local x0 = type(x) == "function" and x() or x
		for i, t in ipairs(held) do
			local sc = schools[i]
			t:wear(o, { border = border, frame = not framed and NO_FRAME or nil })
			t:icon(sc and sc.icon or tileIcon(o))
			t:school(sc and sc.key or isElement(o) and ns.StyleArt.elementSchool(o) or nil)
			t:point("LEFT", f, "LEFT", x0 + (i - 1) * SCHOOL_GAP, 0)
		end
		return held
	end
end

-- The HUD lays out only out of combat, so a change made in combat reaches it when combat ends;
-- previews here take it at once.
local function borderRows(p, owner, after, label, shown)
	after = after or relayout
	local r = styleRows(p, owner, "border", after)
	if owner ~= nil then followRow(p, owner, "border", after, label, shown) end
	local look
	local tiles = tilesOf(owner)
	if not tiles or tiles.icon then
		local f = p:row(52)
		p:label(f, "Preview")
		local sync = previewTiles(f, owner, LABEL_W + 24, function() return look().bySchool end)
		p:add(f, 52, showWhen(r.own, shown), sync)
	end
	local border = p:checkbox("Border", "A border around each icon.", r.get("show"), r.set("show"),
		showWhen(r.own, shown))
	p:sub(border, function() return r.style().show end, function()
		local menu
		look, menu = choiceRows(p, r, "border", "look", "Border style")
		local function uses(field) return function() return ns.StyleArt.uses(look(), field) end end
		p:sub(menu, nil, function()
			styleSlider(p, "border", "size", "Border size", "Thickness in screen pixels.", px, r.get("size"),
				r.set("size"), uses("size"))
			p:color("Border colour", "Colour and opacity.", r.get("color"), r.set("color"), uses("color"))
		end)
	end)
end

-- Art frames: part "frame" round each icon, "groupframe" round a group or bar.
-- opts: shown; spacing = { get, set, min, max, size, enabled } offers a repeating style's spacing.
local NO_REACH = { left = 0, right = 0, top = 0, bottom = 0 }
local function frameRows(p, owner, part, after, opts)
	after = after or relayout
	opts = opts or {}
	local S, FR = ns.Style, ns.Frames
	local shown = opts.shown
	local wip = p:row(22)
	ns.OptionsArt.expBadge(wip, "Art frames"):SetPoint("LEFT", wip, "LEFT", LABEL_W, 0)
	p:add(wip, 22, shown)
	local r = styleRows(p, owner, part, after)
	if owner ~= nil then followRow(p, owner, part, after, nil, shown) end
	local own = showWhen(r.own, shown)
	local function key() local o = resolve(owner); return type(o) == "string" and o or nil end
	local function look() return S.look(part, r.style().look) end
	local function framed() return not look().none end
	local showAll = false
	local function offered(all)
		local out, cur, has = {}, look(), false
		for _, e in ipairs(FR.available(part, key(), all)) do
			table.insert(out, e)
			if e == cur then has = true end
		end
		if not has then table.insert(out, cur) end
		return out
	end
	if part == "frame" then
		local f = p:row(52)
		p:label(f, "Preview")
		local function reach() return FR.usable(look()) and look().reach or NO_REACH end
		local function height()
			local rc = reach()
			return math.max(52, math.ceil((1 + rc.top + rc.bottom) * PREVIEW_SIZE) + 8)
		end
		local sync = previewTiles(f, owner,
			function() return LABEL_W + 24 + math.ceil(reach().left * PREVIEW_SIZE) end, function() return false end, true)
		p:add(f, height, own, function()
			f:SetHeight(height())
			sync()
		end)
	end
	local set = r.set("look")
	local fields = S.field(part, "look")
	local function menu(_, root)
		root:SetScrollMode(400)
		local k = key()
		local secs, at = {}, {}
		local function section(id, name)
			if not at[id] then
				at[id] = { name = name, list = {} }
				table.insert(secs, at[id])
			end
			return at[id]
		end
		section("lead")
		if k then section("mine", "Made for " .. ns.OptionsArt.elementName(k)) end
		for _, g in ipairs(fields.groups) do section(g[1], g[2]) end
		for _, e in ipairs(offered(showAll)) do
			local m = FR.madeFor(e, k)
			local id = e.none and "lead" or m == true and "mine" or m == false and "others" or e.group or "lead"
			table.insert(section(id, id == "others" and "Made for others" or nil).list, e)
		end
		local first = true
		for _, sec in ipairs(secs) do
			if #sec.list > 0 then
				if sec.name then
					if not first then root:CreateDivider() end
					root:CreateTitle(sec.name)
				end
				first = false
				for _, e in ipairs(sec.list) do
					root:CreateRadio(e.name, function() return look() == e end, function() set(e.key) end)
				end
			end
		end
	end
	local styleRow = p:dropdown(fields.name, nil, function()
		local out = {}
		for _, e in ipairs(offered(showAll)) do table.insert(out, { e.key, e.name }) end
		return out
	end, function() return look().key end, set, own, 190, menu)
	local exp = p:row(22)
	ns.OptionsArt.expBadge(exp, fields.name):SetPoint("LEFT", exp, "LEFT", LABEL_W, 0)
	p:add(exp, 22, showWhen(function() return look().experimental end, own))
	p:sub(styleRow, nil, function()
		p:checkbox("Show all styles", "Also styles made for something else.", function() return showAll end,
			function(v) showAll = v; OP.refresh() end, function() return #offered(true) > #offered(false) end)
		local function tints() return framed() and look().uses.color end
		p:color("Art frame colour", "Tints the art. White keeps its own colours.", r.get("color"), r.set("color"), tints,
			true)
		styleSlider(p, part, "alpha", "Art frame opacity", nil, pct, r.get("alpha"), r.set("alpha"), framed)
		if part == "frame" and owner ~= nil then
			-- The spacing a style's art needs to clear its neighbours; art drawn under them needs none
			local function room()
				local o, l = resolve(owner), look()
				if l.layer == "under" or not FR.usable(l) then return nil end
				local g = G.of(o)
				if not (g and #g.members > 1) then return nil end
				local rc, size = l.drawn or l.reach, G.size(g)
				local n = g.orientation == "vertical" and rc.top + rc.bottom or rc.left + rc.right
				n = math.ceil(n * size)
				return n > 0 and n or nil
			end
			p:text(function()
				local n = room() or 0
				if n > P.GROUP_RANGES.spacing[2] then return "Its art runs over its neighbours at any spacing." end
				return string.format("Needs about %d spacing in its group to clear its neighbours.", n)
			end, function() return room() ~= nil end)
		end
		local sp = opts.spacing
		if sp then
			local function fit()
				local l = look()
				if l.none or not FR.usable(l) then return nil end
				local n = FR.fitSpacing(l, sp.size())
				return n and math.floor(n + 0.5)
			end
			local f = p:row(28)
			f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			f.text:SetTextColor(0.72, 0.72, 0.72)
			f.text:SetPoint("LEFT", 4, 0)
			local use = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			use:SetSize(60, 22)
			use:SetText("Use")
			use:SetPoint("LEFT", f.text, "RIGHT", 10, 0)
			use:SetScript("OnClick", function()
				local n = fit()
				if n then sp.set(math.min(math.max(n, sp.min), sp.max)) end
			end)
			setTip(use, "Use", "Sets Spacing to this.")
			p:add(f, 28, function() return fit() ~= nil end, function()
				local n = fit() or 0
				f.text:SetText(string.format("Fits at Spacing %d.", n))
				use:SetEnabled(sp.get() ~= n and (not sp.enabled or sp.enabled()))
			end)
		end
		if opts.note then p:text(opts.note, framed) end
	end)
end

-- Whether a bar draws a group frame of its own
local function barFramed(bar) return tContains(Bars.get(bar).parts, "groupframe") end

-- popSchool is its own setting, not a style field, so it stays whether or not the element
-- follows Global.
local function popSchoolRow(p, key, shown)
	local function get()
		local v = E.setting(key, "popSchool")
		return ns.THEME.color[v] and v or "own"
	end
	local function set(v)
		E.opts(key).popSchool = v ~= "own" and v or nil
		reglow()
	end
	p:owns({ elem = key, name = "popSchool", after = reglow })
	local axis = ns.THEME.axis
	p:dropdown(axis.name, "The " .. axis.lower .. " its pop and School material glow take.", function()
		local own = ns.StyleArt.elementSchool(key, true)
		local out = { { "own", "Its own" } }
		for _, sc in ipairs(ns.OptionsArt.SCHOOLS) do
			table.insert(out, { sc.key, sc.name })
			if sc.key == own then out[1][2] = "Its own (" .. sc.name .. ")" end
		end
		return out
	end, get, set, shown, 190)
end

local function glowBlock(p, owner)
	local after = reglow
	p:header("Pulsing glow style")
	p:anchor("glow")
	local r = styleRows(p, owner, "glow", after)
	if owner == nil then
		p:text("Every pulsing glow. " .. ownersText("Elements", "glow"))
	else followRow(p, owner, "glow", after) end
	local own = showWhen(r.own)
	local f = p:row(64)
	p:label(f, "Preview")
	local look
	local sync = previewTiles(f, owner, LABEL_W + 24, function() return look().bySchool end)
	p:add(f, 64, own, function()
		for _, t in ipairs(sync()) do t:glow(true) end
	end)
	if isElement(owner) then popSchoolRow(p, owner, showWhen(function() return look().bySchool end)) end
	local menu
	look, menu = choiceRows(p, r, "glow", "look", "Style", nil, own)
	local function uses(field)
		return function() local l = look(); return l.uses[field] and not (l.fields and l.fields[field]) end
	end
	p:sub(menu, nil, function()
		p:color("Colour", "Colour and opacity. " .. ns.CLASS.help.glowColour, r.get("color"), r.set("color"),
			uses("color"))
		styleSlider(p, "glow", "speed", "Pulse length", "One pulse, in seconds.", Page.secs, r.get("speed"), r.set("speed"),
			uses("speed"))
		for _, e in ipairs(ns.Style.choices("glow", "look")) do
			local names = {}
			for field in pairs(e.fields or {}) do table.insert(names, field) end
			table.sort(names)
			for _, field in ipairs(names) do
				local fd = e.fields[field]
				local fmt = type(fd.format) == "function" and fd.format
					or function(v) return string.format(fd.format, v) end
				styleSlider(p, "glow", field, fd.name, fd.tip, fmt, r.get(field), r.set(field),
					function() return look() == e end)
			end
		end
		local setLow = r.set("low")
		-- Shows 1 - low: right only while low ranges 0 to 1
		styleSlider(p, "glow", "low", "Pulse depth", "How much it fades between pulses. 0% is steady.", pct,
			function() return 1 - r.style().low end, function(v) setLow(1 - v) end, uses("low"))
		styleSlider(p, "glow", "width", "Thickness", "How far in from the edges it reaches.", pct, r.get("width"),
			r.set("width"), uses("width"))
		styleSlider(p, "glow", "strength", "Intensity", "How bright it is. Above 100% it adds light.", pct,
			r.get("strength"), r.set("strength"), uses("strength"))
	end)
	reloadLine(p, function() return ns.Effects.auraGlowStale(owner) end,
		function(n) return n == 1 and "changes glow" or "change glow" end, own)
	if owner == nil then ownLine(p, "glow") end
end

-- part "resetpop": a reset's own pop, its sample playing the "reset" kind; it follows the element's pop
local function popBlock(p, owner, kind, part)
	part = part or "pop"
	local reset = part ~= "pop"
	local f, sync
	local function playPop()
		for _, t in ipairs(sync()) do t:pop(kind) end
	end
	local after = perFrame(function()
		E.applyTimers()
		OP.refresh()
		if f and f:IsVisible() then playPop() end
	end)
	p:header(reset and "Reset pop style" or "Pop style")
	p:anchor(part)
	local r = styleRows(p, owner, part, after)
	-- Colour is for Ready and Ran out only; a warning's pop keeps its own.
	local colored = ns.StyleArt.POP_KINDS[kind].byStyle
	local function burst() return ns.Style.choice(part, "burst", r.style().burst) end
	local function bySchool()
		return (colored and r.style().colorBy == "school") or burst().bySchool or false
	end
	if owner == nil then
		p:text("The burst when something happens: " .. ns.CLASS.help.pop .. ". "
			.. ownersText("Elements", "pop"))
	elseif reset then
		p:checkbox("Same as Pop style", "Use this element's pop style.",
			function() return ns.Style.follows(resolve(owner), part) end,
			function(v) ns.Style.setFollow(resolve(owner), part, v); after() end)
	else followRow(p, owner, "pop", after) end
	local own = showWhen(r.own)
	f = p:row(56)
	p:label(f, "Try it")
	sync = previewTiles(f, owner, LABEL_W + 16, bySchool)
	local play = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	play:SetSize(80, 22)
	play:SetText("Play")
	play:SetScript("OnClick", playPop)
	p:add(f, 56, own, function()
		local list = sync()
		play:ClearAllPoints()
		play:SetPoint("LEFT", list[#list].box, "RIGHT", 24, 0)
	end)
	if isElement(owner) and not reset then popSchoolRow(p, owner, showWhen(bySchool)) end
	if colored then
		local color, colorRow = choiceRows(p, r, part, "colorBy", "Colour", ns.CLASS.help.popColour, own)
		p:sub(colorRow, function() return color().key == "event" and burst().bySchool end, function()
			p:text("By school suits this burst.")
		end)
	end
	choiceRows(p, r, part, "flash", "Flash", "Over the icon.", own)
	local axis = ns.THEME.axis
	local _, burstRow = choiceRows(p, r, part, "burst", "Burst", "Around the icon. " .. axis.name .. " effect: each "
		.. axis.lower .. " its own.", own)
	p:sub(burstRow, function() return burst().uses.reach end, function()
		styleSlider(p, part, "reach", "Reach", "How far the burst spreads.", pct, r.get("reach"), r.set("reach"))
	end)
	local motion, motionRow = choiceRows(p, r, part, "motion", "Motion", "How the icon moves.", own)
	p:sub(motionRow, function() return motion().uses.size end, function()
		styleSlider(p, part, "size", "Motion distance", "How far it grows, hops or shakes.", pct, r.get("size"),
			r.set("size"))
	end)
	styleSlider(p, part, "speed", "Speed", nil, pct, r.get("speed"), r.set("speed"), own)
	if owner == nil then ownLine(p, "pop") end
end

-- Cast states' paint (_CastStates): part power or range; cover: over Blizzard's aura button, an overlay only
local CAST_LOOKS = { { "tint", "Tint" }, { "overlay", "Overlay" }, { "both", "Both" } }
local function castStyleBlock(p, owner, state, cover)
	local CS = ns.CastStates
	local st = CS.STATES[state]
	local part = st.part
	p:header(st.name .. " style")
	p:anchor(part)
	local r = styleRows(p, owner, part, relayout)
	if owner == nil then
		p:text(st.global .. " " .. ownersText("Elements", part))
	else followRow(p, owner, part, relayout) end
	if cover and cover.note then p:text(cover.note) end
	local ranged = owner == nil or CS.has(owner, "range")
	local own = showWhen(r.own)
	if cover then
		styleSlider(p, part, "overlay", "Overlay", nil, pct, r.get("overlay"), r.set("overlay"), own)
	else
		local showAs = p:dropdown("Show as", state == "power" and ranged and "Out of range wins over this." or nil,
			CAST_LOOKS, r.get("look"), r.set("look"), own, 140)
		local function uses(field)
			return function()
				local v = r.style().look
				return v == field or v == "both"
			end
		end
		p:sub(showAs, nil, function()
			styleSlider(p, part, "overlay", "Overlay", nil, pct, r.get("overlay"), r.set("overlay"), uses("overlay"))
			styleSlider(p, part, "tint", "Tint", nil, pct, r.get("tint"), r.set("tint"), uses("tint"))
		end)
	end
	if state == "power" then
		styleSlider(p, part, "ring", "Ring", ranged and "The blue ring, shown even when out of range." or "The blue ring.",
			pct, r.get("ring"), r.set("ring"), own)
	end
	if owner == nil then ownLine(p, part) end
end

-- Pressed (_Pressed): its style; on Global, its own switch first
local function pressedStyleBlock(p, owner, after)
	after = after or relayout
	local PR = ns.Pressed
	p:header("Pressed style")
	p:anchor("pressed")
	local r = styleRows(p, owner, "pressed", after)
	if owner == nil then
		p:text("Lights an icon while you hold down the key or mouse button that casts its spell. "
			.. ownersText("Elements", "pressed"))
		p:owns({ general = "pressed.on", changed = function() return not PR.globalOn() end,
			reset = function() PR.setGlobalOn(true) end, after = after })
		p:checkbox("Show when pressed", "Elements and the totem bar set to \"Same as Global\" follow this.",
			PR.globalOn, function(v) PR.setGlobalOn(v); after() end)
	else followRow(p, owner, "pressed", after) end
	local own = showWhen(r.own)
	local f = p:row(52)
	p:label(f, "Preview")
	local sync = previewTiles(f, owner, LABEL_W + 24, function() return false end)
	p:add(f, 52, own, function()
		for _, t in ipairs(sync()) do t:pressed(r.style()) end
	end)
	local look = choiceRows(p, r, "pressed", "look", "Show as", nil, own)
	local function uses(field) return showWhen(function() return ns.StyleArt.uses(look(), field) end, own) end
	p:color("Colour", nil, r.get("color"), r.set("color"), uses("color"), true)
	styleSlider(p, "pressed", "strength", "Strength", nil, pct, r.get("strength"), r.set("strength"), uses("strength"))
	styleSlider(p, "pressed", "size", "Thickness", "In screen pixels.", px, r.get("size"), r.set("size"), uses("size"))
	if owner == nil then ownLine(p, "pressed") end
end

-- Pressed's choice for an element or a bar: bind() registers its use in the block and returns its get and set;
-- tip, the dropdown's
local USE_ON = { { "global", "Same as Global (on)" }, { "on", "On" }, { "off", "Off" } }
local USE_OFF = { { "global", "Same as Global (off)" }, { "on", "On" }, { "off", "Off" } }
local function pressedChoice(p, bind, tip)
	local PR = ns.Pressed
	p:header("Pressed")
	local get, set = bind()
	local row = p:dropdown("Show when pressed", tip, function() return PR.globalOn() and USE_ON or USE_OFF end,
		get, set, nil, 190)
	local go = Page.goLink(row, "Style", function() p:goTo("pressed") end)
	go:SetPoint("LEFT", row.dropdown, "RIGHT", 10, 0)
	local item = p.items[#p.items]
	local refresh = item.refresh
	item.refresh = function()
		refresh()
		go:SetShown(PR.useOn(get()) and p.anchors ~= nil and p.anchors.pressed ~= nil)
	end
end

local function fontChoices(fonts)
	local out = {}
	for _, f in ipairs(fonts) do
		local path = f[3]
		table.insert(out, { f[1], f[2], init = path and function(button)
			local obj = ns.Media.menuFont(path)
			if not obj then return end
			local fs = button.fontString
			fs:SetFontObject(obj)
			fs:SetTextToFit(fs:GetText())
		end })
	end
	return out
end
local function textBlock(p, owner, after)
	after = after or relayout
	p:header("Text style")
	local r = styleRows(p, owner, "text", after)
	if owner == nil then
		p:anchor("text")
		p:text("Timers, counts and keys. " .. ownersText(nil, "text"))
	else followRow(p, owner, "text", after) end
	local own = showWhen(r.own)
	local function problem() return ns.Media.fontProblem(r.style().font) end
	-- Remade only when the font list is new: a repaint asks for it every time
	local fonts, choices
	local font = p:dropdown("Font", nil, function()
		local now = ns.Media.fonts(r.style().font)
		if now ~= fonts then fonts, choices = now, fontChoices(now) end
		return choices
	end, r.get("font"), r.set("font"), own, 200)
	p:sub(font, function() return problem() ~= nil end, function()
		p:text(function() return problem() or "" end)
	end)
	p:dropdown("Outline", nil, ns.Media.OUTLINES, r.get("outline"), r.set("outline"), own, 160)
	p:checkbox("Shadow", "A dark shadow under the text.", r.get("shadow"), r.set("shadow"), own)
	if owner == nil then ownLine(p, "text") end
end

local function barRows(p, owner, after)
	after = after or relayout
	local r = styleRows(p, owner, "bar", after)
	if owner then followRow(p, owner, "bar", after) end
	local own = showWhen(r.own)
	local c = ns.THEME.color[ns.THEME.sample]
	local bars, choices
	local texture = p:dropdown("Texture", nil, function()
		local now = ns.Media.bars(owner)
		if now == bars then return choices end
		local out = {}
		for _, b in ipairs(now) do
			table.insert(out, { b[1], b[2], init = function(button)
				local tex = button:AttachTexture()
				tex:SetSize(64, 10)
				tex:SetPoint("LEFT", button.fontString, "RIGHT", 8, 0)
				local path, atlas = ns.Media.barOf(b[1])
				if atlas then tex:SetAtlas(path) else tex:SetTexture(path) end
				tex:SetVertexColor(c[1], c[2], c[3])
			end })
		end
		bars, choices = now, out
		return out
	end, r.get("texture"), r.set("texture"), own, 200)
	local function problem() return ns.Media.barProblem(owner) end
	p:sub(texture, function() return problem() ~= nil end, function()
		p:text(function() return problem() or "" end)
	end)
end
local function barBlock(p)
	p:header("Bar texture")
	p:anchor("bar")
	p:text(ns.CLASS.help.bars .. " "
		.. ownersText(nil, "bar"))
	barRows(p, nil)
	ownLine(p, "bar")
end

local TEXT_POS = { { "auto", "Auto" }, { "center", "Centre" }, { "topleft", "Top left" }, { "bottom", "Bottom" } }
-- In the icon on an edge, or out of it on a side across the group's flow (_Timers): one menu, two fields
local function barPosition(p, key, tg, ts)
	local function choices()
		local col = key ~= nil and ns.Widgets.laidInColumn(key)
		return { { "in bottom", "In the icon, bottom" }, { "in top", "In the icon, top" },
			{ "out bottom", col and "Left of the icon" or "Below the icon" },
			{ "out top", col and "Right of the icon" or "Above the icon" } }
	end
	local place, edge, setPlace, setEdge = tg("barPlace"), tg("barEdge"), ts("barPlace"), ts("barEdge")
	return p:dropdown("Bar position", nil, choices,
		function() return (place() == "out" and "out" or "in") .. " " .. (edge() == "top" and "top" or "bottom") end,
		function(v)
			local where, side = v:match("^(%a+) (%a+)$")
			setPlace(where)
			setEdge(side)
		end, nil, 180)
end

local function timerSettings(p, title, key, part, after, note, first, barPlaced)
	after = after or retime
	local cant = ns.Timer.cant(key, part)
	p:header(title)
	local r = styleRows(p, key, part, after)
	local style, tg, ts, own = r.style, r.get, r.set, r.own
	local function canHave(name) return showWhen(function() return not cant[name] and own() end) end
	local function on(field) return function() return style()[field] end end
	if not key then p:anchor(part) end
	if first then first() end
	if note then p:text(note) end
	if key then followRow(p, key, part, after) end
	for _, why in pairs(cant) do p:text(why, own) end
	local text = p:checkbox("Countdown text", "Numbers counting down.", tg("text"), ts("text"), canHave("text"))
	p:sub(text, on("text"), function()
		styleSlider(p, part, "textSize", "Text size", nil, int, tg("textSize"), ts("textSize"))
		p:color("Text colour", nil, tg("textColor"), ts("textColor"))
		p:dropdown("Text position", "Auto: centred, or top-left on an icon that also shows a cooldown.", TEXT_POS,
			tg("textPos"), ts("textPos"), nil, 140)
		p:dropdown("Time format", "How minutes show. Minutes round up; the last minute always counts seconds.", {
			{ 0, "2m, then seconds" }, { 120, "1:31 in the last 2 minutes" },
			{ 300, "1:31 in the last 5 minutes" }, { 600, "1:31 in the last 10 minutes" },
		}, tg("abbrev"), ts("abbrev"), nil, 220)
		local colored = p:checkbox("Colour by time left", "The numbers change colour near the end.", tg("timeColors"),
			ts("timeColors"))
		local function seconds(v) return string.format("%d s", v) end
		p:sub(colored, on("timeColors"), function()
			styleSlider(p, part, "soon", "Soon", "Seconds left when the first colour starts.", seconds, tg("soon"),
				ts("soon"))
			p:color("Soon colour", nil, tg("soonColor"), ts("soonColor"), nil, true)
			styleSlider(p, part, "now", "Now", "Seconds left when the second colour starts.", seconds, tg("now"),
				ts("now"))
			p:color("Now colour", nil, tg("nowColor"), ts("nowColor"), nil, true)
		end)
		styleSlider(p, part, "tenths", "Tenths below", "Tenths of a second under this many seconds.",
			function(v) return v == 0 and "Off" or seconds(v) end, tg("tenths"), ts("tenths"))
	end)
	local swipe = p:checkbox("Swipe", "A shade that sweeps round the icon.", tg("swipe"), ts("swipe"), canHave("swipe"))
	p:sub(swipe, on("swipe"), function()
		styleSlider(p, part, "swipeAlpha", "Swipe darkness", nil, pct, tg("swipeAlpha"), ts("swipeAlpha"))
		p:checkbox("Swipe darkens as time runs out", "Off: it lightens, like most cooldowns.", tg("swipeReverse"),
			ts("swipeReverse"))
	end)
	local bar = p:checkbox("Time bar", "A bar along an edge that drains.", tg("bar"), ts("bar"), canHave("bar"))
	p:sub(bar, on("bar"), function()
		styleSlider(p, part, "barHeight", "Bar height", nil, px, tg("barHeight"), ts("barHeight"))
		if key == nil or ns.Timer.canPlaceOut(key) then
			local position = barPosition(p, key, tg, ts)
			p:sub(position, function() return style().barPlace == "out" end, function()
				styleSlider(p, part, "barGap", "Bar gap",
					"From the icon, at the default icon size; it grows with the icon.", px, tg("barGap"), ts("barGap"))
			end)
			if key == nil then p:text("In a column group: left of the icon for below, right for above.") end
		else
			p:dropdown("Bar edge", nil, { { "bottom", "Bottom" }, { "top", "Top" } }, tg("barEdge"), ts("barEdge"),
				function() return not (barPlaced and barPlaced()) end, 140)
		end
		local colour = p:dropdown("Bar colour", nil, { { true, ns.THEME.axis.name .. " colour" }, { false, "Custom" } },
			tg("barElement"), ts("barElement"), nil, 160)
		p:sub(colour, function() return not style().barElement end, function()
			p:color("Custom bar colour", nil, tg("barColor"), ts("barColor"))
		end)
	end)
	if key and not Bars.get(key) and not cant.bar and not ns.Timer.canPlaceOut(key) then
		p:text("Its time bar stays in the icon.", function()
			return style().bar and style().barPlace == "out"
		end)
	end
	if not key then ownLine(p, part) end
end

-- Bars take it with their timers' style
local function gcdBlock(p, key)
	local function after() E.applyTimers(); E.refreshAll(); OP.refresh() end
	p:header("Global cooldown")
	local r = styleRows(p, key, "gcd", after)
	if key then followRow(p, key, "gcd", after)
	else
		p:anchor("gcd")
		p:text(ownersText("Elements", "gcd"))
	end
	p:checkbox("Show global cooldown", "The sweep after every cast, as on action bars.", r.get("show"), r.set("show"),
		showWhen(r.own))
	if not key then ownLine(p, "gcd") end
end

K.globalRow, K.ownersText, K.ownLine, K.borderRows = globalRow, ownersText, ownLine, borderRows
K.rangeSlider, K.styleSlider = rangeSlider, styleSlider
K.frameRows, K.barFramed = frameRows, barFramed
K.timerSettings, K.gcdBlock, K.glowBlock, K.popBlock = timerSettings, gcdBlock, glowBlock, popBlock
K.castStyleBlock, K.pressedStyleBlock, K.pressedChoice = castStyleBlock, pressedStyleBlock, pressedChoice
K.textBlock, K.barRows, K.barBlock = textBlock, barRows, barBlock

-- Element blocks
local SHOW_CHOICES = K.SHOW_CHOICES
local function db() return P.getDB() end
-- An element's setting: name, or a field of its state or event table name (_Profiles)
function K.eopt(p, key, name, field, after)
	after = after or relayout
	p:owns({ elem = key, name = name, field = field, after = after })
	return function() return E.setting(key, name, field) end,
		function(v) E.setSetting(key, name, field, v); after() end
end
local eopt = K.eopt
local function eread(key, name, field) return function() return E.setting(key, name, field) end end
-- A slider over the setting's registered range
local function eslider(p, key, label, tip, fmt, shown, name, field)
	local get, set = eopt(p, key, name, field)
	return rangeSlider(p, E.range(key, name, field), label, tip, fmt, get, set, shown)
end

-- An element's group menu: its groups, or New group; after() follows a choice
local function groupMenu(key, after)
	return function(_, root)
		for _, g in ipairs(db().groups) do
			root:CreateRadio(g.name, function() return G.of(key) == g end, function()
				if G.of(key) ~= g then G.placeElement(key, g.id) end
				if after then after() end
			end)
		end
		root:CreateButton("New group", function()
			G.placeElement(key, "new")
			if after then after() end
		end)
	end
end

local ON_TIP = "Turned off, it keeps its group and settings."
K.ON_TIP = ON_TIP

-- Power badge on the header icon while off
local BADGE, BADGE_FACE, BADGE_SIGN, OFF_ALPHA = 20, { 0.09, 0.075, 0.06 }, { 0.75, 0.73, 0.7 }, 0.4
local BADGE_EDGE, BADGE_EDGE_HOVER = { 0.36, 0.29, 0.19 }, { 0.72, 0.58, 0.34 }
local BANNER_OFF = 0.6
local function powerBadge(parent, title, tip)
	local b = CreateFrame("Button", nil, parent)
	setTip(b, title, tip)
	b:SetSize(BADGE, BADGE)
	b.edge = W.disc(b, "ARTWORK", 0)
	b.edge:SetAllPoints()
	local face = { W.disc(b, "ARTWORK", 1), W.disc(b, "ARTWORK", 3), b:CreateTexture(nil, "ARTWORK", nil, 4) }
	face[1]:SetSize(BADGE - 2, BADGE - 2)
	face[1]:SetPoint("CENTER")
	local sign = { W.disc(b, "ARTWORK", 2), b:CreateTexture(nil, "ARTWORK", nil, 5) }
	sign[1]:SetSize(12, 12)
	sign[1]:SetPoint("CENTER", 0, -1)
	face[2]:SetSize(8, 8)
	face[2]:SetPoint("CENTER", sign[1])
	face[3]:SetSize(6, 5)
	face[3]:SetPoint("BOTTOM", sign[1], "TOP", 0, -4)
	sign[2]:SetSize(2, 7)
	sign[2]:SetPoint("BOTTOM", sign[1], "CENTER", 0, 0)
	for _, t in ipairs(face) do t:SetColorTexture(BADGE_FACE[1], BADGE_FACE[2], BADGE_FACE[3], 1) end
	for _, t in ipairs(sign) do t:SetColorTexture(BADGE_SIGN[1], BADGE_SIGN[2], BADGE_SIGN[3], 1) end
	local function edge(c) b.edge:SetColorTexture(c[1], c[2], c[3], 1) end
	edge(BADGE_EDGE)
	b:HookScript("OnEnter", function() edge(BADGE_EDGE_HOVER) end)
	b:HookScript("OnLeave", function() edge(BADGE_EDGE) end)
	return b
end
-- On in the page header: never in a folding block
local function heroSwitch(h, key)
	if not h.previewIcon then return end
	local function get() return E.isOn(key) end
	local function set(v) E.setOn(key, v) end
	local sw = Page.pillSwitch(h, get, set, "On", ON_TIP, "GameFontNormalLarge")
	sw:SetPoint("TOPLEFT", h.tags, "BOTTOMLEFT", -2, -6)
	sw:SetFrameLevel(h:GetFrameLevel() + 6)
	local flip = sw.flip
	local function title() return E.isOn(key) and "Turn off" or "Turn on" end
	local hit = CreateFrame("Button", nil, h)
	hit:SetAllPoints(h.icon)
	hit:SetFrameLevel(h:GetFrameLevel() + 5)
	hit:SetScript("OnClick", flip)
	setTip(hit, title, ON_TIP)
	local lit = hit:CreateTexture(nil, "HIGHLIGHT")
	lit:SetAllPoints()
	lit:SetColorTexture(1, 1, 1, 0.08)
	local badge = powerBadge(h, title, ON_TIP)
	badge:SetPoint("CENTER", h.icon, "BOTTOMRIGHT", -2, 2)
	badge:SetFrameLevel(h:GetFrameLevel() + 7)
	badge:SetScript("OnClick", flip)
	function h.afterRefresh()
		local on = E.isOn(key)
		sw:show(on)
		h.icon:SetDesaturated(not on)
		h.icon:SetAlpha(on and 1 or OFF_ALPHA)
		h.iconEdge:SetAlpha(on and 1 or OFF_ALPHA)
		h.banner:SetDesaturated(not on)
		local v = on and 1 or BANNER_OFF
		h.banner:SetVertexColor(v, v, v)
		badge:SetShown(not on)
	end
	h.afterRefresh()
end
local SHOW_TIP_PAGE = "Groups have their own Show on the Groups & Layout page; an element shows only when both "
	.. "allow it. Everything visible shows while positioning is unlocked."

-- Every element and bar page's two sections: what it does, then how it looks
function K.behaviourSection(p) p:section("Functionality and behaviour") end
function K.styleSection(p) p:section("Style") end

-- Every element page in one order: header, Display, Idle, its own settings and states, then Style.
local function elementDisplay(p, key)
	p.resetAll = {
		text = function() return "Reset " .. ns.OptionsArt.elementName(key) end,
		ask = function() ns.ElementPages.askReset(key) end,
	}
	heroSwitch(p:hero(key), key)
	-- On sits in the header, so the page's Reset all resets it, not Display's
	p:owns({ elem = key, name = "on", label = "On", reset = function()
		if ns.inCombat() then return false end
		E.setOn(key, E.default(key, "on"))
	end })
	p:callout("Not learned yet, so it isn't on screen.",
		function() return not E.isLearned(key) and not ns.Spells.otherRace(E.ALL[key].race) end)
	p:callout("Not your race, so it isn't on screen.",
		function() return not E.isLearned(key) and ns.Spells.otherRace(E.ALL[key].race) end)
	K.behaviourSection(p)
	p:header("Display")
	-- Offered while off too: a choice to set before turning it on
	p:dropdown("Show", SHOW_TIP_PAGE, SHOW_CHOICES, function() return E.showMode(key) end,
		function(v) E.setShow(key, v) end, nil, 140)
	p:owns({ elem = key, name = "show", label = "Show", reset = function()
		if ns.inCombat() then return false end
		E.setShow(key, E.default(key, "show"))
	end })
	local groupRow = p:dropdown("Group",
		"Which group it sits in. Groups are arranged on the Groups & Layout page; ungrouped elements aren't on screen.",
		{}, function() local g = G.of(key); return g and g.id .. ":" .. g.name or "" end, function() end, nil, 140,
		groupMenu(key))
	pcall(groupRow.dropdown.SetDefaultText, groupRow.dropdown, "Ungrouped")
	local edit = CreateFrame("Button", nil, groupRow, "UIPanelButtonTemplate")
	edit:SetSize(110, 22)
	edit:SetPoint("LEFT", groupRow.dropdown, "RIGHT", 8, 0)
	edit:SetText("Group settings")
	edit:SetScript("OnClick", function() local g = G.of(key); if g then ns.Options.openGroup(g.id) end end)
	setTip(edit, "Group settings", "This group's settings on the Groups & Layout page.")
	local item = p.items[#p.items]
	local refresh = item.refresh
	item.refresh = function()
		refresh()
		edit:SetShown(G.of(key) ~= nil)
	end
end

-- Idle block, from the element's def (idleChoices, idleText, idleExtra, idleKeep).
local function idleBlock(p, def)
	local key, choices = def.key, def.idleChoices
	local function when() return E.setting(key, "idleWhen") end
	p:header("Idle")
	local hidden = ". At 0% it's hidden and keeps its place in the group."
	local whenRow
	if choices then
		local options, tips = {}, {}
		for _, c in ipairs(choices) do
			table.insert(options, { c[1], c[2] })
			if c[4] then table.insert(tips, c[4]) end
		end
		p:text(function()
			for _, c in ipairs(choices) do
				if c[1] == when() then
					return c[3]:format(def.idleAlso or "") .. (c[1] == "never" and "." or hidden)
				end
			end
			return ""
		end)
		local whenGet, whenSet = eopt(p, key, "idleWhen")
		whenRow = p:dropdown("Idle when", table.concat(tips, " "), options, whenGet, whenSet, nil, 230)
	else
		p:text((def.idleText or "Idle while it isn't up") .. hidden)
	end
	local function rows()
		local extra = def.idleExtra
		if extra then
			local extraGet, extraSet = eopt(p, key, extra.name, extra.field)
			p:dropdown(extra.label, extra.tip, extra.choices, extraGet, extraSet, nil, 230)
		end
		eslider(p, key, "Idle opacity", "Its opacity while idle, every part.", pct, nil, "idleAlpha")
		local keeps = def.idleKeep
		if not keeps then return end
		p:text("Keep these parts at full opacity even when idle:", nil, "Full opacity",
			"Still follows its group's opacity.")
		for _, k in ipairs(keeps) do
			local keepGet, keepSet = eopt(p, key, "idleKeep", k[1])
			p:checkbox(k[2], k[3], keepGet, keepSet)
			if k[4] then p:text("Not learned yet.", showWhen(k[4])) end
		end
	end
	if whenRow then p:sub(whenRow, function() return when() ~= "never" end, rows) else rows() end
end

-- The Style section: timers() (its timer blocks), then the style blocks
local function styleBlocks(p, key, timers)
	local e = E.ALL[key]
	K.styleSection(p)
	if timers then timers() end
	p:header("Border style")
	K.borderRows(p, key, relayout)
	if e.effects.glow then glowBlock(p, key) end
	if e.effects.pop then
		popBlock(p, key, e.effects.popKind or "ready")
		if ns.Style.PARTS.resetpop.has(key) then popBlock(p, key, "reset", "resetpop") end
	end
	local CS = ns.CastStates
	for _, state in ipairs(CS.ORDER) do
		if CS.has(key, state) then castStyleBlock(p, key, state, CS.covered(key)) end
	end
	if ns.Pressed.has(key) then pressedStyleBlock(p, key) end
	p:header("Art frame style")
	K.frameRows(p, key, "frame", relayout)
end

-- States and events (the shapes: _Profiles). A block's owner is an element (its key) or a bar (its
-- name); it offers the fields the owner's defaults declare, and is left out when there are none.
-- opts.tips: a row's tip by field, over the standard one.
local function store(p, owner, after)
	local s = { owner = owner }
	if E.ALL[owner] then
		function s.get(name, field) return eread(owner, name, field) end
		function s.opt(name, field) return eopt(p, owner, name, field, after) end
		function s.default(name) return E.default(owner, name) end
		function s.range(name, field) return E.range(owner, name, field) end
	else
		local bar = Bars.get(owner)
		after = after or relayout
		function s.get(name, field)
			return function()
				local v = bar.cfg()[name]
				if field then return v[field] end
				return v
			end
		end
		function s.opt(name, field)
			p:owns({ bar = owner, name = name, field = field, after = after })
			return s.get(name, field), function(v)
				local c = bar.cfg()
				if field then c[name][field] = v else c[name] = v end
				after()
			end
		end
		function s.default(name) return bar.defaults[name] end
		function s.range(name, field)
			local r = bar.ranges and bar.ranges[name]
			if field then r = r and r[field] end
			return r
		end
	end
	function s.has(name, field)
		local d = s.default(name)
		if field == nil then return d ~= nil end
		return type(d) == "table" and d[field] ~= nil
	end
	return s
end

local function tipOf(opts, field, standard)
	return opts.tips and opts.tips[field] or standard
end
-- A Style link beside the switch row just added, while it's on: to this page's block of part
local function styleLink(p, row, part, on)
	local go = Page.goLink(row, "Style", function() p:goTo(part) end)
	go:SetPoint("LEFT", row.check.Text, "RIGHT", 10, 0)
	row.styleLink = go
	local item = p.items[#p.items]
	local refresh = item.refresh
	item.refresh = function()
		refresh()
		go:SetShown(on() and p.anchors ~= nil and p.anchors[part] ~= nil)
	end
end
K.styleLink = styleLink

-- Its pop and pulsing glow switches link to their style
local LINKED = { pop = "pop", glow = "glow" }
-- link: the style part its Style link goes to, over LINKED's
local function check(p, s, name, field, label, tip, shown, link)
	if not s.has(name, field) then return end
	local get, set = s.opt(name, field)
	local row = p:checkbox(label, tip, get, set, shown)
	if link or LINKED[field] then styleLink(p, row, link or LINKED[field], get) end
	return row
end
-- A sound menu with Play beside it; choices(current): its list
local function soundPicker(p, label, tip, get, set, shown, choices, channel)
	local SN = ns.Sounds
	local function test(v) SN.test(v, channel and channel()) end
	local row = p:dropdown(label, tip, function() return choices(get()) end, function() return get() or "none" end,
		function(v) set(v); test(v) end, shown, 200)
	local play = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	play:SetSize(60, 22)
	play:SetPoint("LEFT", row.dropdown, "RIGHT", 8, 0)
	play:SetText("Play")
	play:SetScript("OnClick", function() test(get()) end)
	local item = p.items[#p.items]
	local refresh = item.refresh
	item.refresh = function()
		refresh()
		play:SetEnabled(SN.playable(get()))
	end
	return row
end
-- A state's or event's sound, when its owner declares one; its menu from ns.Sounds
local function soundRow(p, s, name, label, tip, shown)
	if not s.has(name, "sound") then return end
	local get, set = s.opt(name, "sound")
	return soundPicker(p, label, tip, get, set, shown, ns.Sounds.choicesFor(s.owner, name))
end

-- Global's Sounds: who picks their own (elements, then the bars with a sound setting) and the channel
local function hasSound(t)
	for k, v in pairs(t) do
		if k == "sound" or (type(v) == "table" and hasSound(v)) then return true end
	end
	return false
end
local function soundsBlock(p)
	local SN = ns.Sounds
	local owners = Bars.nouns(function(bar) return hasSound(bar.defaults or {}) end, "Elements")
	p:header("Sounds")
	p:text(ns.OptionsArt.wordList(owners) .. " pick their own sounds, on their pages. All start at None.")
	p:dropdown("Channel", "Master plays even with sound effects off.", SN.CHANNELS, SN.channel, function(v)
		SN.setChannel(v)
		OP.refresh()
	end, nil, 160)
end

-- The looks a state shows, in this order; %s in a tip: opts.noun ("icon" or "slot")
local LOOKS = {
	{ "grey", "Grey icon", "Desaturate the icon." },
	{ "ring", "Red ring", "A red ring inside the icon edge." },
	{ "fade", "Fade in and out" },
	{ "tint", "Red tint", "Tint the icon red." },
	{ "glow", "Pulsing glow", "A glow inside the %s that pulses." },
}
local function lookRows(p, s, name, opts, shown)
	for _, l in ipairs(LOOKS) do
		local tip = tipOf(opts, l[1], l[3])
		check(p, s, name, l[1], l[2], tip and tip:format(opts.noun or "icon"), shown)
	end
end

-- A state's looks in a block of the page's own (the fields owner's defaults declare under name); opts
-- as lookRows'
function K.lookRows(p, owner, name, opts, shown)
	opts = opts or {}
	lookRows(p, store(p, owner, opts.after), name, opts, shown)
end

-- warn: opts.title, text (a line above its looks), on = { label, tip } (its switch, when it has
-- one), noun, after
local function warnBlock(p, owner, opts)
	local s = store(p, owner, opts.after)
	if not s.has("warn") then return end
	p:header(opts.title)
	if opts.text then p:text(opts.text) end
	local function rows()
		lookRows(p, s, "warn", opts)
		check(p, s, "warn", "pop", "Pop", tipOf(opts, "pop"))
		soundRow(p, s, "warn", "Sound", tipOf(opts, "sound"))
	end
	if s.has("warn", "on") then
		local get, set = s.opt("warn", "on")
		local on = p:checkbox(opts.on[1], opts.on[2], get, set)
		p:sub(on, get, rows)
	else rows() end
end

-- ready: opts.glowTip, blocked = { label, tip } (its pop while it can't be used)
local BLOCKED = { { "grey", "Greyed pop" }, { "none", "Nothing" } }
local function readyBlock(p, owner, opts)
	opts = opts or {}
	local s = store(p, owner, opts.after)
	if not s.has("ready") then return end
	p:header("Ready")
	local pop = check(p, s, "ready", "pop", "Pop", "The moment it comes off cooldown.")
	if pop and opts.blocked and s.has("ready", "blocked") then
		p:sub(pop, s.get("ready", "pop"), function()
			local get, set = s.opt("ready", "blocked")
			p:dropdown(opts.blocked[1], opts.blocked[2], BLOCKED, get, set, nil, 150)
		end)
	end
	check(p, s, "ready", "glow", "Pulsing glow", opts.glowTip or "While it's off cooldown.")
	soundRow(p, s, "ready", "Sound", "The moment it comes off cooldown.")
end

-- An experimental badge under the row just added (feature: its name in About's list)
local function badgeRow(p, feature)
	local f = p:row(22)
	ns.OptionsArt.expBadge(f, feature):SetPoint("LEFT", f, "LEFT", LABEL_W, 0)
	p:add(f, 22)
end

-- The rows of a word by an icon (W.styleWord's settings, declared by W.WORD)
local function wordRows(p, key, shown)
	local posGet, posSet = eopt(p, key, "wordPos")
	p:dropdown("Position", nil, ns.Widgets.WORD.positions, posGet, posSet, shown, 160)
	eslider(p, key, "Text size", "At the default icon size; it grows with the icon.", int, shown, "wordSize")
	local colorGet, colorSet = eopt(p, key, "wordColor")
	p:color("Text colour", nil, colorGet, colorSet, shown)
	eslider(p, key, "Text X offset", nil, px, shown, "wordX")
	eslider(p, key, "Text Y offset", nil, px, shown, "wordY")
end
K.wordRows = wordRows

-- reset: a cooldown's early end by a talent (def.reset.talent). Its pop and sound take the place of
-- Ready's when it plays.
local function resetBlock(p, def)
	local owner = def.key
	local s = store(p, owner)
	if not s.has("reset") then return end
	p:header("Reset")
	badgeRow(p, "Reset")
	p:text("When its cooldown ends early.")
	local talent = ns.Spells.name(def.reset.talent)
	p:text("Needs " .. talent .. ".", showWhen(function() return not def.resetKnown end))
	check(p, s, "reset", "pop", "Pop", "Takes the place of Ready's pop.", nil, "resetpop")
	local text = check(p, s, "reset", "text", "Text", "Shows your words by the icon for a moment.")
	if text then
		p:sub(text, s.get("reset", "text"), function()
			local get, set = s.opt("reset", "words")
			p:textbox("Words", nil, get, set, ns.Cooldowns.RESET_WORDS_MAX)
			eslider(p, owner, "Time shown", "How long the words stay before they fade.", Page.secs, nil, "reset", "secs")
			wordRows(p, owner)
		end)
	end
	soundRow(p, s, "reset", "Sound", "Takes the place of Ready's sound.")
end
K.resetBlock = resetBlock

-- active: opts.title, text, on = { label, tip } (its switch, when it has one), extra(s, p) (rows under
-- its glow), soundBadge (an experimental badge under its sound: the feature's name); shown with a text
-- even with no fields
local function activeRows(p, s, opts)
	check(p, s, "active", "pop", "Pop", tipOf(opts, "pop"))
	check(p, s, "active", "glow", "Pulsing glow", tipOf(opts, "glow"))
	if opts.extra then opts.extra(s, p) end
	local sound = soundRow(p, s, "active", "Sound", tipOf(opts, "sound"))
	if sound and opts.soundBadge then badgeRow(p, opts.soundBadge) end
end
local function activeBlock(p, owner, opts)
	local s = store(p, owner, opts.after)
	if not (s.has("active") or opts.text) then return end
	p:header(opts.title)
	if opts.text then p:text(opts.text) end
	if not s.has("active", "on") then return activeRows(p, s, opts) end
	local get, set = s.opt("active", "on")
	local on = p:checkbox(opts.on[1], opts.on[2], get, set)
	p:sub(on, get, function() activeRows(p, s, opts) end)
end

-- ended (it ran out); its sound plays for either end
local function ranOutBlock(p, owner, opts)
	local s = store(p, owner, opts.after)
	if not s.has("ended") then return end
	p:header("Ran out")
	if s.has("ended", "flash") then
		local get, set = s.opt("ended", "flash")
		local flash = p:checkbox("Flash when it runs out", "Its icon, greyed under its colour, with an hourglass.", get, set)
		p:sub(flash, get, function()
			check(p, s, "ended", "pop", "Pop", "The icon bursts for a moment.")
			check(p, s, "ended", "glow", "Pulsing glow", "In its colour.")
		end)
	else
		check(p, s, "ended", "pop", "Pop when it runs out",
			tipOf(opts, "endPop", "It pops and fades the moment it runs out."))
	end
	soundRow(p, s, "ended", "Sound when it ends", tipOf(opts, "endSound"))
end

-- expire, then Ran out: opts.afterSecs(s) (rows of its own first in the run under Warn in the last),
-- warns() (whether its looks can show; default: Warn in the last isn't off), noun, after
local function expiringBlock(p, owner, opts)
	opts = opts or {}
	local s = store(p, owner, opts.after)
	if not s.has("expire") then return end
	p:header("Expiring")
	local r = s.range("expire", "secs")
	local secs, setSecs = s.opt("expire", "secs")
	local warnIn = rangeSlider(p, r, "Warn in the last", "Seconds before it runs out. Zero turns the warning off.",
		function(v) return v == 0 and "Off" or string.format("%d s", v) end, secs, setSecs)
	local warns = opts.warns or function() return (secs() or 0) > 0 end
	p:sub(warnIn, nil, function()
		if opts.afterSecs then opts.afterSecs(s) end
		lookRows(p, s, "expire", opts, warns)
		local bar = check(p, s, "expire", "bar", "Bar colour", "The time bar takes this colour in the last seconds.",
			warns)
		if bar and s.has("expire", "barColor") then
			p:sub(bar, s.get("expire", "bar"), function()
				local get, set = s.opt("expire", "barColor")
				p:color("Colour", nil, get, set)
			end)
		end
		check(p, s, "expire", "text", "Red countdown", "The countdown turns red in the last seconds.", warns)
	end)
	ranOutBlock(p, owner, opts)
end

-- An event whose one setting is its sound: opts.title, tip, after, badge (as soundBadge)
local function soundBlock(p, owner, name, opts)
	local s = store(p, owner, opts.after)
	if not s.has(name, "sound") then return end
	p:header(opts.title)
	soundRow(p, s, name, "Sound", opts.tip)
	if opts.badge then badgeRow(p, opts.badge) end
end

-- killed: opts.title, flash = { label, tip }, noun, after
local function killedBlock(p, owner, opts)
	local s = store(p, owner, opts.after)
	if not s.has("killed") then return end
	local noun = opts.noun or "icon"
	p:header(opts.title or "Killed early")
	local get, set = s.opt("killed", "flash")
	local flash = p:checkbox(opts.flash[1], opts.flash[2], get, set)
	p:sub(flash, get, function()
		check(p, s, "killed", "pop", "Pop", ("The %s bursts for a moment."):format(noun))
		check(p, s, "killed", "glow", "Pulsing glow", tipOf(opts, "glow", "In red."))
		check(p, s, "killed", "mark", "Cross until recast",
			("A red cross stays over the %s until you recast it, up to 5 s."):format(noun))
	end)
end

local COUNT_POINTS = { { "BOTTOMRIGHT", "Bottom right" }, { "BOTTOMLEFT", "Bottom left" }, { "TOPRIGHT", "Top right" },
	{ "TOPLEFT", "Top left" }, { "CENTER", "Centre" } }

local COUNT_WHEN = { { "always", "Always" }, { "low", "When low or none" }, { "never", "Never" } }
-- The reagent part: its count, and its None left look (drawn with the warnings)
local function reagentBlock(p, def)
	local key = def.key
	p:header("Reagent")
	p:text("Only counted if the spell still needs one.")
	eslider(p, key, "Low at",
		"At this many or fewer, the count takes the low colour, and Idle can count it as running low.",
		int, nil, "reagent", "low")
	local countGet, countSet = eopt(p, key, "reagent", "when")
	local count = p:dropdown("Show count", "How many you carry, on the icon.", COUNT_WHEN, countGet, countSet, nil, 170)
	p:sub(count, function() return countGet() ~= "never" end, function()
		local posGet, posSet = eopt(p, key, "reagent", "pos")
		p:dropdown("Position", nil, COUNT_POINTS, posGet, posSet, nil, 150)
		eslider(p, key, "Text size", "At the default icon size; it grows with the icon.", int, nil, "reagent", "size")
		local colorGet, colorSet = eopt(p, key, "reagent", "color")
		p:color("Count colour", "While you have enough.", colorGet, colorSet)
		local lowGet, lowSet = eopt(p, key, "reagent", "lowColor")
		p:color("Low colour", "At the Low mark or below, and at none.", lowGet, lowSet)
		eslider(p, key, "Text X offset", nil, px, nil, "reagent", "x")
		eslider(p, key, "Text Y offset", nil, px, nil, "reagent", "y")
	end)
end
local function noneLeftBlock(p, def)
	p:header("None left")
	lookRows(p, store(p, def.key), "reagent", {})
end

-- Cast states: each the element has, its switch with a link to its style (_CastStates); extras[state]():
-- rows of its own in a run under the switch, above the notes of an element drawn over Blizzard's button;
-- then Pressed's choice, where it has it
local function castBlocks(p, key, extras)
	local CS = ns.CastStates
	for _, state in ipairs(CS.ORDER) do
		if CS.has(key, state) then
			local st = CS.STATES[state]
			p:header(st.name)
			local get, set = eopt(p, key, st.saved, "on")
			local cover = CS.covered(key)
			local tip = cover and cover.tips and cover.tips[state] or st.tip
			if cover then
				-- Its paint over Blizzard's button is made out of combat
				local turn = set
				set = function(v)
					turn(v)
					if v and ns.inCombat() then ns.say("%s waits until combat ends", st.name) end
				end
			end
			local on = p:checkbox(st.on, tip, get, set)
			styleLink(p, on, st.part, get)
			if extras and extras[state] then p:sub(on, get, extras[state]) end
			if cover and cover.note then p:text(cover.note) end
			if cover then p:text("Turned on in combat, it waits until combat ends.", ns.inCombat) end
		end
	end
	if ns.Pressed.has(key) then
		pressedChoice(p, function() return eopt(p, key, "pressed", "use") end,
			"Lights the icon while you hold down the key or mouse button that casts its spell.")
	end
end

-- A setting switched on, with a number under it: b = { title, name, label, tip, sub = { name, label,
-- tip, unit }, unlearned() (Not learned under it while that says so), badge (as soundBadge), text
-- (help under it), waits (it takes effect only once combat ends) }
local function toggleBlock(p, key, b)
	p:header(b.title)
	local on = p:checkbox(b.label, b.tip, eopt(p, key, b.name))
	if b.badge then badgeRow(p, b.badge) end
	if b.unlearned then p:text("Not learned yet.", showWhen(b.unlearned)) end
	if b.text then p:text(b.text) end
	if b.waits then p:text("Turned on in combat, it waits until combat ends.", ns.inCombat) end
	local sub = b.sub
	if not sub then return end
	p:sub(on, eread(key, b.name), function()
		local function fmt(v) return string.format("%d %s", v, sub.unit) end
		eslider(p, key, sub.label, sub.tip, fmt, nil, sub.name)
	end)
end

-- A named setting's choice: b = { title, label, tip, name, choices ({ value, label } each), text (help
-- under it), badge = { values, name } (the experimental badge while one of those values is chosen),
-- unlearned(value) (Not learned under it while that says so), waits (as toggleBlock's) }
local function choiceBlock(p, key, b)
	p:header(b.title)
	local get, set = eopt(p, key, b.name)
	local menu = p:dropdown(b.label, b.tip, b.choices, get, set, nil, 220)
	if b.badge then
		local f = p:row(22)
		ns.OptionsArt.expBadge(f, b.badge.name):SetPoint("LEFT", f, "LEFT", LABEL_W, 0)
		p:add(f, 22, showWhen(function() return tContains(b.badge.values, get()) end))
	end
	if b.unlearned then
		p:sub(menu, function() return b.unlearned(get()) end, function() p:text("Not learned yet.") end)
	end
	if b.text then p:text(b.text) end
	if b.waits then p:text("Turned on in combat, it waits until combat ends.", ns.inCombat) end
end

K.eread, K.eslider, K.COUNT_POINTS = eread, eslider, COUNT_POINTS
K.toggleBlock, K.choiceBlock, K.castBlocks = toggleBlock, choiceBlock, castBlocks
K.elementDisplay, K.idleBlock, K.styleBlocks = elementDisplay, idleBlock, styleBlocks
K.reagentBlock, K.noneLeftBlock = reagentBlock, noneLeftBlock
K.soundsBlock, K.groupMenu = soundsBlock, groupMenu
K.warnBlock, K.readyBlock, K.activeBlock, K.expiringBlock, K.killedBlock = warnBlock, readyBlock, activeBlock,
	expiringBlock, killedBlock
K.ranOutBlock, K.soundBlock, K.soundPicker = ranOutBlock, soundBlock, soundPicker

-- A parts page's builders: a slot's block, fn(p, def, words) (style: it goes in the Style section),
-- and a block a part asks for in the own slot, fn(p, def, spec), with its warning, warning(p, def,
-- spec), drawn after the warn slot; the standard ones are below, calling the kit's blocks as they stand
local SLOTS, OWNS, STYLED, OWN_WARNS = {}, {}, {}, {}
function K.registerSlot(name, fn, style)
	SLOTS[name] = fn
	STYLED[name] = style or nil
end
function K.registerOwn(name, fn, warning)
	OWNS[name] = fn
	OWN_WARNS[name] = warning
end
function K.slotBuilder(name) return SLOTS[name] end
function K.styleSlot(name) return STYLED[name] == true end
function K.ownBuilder(name) return OWNS[name] end
-- An own block's name: the spec itself, or its first field
function K.ownName(b) return type(b) == "table" and b[1] or b end
-- The own blocks' warnings, for the own slot's words list
function K.ownWarnings(p, def, list)
	for _, b in ipairs(list or {}) do
		local build = OWN_WARNS[K.ownName(b)]
		if build then build(p, def, b) end
	end
end

K.registerOwn("reagent", function(p, def) K.reagentBlock(p, def) end, function(p, def) K.noneLeftBlock(p, def) end)
K.registerOwn("toggle", function(p, def, b) K.toggleBlock(p, def.key, b) end)
K.registerOwn("choice", function(p, def, b) K.choiceBlock(p, def.key, b) end)
K.registerSlot("own", function(p, def, list)
	for _, b in ipairs(list) do
		local build = OWNS[K.ownName(b)]
		if build then build(p, def, b) end
	end
end)
K.registerSlot("warn", function(p, def, o) K.warnBlock(p, def.key, o) end)
K.registerSlot("cast", function(p, def) K.castBlocks(p, def.key) end)
K.registerSlot("ready", function(p, def, o) K.readyBlock(p, def.key, o) end)
K.registerSlot("reset", function(p, def) K.resetBlock(p, def) end)
K.registerSlot("active", function(p, def, o) K.activeBlock(p, def.key, o) end)
-- buffBar: a cooldown's bar for a buff of yours (def.buffBar), its switch the element's buffBar
K.registerSlot("buffBar", function(p, def, o)
	p:header(o.title)
	p:checkbox("Time left bar", o.text, eopt(p, def.key, "buffBar"))
	p:text("Not learned yet.", showWhen(o.unlearned))
end)
K.registerSlot("expire", function(p, def, o) K.expiringBlock(p, def.key, o) end)
K.registerSlot("killed", function(p, def, o) K.killedBlock(p, def.key, o) end)
K.registerSlot("cooldown", function(p, def, title) K.timerSettings(p, title, def.key, "cooldown") end, true)
K.registerSlot("gcd", function(p, def) K.gcdBlock(p, def.key) end, true)
K.registerSlot("uptime", function(p, def, title) K.timerSettings(p, title, def.key, "uptime") end, true)
-- An event with only a sound, drawn after the warnings: b = { "sound", name, title, tip, badge }
K.registerOwn("sound", function() end, function(p, def, b) K.soundBlock(p, def.key, b.name, b) end)

-- lowMana: a pulsing glow while it's ready and your mana is under a percentage
local function lowManaBlock(p, owner, opts)
	local s = store(p, owner, opts.after)
	if not s.has("lowMana") then return end
	p:header("Low mana")
	local glow = check(p, s, "lowMana", "glow", "Pulsing glow",
		tipOf(opts, "glow", "While it's ready and your mana is low."))
	if not (glow and s.has("lowMana", "under")) then return end
	local get = s.get("lowMana", "glow")
	p:sub(glow, get, function()
		local under, setUnder = s.opt("lowMana", "under")
		rangeSlider(p, s.range("lowMana", "under"), "Mana under", "Of your maximum mana.",
			function(v) return string.format("%d%%", v) end, under, setUnder)
	end)
end
K.lowManaBlock = lowManaBlock
K.registerSlot("lowMana", function(p, def, o) K.lowManaBlock(p, def.key, o) end)
