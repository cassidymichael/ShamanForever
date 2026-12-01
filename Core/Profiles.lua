-- Saved settings and profiles

local _, ns = ...
local P = {}
ns.Profiles = P

-- Account-wide, outside profiles
local ACCOUNT_DEFAULTS = {
	locked = true,
	keepOptionsOpen = false,
	successorSeen = false,
	-- The note says the import is here: shown again to those who dismissed the one before it
	importNoteDismissed = false,
	foldedBlocks = {},
	profiles = {},
	chars = {},
}
-- The TOC's SavedVariables
local SAVED = ns.NAME .. "DB"
local DEFAULT_PROFILE = "Default"
P.DEFAULT_NAME = DEFAULT_PROFILE
-- Share strings carry it: one from a newer version is refused. Raised when an older version would
-- misread a profile, never for new settings alone
local SHARE_VERSION = 13

-- Element settings (db.elementOpts[key]). A state or event is a table of fields, named the same on
-- every element; an element's defaults declare the fields it has, and pages offer those.
-- Every element has these two (main's BASE):
--   on      the player's switch; off, it isn't on screen and keeps its group and settings
--   show    always | combat: when it shows while on
--   warn    = { on, grey, ring, fade, tint, glow, pop, sound }   something is missing (a buff)
--   active  = { on, pop, glow, text, sound }   something to use or act on (primed, a proc, five stacks);
--             on: it's followed at all (off, the element leaves the state out)
--   ready   = { pop, glow, sound, blocked }   the cooldown ends; glow while it's ready; blocked: the
--             pop when it ends but can't be used now (grey | none)
--   reset   = { pop, text, words, secs, sound }   the cooldown ends early (a talent's reset): its pop and sound
--             take the place of ready's; text: words (the player's) by the icon for secs; the word's look is the
--             element's wordPos, wordSize, wordColor, wordX, wordY; its pop style (part resetpop) is kept beside
--   expire  = { secs, grey, ring, fade, glow, bar, barColor, text, over }   the last seconds
--   ended   = { flash, pop, glow, sound }   it ran out
--   killed  = { flash, pop, glow, mark }   it ended early
--   breath  = { sound }   your breath bar is nearly out
--   count   = { bar, barHeight, barColor, number, pos, size, mark, markColor }   charges or stacks
--   reagent = { when, low, lowKeepsShown, color, lowColor, size, pos, x, y, ring, fade }
--   mana    = { on }   its spell's cost can't be paid (_CastStates); its style (part power) is kept beside
--   range   = { on }   its target is out of its spell's range; its style (part range) is kept beside
--   pressed = { use }   global | on | off: lit while its spell's key is held (_Pressed); its style (part
--             pressed) is kept beside. Global's is the profile's pressed: its style and its switch, on
--   lowMana = { glow, under }   it's ready and your mana is under a percentage (under): a look only
--   idleKeep = { <state or setting> }   which of its looks stay in full while it's idle (ready, lowMana, active,
--             buffBar, marks); an element declares just the ones it has, for the Idle block
-- grey, ring, fade, tint and glow are the looks a state shows; pop and sound play once, as it
-- starts: warn.pop and warn.sound as the warning begins (a buff lost). A bar's own settings use the
-- same tables (expire, ended, killed, mana). The pop kinds (ns.StyleArt.POP_KINDS: ready, expired, lost,
-- killed, blocked, reset and a class's own) are a separate runtime set.

-- Renamed settings, moved as a profile loads or is imported.
-- root: a profile key -> element, name, field; element: within any element's settings, name (or
-- "name.field") -> name, field; totemBar: the same within the totem bar's. In order: a later one wins
-- where two land in one place.
local RENAMED = {
	root = {
		{ "shieldTrack", "shield", "track" },
		{ "countPos", "shield", "count", "pos" }, { "countSize", "shield", "count", "size" },
		{ "showBar", "shield", "count", "bar" }, { "chargeBarHeight", "shield", "count", "barHeight" },
		{ "chargeBarColor", "shield", "count", "barColor" }, { "showCount", "shield", "count", "number" },
		{ "countOne", "shield", "count", "mark" }, { "countLastColor", "shield", "count", "markColor" },
		{ "emptyGrey", "shield", "warn", "grey" }, { "emptyRing", "shield", "warn", "ring" },
		{ "emptyPulse", "shield", "warn", "fade" }, { "emptyTint", "shield", "warn", "tint" },
		{ "emptyGlow", "shield", "warn", "glow" },
		{ "shock", "shock", "track" }, { "manaSpell", "shock", "manaSpell" },
		{ "manaStyle", "shock", "mana", "look" }, { "manaIntensity", "shock", "mana", "overlay" },
		{ "manaTint", "shock", "mana", "tint" }, { "manaRing", "shock", "mana", "ring" },
		{ "rangeStyle", "shock", "range", "look" }, { "rangeIntensity", "shock", "range", "overlay" },
		{ "rangeTint", "shock", "range", "tint" },
		{ "imbuePreferred", "imbue", "icon" }, { "imbueWarnMins", "imbue", "showUnderMins" },
		{ "imbueMissingGrey", "imbue", "warn", "grey" }, { "imbueMissingRing", "imbue", "warn", "ring" },
		{ "imbuePulse", "imbue", "warn", "fade" }, { "imbueGlow", "imbue", "warn", "glow" },
		{ "imbuePop", "imbue", "warn", "pop" },
	},
	element = {
		{ "readyPop", "ready", "pop" }, { "readyGlow", "ready", "glow" }, { "readySound", "ready", "sound" },
		{ "readyNoTotem", "ready", "blocked" },
		{ "primedPop", "active", "pop" }, { "primedGlow", "active", "glow" },
		{ "fullPop", "active", "pop" }, { "fullGlow", "active", "glow" },
		{ "alertPop", "active", "pop" }, { "alertGlow", "active", "glow" }, { "alertText", "active", "text" },
		{ "alertSound", "active", "sound" },
		{ "blockedGrey", "warn", "grey" }, { "blockedRing", "warn", "ring" }, { "blockedPulse", "warn", "fade" },
		{ "missGrey", "warn", "grey" }, { "missRing", "warn", "ring" }, { "missPulse", "warn", "fade" },
		{ "missGlow", "warn", "glow" },
		{ "breathWarn", "warn", "on" }, { "breathRing", "warn", "ring" }, { "breathPulse", "warn", "fade" },
		{ "removedSound", "warn", "sound" }, { "lostSound", "warn", "sound" },
		{ "expire.pulse", "expire", "fade" },
		{ "expireSecs", "expire", "secs" }, { "expireBar", "expire", "bar" },
		{ "expireBarColor", "expire", "barColor" }, { "expireText", "expire", "text" },
		{ "expiredPop", "ended", "pop" }, { "goneSound", "ended", "sound" },
		{ "ranOutFlash", "ended", "flash" }, { "ranOutPop", "ended", "pop" }, { "ranOutGlow", "ended", "glow" },
		-- killed was a switch: it becomes killed.flash before the rest join it
		{ "killed", "killed", "flash" }, { "killedPop", "killed", "pop" }, { "killedGlow", "killed", "glow" },
		{ "killedMark", "killed", "mark" },
		{ "grounded", "killed", "flash" }, { "groundedPop", "killed", "pop" }, { "groundedGlow", "killed", "glow" },
		{ "stackBar", "count", "bar" }, { "stackBarHeight", "count", "barHeight" },
		{ "stackBarColor", "count", "barColor" }, { "stackCount", "count", "number" },
		{ "countPos", "count", "pos" }, { "countSize", "count", "size" },
		{ "fullCount", "count", "mark" }, { "fullCountColor", "count", "markColor" },
		{ "reagentCount", "reagent", "when" }, { "reagentLow", "reagent", "low" },
		{ "reagentShow", "reagent", "lowKeepsShown" }, { "reagentColor", "reagent", "color" },
		{ "reagentLowColor", "reagent", "lowColor" }, { "reagentSize", "reagent", "size" },
		{ "reagentPos", "reagent", "pos" }, { "reagentX", "reagent", "x" }, { "reagentY", "reagent", "y" },
		{ "reagentRing", "reagent", "ring" }, { "reagentPulse", "reagent", "fade" },
	},
	-- Old values, within any element's settings: name -> field -> old -> new
	values = { count = { pos = { center = "CENTER", corner = "BOTTOMRIGHT" } } },
	totemBar = {
		{ "warn", "expire", "secs" }, { "warnGrey", "expire", "grey" }, { "warnRing", "expire", "ring" },
		{ "warnPulse", "expire", "fade" }, { "warnGlow", "expire", "glow" }, { "warnOver", "expire", "over" },
		{ "expiredPop", "ended", "pop" }, { "goneSound", "ended", "sound" },
		{ "killed", "killed", "flash" }, { "killedPop", "killed", "pop" }, { "killedGlow", "killed", "glow" },
		{ "killedMark", "killed", "mark" },
	},
}

-- Retired settings, dropped or converted as a profile loads or is imported (account and folds: as the account
-- loads). Part of one settings upgrade with RENAMED, retireGroups, retireTotemBar, retireStyles, retireOwnLooks,
-- retireSounds, the values and fields loops in P.migrate, and keepOldDefaults with the account's defaultsVersion.
local RETIRED = {
	-- Profile keys from before styles
	root = { "glowColor", "glowSpeed", "glowLow", "glowWidth", "glowSize", "popMotion", "popSize", "popSpeed",
		"popFlash", "popRing", "popStar", "popTint" },
	-- Account keys no longer used
	account = { "minimalArt", "settingsVersion", "testMode", "hideIssueReporter", "issueReporterPos" },
	-- Fold keys of pages that no longer fold, and of blocks that were renamed (a page's key, then its title)
	folds = { "^layout:", ":Frame style$", ":Group frame style$", "^styles:Border look$", "^styles:Element frame$",
		"^styles:Group frame$", "^totembar:Totems$", "^totembar:Not your pick$", "^purge:Track$",
		"^purge:Something to purge$", "^purge:Tracking$", "^purge:Magic buff$", "^maelstrom:Five stacks$",
		"^tremor:When it warns$", "^tremor:Tremor warning watchlist$",
		"^waterbreathing:Under water$", "^curepoison:Your party$", "^curedisease:Your party$" },
	-- The totem bar's switches from before its mode, follow from before sizeFollow, and the out of range
	-- strip's in range colour
	totemBar = { "enabled", "hideTotemFrame", "hideActionBar", "killedPulse", "follow", "rangeIn" },
	-- Style choices that went, to their nearest: part -> field -> old -> new
	styles = { pop = { burst = { shapes = "painted" } }, border = { look = { caps = "line" } } },
	-- Looks an element kept as its own before Global had a style for them (element -> state name ->
	-- style part): it keeps them, the rest at the part's defaults (what it showed)
	ownLooks = { shock = { mana = "power", range = "range" } },
	-- Game sounds no longer offered (silent on the client): a saved one becomes None
	sounds = { whisper = true },
	-- Element values that became another setting: name -> old value -> { setting, value }. The old one
	-- goes, so that name takes its default.
	values = { show = { never = { "on", false } } },
	-- Element settings that went: element -> names
	fields = { curepoison = { "party" }, curedisease = { "party" } },
	-- Element defaults that changed, by the share version they changed in: element -> setting -> the old
	-- default, which a profile from before keeps where it has none
	defaults = { [9] = { flurry = { on = true }, improvedstormstrike = { on = true },
		flameshock = { on = true } } },
	-- Split settings, by share version: holder -> new -> { old, its default }
	split = { [12] = { totemBar = { setHover = { "pickHover", true } } } },
	-- Values that took a new meaning, by share version: holder -> setting -> old -> new
	revalued = { [13] = { swingBar = { show = { combat = "swinging" } } } },
}

-- Every sound field under t
local function retireSounds(t)
	for k, v in pairs(t) do
		if k == "sound" and RETIRED.sounds[v] then t[k] = "none"
		elseif type(v) == "table" then retireSounds(v) end
	end
end

local function put(t, name, field, v)
	if field == nil then t[name] = v return end
	local into = t[name]
	if type(into) ~= "table" then into = {}; t[name] = into end
	into[field] = v
end
local function rename(t, list)
	for _, r in ipairs(list) do
		local from, old = t, r[1]
		local outer, inner = old:match("^(%w+)%.(%w+)$")
		if outer then from, old = type(t[outer]) == "table" and t[outer] or {}, inner end
		local v = from[old]
		-- A table under a name the new shape shares (killed) has moved already
		if v ~= nil and not (from == t and old == r[2] and type(v) == "table") then
			from[old] = nil
			put(t, r[2], r[3], v)
		end
	end
end

-- A group's combatOnly becomes its Show; its own border goes to its members that have none
local function retireGroups(profile)
	local opts = profile.elementOpts
	for _, g in ipairs(type(profile.groups) == "table" and profile.groups or {}) do
		if type(g) == "table" then
			if g.combatOnly then g.show = "combat" end
			g.combatOnly = nil
			local b = g.border
			if type(b) == "table" and b.follow ~= true and type(g.members) == "table" then
				for _, key in ipairs(g.members) do
					if type(key) == "string" and ns.Elements.ALL[key] then
						if type(opts[key]) ~= "table" then opts[key] = {} end
						if opts[key].border == nil then
							opts[key].border = CopyTable(b)
							opts[key].border.follow = false
						end
					end
				end
			end
			g.border = nil
		end
	end
end

local function retireTotemBar(t)
	if type(t.mode) ~= "string" and (t.enabled == false or t.show == "never") then t.mode = "blizzard" end
	if t.follow == false then
		t.sizeFollow = false
		if type(t.border) == "table" then t.border.follow = false end
	elseif t.follow == true then t.size, t.border = nil, nil end
	for _, k in ipairs(RETIRED.totemBar) do t[k] = nil end
	-- Per-totem Expiring times under a spell's English name (older profiles, or shared from an
	-- English client) go under the client's name
	local over = type(t.expire) == "table" and t.expire.over
	if type(over) ~= "table" then return end
	for key, d in pairs(ns.Spells.DEFS) do
		local name = ns.Spells.name(key)
		if d.en and name ~= d.en and over[d.en] ~= nil then
			if over[name] == nil then over[name] = over[d.en] end
			over[d.en] = nil
		end
	end
end

-- Wherever a style is kept: the profile (Global), each element's settings, each bar's and group's
local function retireStyles(profile)
	local holders = { profile }
	for _, o in pairs(profile.elementOpts) do table.insert(holders, o) end
	for _, key in ipairs(ns.Bars.list()) do table.insert(holders, profile[ns.Bars.get(key).saved]) end
	for _, g in ipairs(type(profile.groups) == "table" and profile.groups or {}) do table.insert(holders, g) end
	for part, fields in pairs(RETIRED.styles) do
		for _, h in ipairs(holders) do
			local t = h
			for _, k in ipairs(ns.Style.PARTS[part].path) do t = type(t) == "table" and t[k] or nil end
			if type(t) == "table" then
				for field, map in pairs(fields) do
					local new = t[field] ~= nil and map[t[field]]
					if new then t[field] = new end
				end
			end
		end
	end
end

local function retireOwnLooks(opts)
	for key, names in pairs(RETIRED.ownLooks) do
		local o = opts[key]
		for name, part in pairs(type(o) == "table" and names or {}) do
			local t = o[name]
			if type(t) == "table" and t.follow == nil
				and (t.look ~= nil or t.overlay ~= nil or t.tint ~= nil or t.ring ~= nil) then
				t.follow = false
				for k, v in pairs(ns.Style.PARTS[part].defaults) do
					if t[k] == nil then t[k] = v end
				end
			end
		end
	end
end

-- The renames and retired settings, on a profile as saved or as imported
function P.migrate(profile)
	if type(profile) ~= "table" then return end
	if type(profile.elementOpts) ~= "table" then profile.elementOpts = {} end
	local opts = profile.elementOpts
	for _, k in ipairs(RETIRED.root) do profile[k] = nil end
	for _, r in ipairs(RENAMED.root) do
		local v = profile[r[1]]
		if v ~= nil then
			profile[r[1]] = nil
			if type(opts[r[2]]) ~= "table" then opts[r[2]] = {} end
			local o = opts[r[2]]
			-- An element's own setting wins over the old profile one
			if r[4] == nil then
				if o[r[3]] == nil then o[r[3]] = v end
			elseif type(o[r[3]]) ~= "table" or o[r[3]][r[4]] == nil then put(o, r[3], r[4], v) end
		end
	end
	for key, names in pairs(RETIRED.fields) do
		local o = opts[key]
		if type(o) == "table" then
			for _, name in ipairs(names) do o[name] = nil end
		end
	end
	for _, o in pairs(opts) do
		if type(o) == "table" then
			for name, map in pairs(RETIRED.values) do
				local to = map[o[name]]
				if to then
					o[name] = nil
					if o[to[1]] == nil then o[to[1]] = to[2] end
				end
			end
			rename(o, RENAMED.element)
			for name, fields in pairs(RENAMED.values) do
				local t = o[name]
				for field, map in pairs(fields) do
					if type(t) == "table" and map[t[field]] then t[field] = map[t[field]] end
				end
			end
		end
	end
	if type(profile.totemBar) == "table" then
		rename(profile.totemBar, RENAMED.totemBar)
		retireTotemBar(profile.totemBar)
		retireSounds(profile.totemBar)
	end
	retireSounds(opts)
	retireOwnLooks(opts)
	retireGroups(profile)
	retireStyles(profile)
end

-- A profile from version v, after P.migrate: the defaults that changed since stay as it had them, and a value
-- that took a new meaning since becomes the one that shows what it showed
local function keepOldDefaults(profile, v)
	local opts = profile.elementOpts
	if v ~= v or v < 0 then v = 0 end
	for at = math.floor(v) + 1, SHARE_VERSION do
		for key, names in pairs(RETIRED.defaults[at] or {}) do
			if type(opts[key]) ~= "table" then opts[key] = {} end
			for name, old in pairs(names) do
				if opts[key][name] == nil then opts[key][name] = old end
			end
		end
		for key, names in pairs(RETIRED.split[at] or {}) do
			if type(profile[key]) ~= "table" then profile[key] = {} end
			local t = profile[key]
			for name, from in pairs(names) do
				if t[name] == nil then
					local was = t[from[1]]
					if type(was) ~= type(from[2]) then was = from[2] end
					t[name] = was
				end
			end
		end
		for key, names in pairs(RETIRED.revalued[at] or {}) do
			local t = profile[key]
			for name, map in pairs(type(t) == "table" and names or {}) do
				local new = t[name] ~= nil and map[t[name]]
				if new then t[name] = new end
			end
		end
	end
end

local function acct() return P.getAccount() end

-- Characters
-- Keyed by the game's ID for the character: the realm name can read empty
local UNKNOWN = _G.UNKNOWNOBJECT or "Unknown"
local GUID_KEY = "^Player%-%d+%-%x+$"
local charKeyNow, charFrom

local function str(v) return not ns.isSecret(v) and type(v) == "string" and v ~= "" and v or nil end

local function charGUID()
	local guid = str(ns.plain(ns.safe(UnitGUID, "player")))
	return guid and guid:find(GUID_KEY) and guid or nil
end

-- First name and full name; nil while the game doesn't know the character
local function charNames()
	local ok, first, last = ns.safe(UnitNameUnmodified or UnitName, "player")
	first, last = ok and str(first), ok and str(last)
	if not first or first == UNKNOWN then return nil end
	return first, last and first .. " " .. last or first
end

-- The record from before to copy for this character, and how it was found
local function earlier(a, first, full)
	local best, bestKey, bestRank
	for key, c in pairs(a.chars) do
		if key:find(GUID_KEY) and c.name == full and (not best or key < bestKey) then best, bestKey = c, key end
	end
	if best then return best, "copied from another id" end
	local realm = str(ns.plain(ns.safe(GetRealmName)))
	realm = realm and realm:gsub("[%s%-]", "")
	for key, c in pairs(a.chars) do
		local name, keyRealm = key:match("^(.*)%-([^%-]*)$")
		if name and not key:find(GUID_KEY) and (name == full or name == first) then
			-- A realm named as the live ones are: a row from before launch should not win
			local rank = keyRealm == realm and 2 or keyRealm:find("Realm%d+%a+$") and 1 or 0
			if not best or rank > bestRank or (rank == bestRank and key < bestKey) then
				best, bestKey, bestRank = c, key, rank
			end
		end
	end
	return best, best and "copied from an older record"
end

local function charKey()
	if charKeyNow then return charKeyNow end
	local guid = charGUID()
	if not guid then return nil end
	local a = acct()
	local first, full = charNames()
	-- No record is made before the name reads: an earlier one is found by it
	if not first then return a.chars[guid] and guid or nil end
	local c = a.chars[guid]
	if c then
		charFrom = "its id"
	else
		local old, from = earlier(a, first, full)
		c, charFrom = old and CopyTable(old) or {}, from or "new"
		a.chars[guid] = c
	end
	c.name = full
	charKeyNow = guid
	return guid
end

-- Keys saved with spaced realm names merge into the normalised ones
local function mergeCharKeys(a)
	local old = {}
	for key in pairs(a.chars) do
		local realm = not key:find(GUID_KEY) and key:match("^.-%-(.+)$")
		if realm and realm:find("[%s%-]") then table.insert(old, key) end
	end
	for _, key in ipairs(old) do
		local name, realm = key:match("^(.-)%-(.+)$")
		local norm = name .. "-" .. realm:gsub("[%s%-]", "")
		if a.chars[norm] == nil then a.chars[norm] = a.chars[key] end
		a.chars[key] = nil
	end
	for key in pairs(a.chars) do
		if key:sub(1, #UNKNOWN + 1) == UNKNOWN .. "-" then a.chars[key] = nil end
	end
end

-- Spec profiles: the game's active talent group, 1 where it can't say. Read at login and after, never at load
local specGroup = 1

local function readSpecGroup()
	local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
	local g = api and ns.plain(ns.safe(api))
	specGroup = (g == 1 or g == 2) and g or 1
	return specGroup
end

local function specGroups()
	local n = ns.plain(ns.safe(GetNumSpecGroups))
	return type(n) == "number" and n >= 2 and 2 or 1
end

local function slot(c, group)
	return c and c.perSpec and group == 2 and "profile2" or "profile"
end

local function valid(name)
	return type(name) == "string" and acct().profiles[name] and name or nil
end

function P.saved()
	local a, key = acct(), charKey()
	local c = key and a.chars[key]
	if not c then return DEFAULT_PROFILE end
	return valid(c[slot(c, specGroup)]) or valid(c.profile) or DEFAULT_PROFILE
end

function P.specGroup() return specGroup end
function P.perSpec()
	local c = P.char()
	return c and c.perSpec or false
end

-- The profile a spec uses: the primary's where the secondary has none
function P.specProfile(group)
	local c = P.char()
	if not c then return P.currentName() end
	return group == 2 and valid(c.profile2) or valid(c.profile) or DEFAULT_PROFILE
end

-- Turned on, the secondary spec starts on the profile in use, so nothing changes until the player picks
function P.setPerSpec(on)
	local c = P.char()
	if not c or P.refusedInCombat() then return end
	if on and not valid(c.profile2) then c.profile2 = P.currentName() end
	c.perSpec = on or nil
	local want = P.saved()
	if want ~= P.currentName() then P.use(want) else ns.changed() end
end

-- A spec's pick: the HUD changes only for the spec you are in
function P.setSpecProfile(group, name)
	local c = P.char()
	if not c then return end
	if group == specGroup then return P.switch(name) end
	c[group == 2 and "profile2" or "profile"] = name
	ns.changed()
end

-- After a spec change: that spec's profile, once combat ends if it started one
function P.followSpec()
	readSpecGroup()
	local want = P.saved()
	if want == P.currentName() or ns.deferInCombat("spec profile", P.followSpec) then return end
	P.use(want)
	ns.say("using the profile %s for your %s spec", want, specGroup == 2 and "secondary" or "primary")
end
P.readSpecGroup = readSpecGroup

-- This character's own saved table, outside profiles; nil until the game knows the character. Shared
-- fields: profile (its profile's name), off (true while /sf disable holds), name (its full name), perSpec (true
-- while each spec has its own profile) and profile2 (the secondary spec's)
function P.char()
	local key = charKey()
	if not key then return nil end
	local a = acct()
	a.chars[key] = a.chars[key] or {}
	return a.chars[key]
end

function P.remember(name)
	local key = charKey()
	if not key then return end
	local a = acct()
	a.chars[key] = a.chars[key] or {}
	local c = a.chars[key]
	c[slot(c, specGroup)] = name
end

function P.debug()
	local key = charKey()
	local c = key and acct().chars[key]
	local guid = charGUID()
	ns.say("character: key %s (%s), server %s, realm \"%s\", saved profile %s, using %s",
		key or "none", charFrom or "not known yet", guid and guid:match("^Player%-(%d+)") or "-",
		str(ns.plain(ns.safe(GetRealmName))) or "", c and c.profile or "-", P.currentName())
	ns.say("specs: %d, active %d, a profile for each %s, secondary's %s", specGroups(), specGroup,
		c and c.perSpec and "on" or "off", c and c.profile2 or "-")
end

-- Loading
function P.load()
	local a = _G[SAVED] or {}
	_G[SAVED] = a
	if type(a.profiles) ~= "table" then wipe(a) end
	a.successorDismissed = nil
	P.fillDefaults(a, ACCOUNT_DEFAULTS)
	for k, v in pairs(ACCOUNT_DEFAULTS) do
		if type(a[k]) ~= type(v) then a[k] = type(v) == "table" and CopyTable(v) or v end
	end
	for name in pairs(a.profiles) do
		if type(name) ~= "string" then a.profiles[name] = nil end
	end
	for key, c in pairs(a.chars) do
		if type(key) ~= "string" or type(c) ~= "table" then a.chars[key] = nil end
	end
	for _, k in ipairs(RETIRED.account) do a[k] = nil end
	for key in pairs(a.foldedBlocks) do
		for _, gone in ipairs(RETIRED.folds) do
			if type(key) == "string" and key:find(gone) then a.foldedBlocks[key] = nil end
		end
	end
	mergeCharKeys(a)
	for _, c in pairs(a.chars) do
		if c.off ~= true then c.off = nil end
		if type(c.profile) ~= "string" then c.profile = nil end
		if type(c.profile2) ~= "string" then c.profile2 = nil end
		if c.perSpec ~= true then c.perSpec = nil end
		if type(c.name) ~= "string" then c.name = nil end
	end
	-- Every profile, not only the one selected: none keeps the old names once the map goes. Profiles
	-- saved before a default changed keep the old one, once (none saved yet: they start new)
	local since = type(a.defaultsVersion) == "number" and a.defaultsVersion or 0
	for _, profile in pairs(a.profiles) do
		P.migrate(profile)
		if type(profile) == "table" then keepOldDefaults(profile, since) end
	end
	a.defaultsVersion = SHARE_VERSION
	return a
end

-- Profile list and edits
function P.names()
	local t = {}
	for name in pairs(acct().profiles) do table.insert(t, name) end
	table.sort(t, function(a, b) return a:lower() < b:lower() end)
	return t
end

local function checkNewName(name)
	if name == "" then return "a profile needs a name" end
	if acct().profiles[name] then return "there is already a profile called " .. name end
end

-- Layout and profile changes are refused in combat, before anything changes: they'd apply while the layout waits
function P.refusedInCombat()
	if not ns.inCombat() then return false end
	ns.say("layout changes wait until combat ends")
	return true
end

-- The player's pick of a profile for this character
function P.switch(name)
	if P.refusedInCombat() then return end
	P.use(name)
end

function P.new(name, source)
	if P.refusedInCombat() then return end
	name = strtrim(name or "")
	local err = checkNewName(name)
	if err then return err end
	acct().profiles[name] = source and CopyTable(source) or {}
	P.use(name)
end

function P.rename(name)
	local old = P.currentName()
	if old == DEFAULT_PROFILE then return end
	name = strtrim(name or "")
	local err = checkNewName(name)
	if err then return err end
	local a = acct()
	a.profiles[name], a.profiles[old] = a.profiles[old], nil
	for _, c in pairs(a.chars) do
		if c.profile == old then c.profile = name end
		if c.profile2 == old then c.profile2 = name end
	end
	P.select(name)
	ns.changed()
end

function P.delete()
	if P.refusedInCombat() then return end
	local name = P.currentName()
	if name == DEFAULT_PROFILE then return end
	local a = acct()
	a.profiles[name] = nil
	for _, c in pairs(a.chars) do
		if c.profile == name then c.profile = nil end
		if c.profile2 == name then c.profile2 = nil end
	end
	P.use(P.saved())
end

-- True once reset
function P.reset()
	if P.refusedInCombat() then return false end
	wipe(P.getDB())
	P.use(P.currentName())
	return true
end

-- Sharing
local SHARE_PREFIX = ns.CLASS.sharePrefix

function P.export()
	local codec = C_EncodingUtil
	if not codec then return nil, "sharing needs a newer game client" end
	local ok, text = pcall(function()
		local method = Enum.CompressionMethod and Enum.CompressionMethod.Deflate
		local packed = codec.CompressString(codec.SerializeCBOR({ v = SHARE_VERSION, profile = P.getDB() }), method)
		return SHARE_PREFIX .. codec.EncodeBase64(packed)
	end)
	if not ok then return nil, "export failed: " .. tostring(text) end
	return text
end

-- { min, max, step, soft = { low, high } }: clamped to min and max (soft is the sliders' bar only); NaN takes the
-- default. Elements' numbers use their registered ranges.
local RANGES = { iconSize = { 24, 96, 1 }, idleFade = { 0, 1, 0.1 } }
local GROUP_RANGES = { scale = { 0.5, 3, 0.05 }, alpha = { 0.1, 1, 0.05 },
	spacing = { -500, 500, 1, soft = { -20, 40 } }, size = { 24, 96, 1 }, x = { -10000, 10000, 1 },
	y = { -10000, 10000, 1 }, fadeAfter = { 0, 10, 1 } }
P.RANGES, P.GROUP_RANGES = RANGES, GROUP_RANGES
local function clampNumbers(t, ranges, defaults)
	for k, r in pairs(ranges) do
		local v = t[k]
		if type(v) == "number" then
			if v ~= v then t[k] = defaults and defaults[k] or nil else t[k] = math.min(math.max(v, r[1]), r[2]) end
		end
	end
end

-- An element's or a bar's numbers, its states' and events' too, within its ranges; NaN is unset
local function clampElement(o, ranges)
	for k, r in pairs(ranges) do
		local v = o[k]
		if r[1] == nil then
			if type(v) == "table" then clampElement(v, r) end
		elseif type(v) == "number" then
			if v ~= v then o[k] = nil else o[k] = math.min(math.max(v, r[1]), r[2]) end
		end
	end
end

local function finite(v) return v == v and v ~= math.huge and v ~= -math.huge end
local function goodColor(v)
	return ns.isColor(v) and finite(v[1]) and finite(v[2]) and finite(v[3]) and (v[4] == nil or finite(v[4]))
end

-- A saved value of another type than its default is dropped, as is a number that isn't finite or a
-- colour that isn't one. A list takes values of its default's first one's type; a state or event
-- table, its fields the same way; an empty default's contents are left to its owner.
local function dropMistyped(t, defaults)
	for k, d in pairs(defaults) do
		local v = t[k]
		if v ~= nil then
			if type(v) ~= type(d) then t[k] = nil
			elseif type(v) == "number" then
				if not finite(v) then t[k] = nil end
			elseif type(d) == "table" then
				if ns.isColor(d) then
					if not goodColor(v) then t[k] = nil end
				elseif d[1] ~= nil then
					local want = type(d[1])
					for _, x in pairs(v) do
						if type(x) ~= want then t[k] = nil break end
					end
				elseif next(d) ~= nil then dropMistyped(v, d) end
			end
		end
	end
end

-- A saved value its owner's choices (shaped as its defaults) don't list is dropped
local function dropUnchosen(t, choices)
	for k, c in pairs(choices) do
		local v = t[k]
		if c[1] ~= nil then
			if v ~= nil and not tContains(c, v) then t[k] = nil end
		elseif type(v) == "table" then dropUnchosen(v, c) end
	end
end

-- An element's or a bar's settings: types, choices, then ranges
local function cleanOwner(t, owner)
	dropMistyped(t, owner.defaults or {})
	if owner.choices then dropUnchosen(t, owner.choices) end
	if owner.ranges then clampElement(t, owner.ranges) end
end

-- Elements' settings and the bars' own, as a profile loads or is imported (share strings are
-- untrusted)
function P.cleanSettings(profile)
	local opts = profile.elementOpts
	if type(opts) == "table" then
		for key, o in pairs(opts) do
			local e = ns.Elements.ALL[key]
			if type(key) ~= "string" or type(o) ~= "table" then opts[key] = nil
			elseif e then
				cleanOwner(o, e)
				cleanOwner(o, ns.Elements.BASE)
			end
		end
	end
	for _, name in ipairs(ns.Bars.list()) do
		local bar = ns.Bars.get(name)
		local t = profile[bar.saved]
		if type(t) == "table" then cleanOwner(t, bar) end
	end
end

local function cleanProfile(t)
	local DEFAULTS, GROUP_DEFAULTS = P.DEFAULTS, ns.Groups.DEFAULTS
	P.migrate(t)   -- renamed and retired settings
	local out = {}
	for k, default in pairs(DEFAULTS) do
		if type(t[k]) == type(default) then out[k] = t[k] end
	end
	for _, key in ipairs(ns.Bars.list()) do
		local saved = ns.Bars.get(key).saved
		if type(t[saved]) == "table" then out[saved] = t[saved] end
	end
	clampNumbers(out, RANGES, DEFAULTS)
	for _, part in ipairs({ "frame", "groupframe", "pressed" }) do
		local spec = ns.Style.PARTS[part]
		local name = spec.path[1]
		if type(t[name]) == "table" then
			out[name] = ns.Style.clean(t[name], spec.defaults, spec.ranges)
			for k in pairs(spec.keep or {}) do
				if type(t[name][k]) == type(DEFAULTS[name][k]) then out[name][k] = t[name][k] end
			end
		end
	end
	for k, default in pairs(DEFAULTS) do
		if ns.isColor(default) and out[k] and not ns.isColor(out[k]) then out[k] = nil end
	end
	P.cleanSettings(out)
	if out.groups then
		local groups = {}
		for _, g in ipairs(out.groups) do
			if type(g) == "table" then
				local clean = { members = {} }
				for k, default in pairs(GROUP_DEFAULTS) do
					if type(g[k]) == type(default) then clean[k] = g[k] end
				end
				clampNumbers(clean, GROUP_RANGES, GROUP_DEFAULTS)
				if clean.point and not ns.POINTS[clean.point] then clean.point = nil end
				if type(g.id) == "number" and g.id >= 1 and g.id <= ns.MAX_GROUP_ID and g.id % 1 == 0 then
					clean.id = g.id
				end
				if type(g.name) == "string" then clean.name = ns.utf8Cut(g.name, ns.MAX_GROUP_NAME) end
				clean.groupFrameStyle = ns.Style.cleanOwn(g.groupFrameStyle, "groupframe")
				for _, key in ipairs(type(g.members) == "table" and g.members or {}) do
					if type(key) == "string" then table.insert(clean.members, key) end
				end
				table.insert(groups, clean)
			end
		end
		out.groups = groups
	end
	return out
end

function P.decode(text)
	local codec = C_EncodingUtil
	if not codec then return nil, "sharing needs a newer game client" end
	text = (text or ""):gsub("%s", "")
	if text:sub(1, #SHARE_PREFIX) ~= SHARE_PREFIX then return nil, "that isn't a " .. ns.NAME .. " profile" end
	local ok, data = pcall(function()
		local method = Enum.CompressionMethod and Enum.CompressionMethod.Deflate
		return codec.DeserializeCBOR(codec.DecompressString(codec.DecodeBase64(text:sub(#SHARE_PREFIX + 1)), method))
	end)
	if not ok or type(data) ~= "table" or type(data.profile) ~= "table" then
		return nil, "that profile text is damaged or incomplete"
	end
	if type(data.v) == "number" and data.v > SHARE_VERSION then
		return nil, "that profile needs a newer version of " .. ns.NAME
	end
	local profile = cleanProfile(data.profile)
	keepOldDefaults(profile, type(data.v) == "number" and data.v or 0)
	return profile
end
