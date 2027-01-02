local MOUNT_ID = "sidebar"
local SAVED_KEY = "saved_layout"
local APPLIED_KEY = "layout_applied"
local SIDEBAR_WIDTH_KEY = "sidebar_width"
local SIDEBAR_WIDTH_DEFAULT = 268
local SIDEBAR_WIDTH_MIN = 200
local SIDEBAR_WIDTH_MAX = 480
local SIDEBAR_WIDTH_STEP = 20

local function basename(path)
	if type(path) ~= "string" or path == "" then
		return ""
	end
	if path == "/" then
		return "/"
	end
	return string.match(path, "([^/]+)/*$") or path
end

local STATE_PRIORITY = { waiting_input = 0, working = 1, idle = 2, exited = 3 }
local STATE_LABEL = {
	waiting_input = "needs you",
	working = "working",
	idle = "idle",
	exited = "exited",
}

local AGENT_COMMANDS = {
	claude = "Claude Code",
	["claude-agent-acp"] = "Claude Code",
	amp = "Amp",
	["amp-acp"] = "Amp",
	pi = "Pi",
	["pi-acp"] = "Pi",
	koma = "Koma",
	["prime-agent"] = "Prime Agent",
	devin = "Devin",
	opencode = "OpenCode",
	droid = "Droid",
	agy = "Antigravity",
	ocr = "Open Code Review",
	["open-code-review"] = "Open Code Review",
	omp = "omp",
	codex = "Codex",
	["codex-acp"] = "Codex",
	copilot = "Copilot",
	vibe = "Mistral Vibe",
	["vibe-acp"] = "Mistral Vibe",
	gemini = "Gemini",
	["cursor-agent"] = "Cursor Agent",
	hermes = "Hermes",
	aider = "Aider",
	goose = "Goose",
}

local COMMAND_PREFIXES = {
	env = true,
	command = true,
	exec = true,
	nohup = true,
	sudo = true,
	time = true,
}

local function command_word(line)
	if type(line) ~= "string" then
		return ""
	end
	for word in string.gmatch(line, "%S+") do
		word = string.gsub(word, "^[\"']", "")
		word = string.gsub(word, "[\"']$", "")
		local is_assignment = string.match(word, "^[%a_][%w_]*=") ~= nil
		if not is_assignment and not COMMAND_PREFIXES[word] then
			return string.lower(basename(word))
		end
	end
	return ""
end

local function agent_name_for_pane(pane, tab)
	local running_line = pane.running and pane.running.line or ""
	local cmd = command_word(running_line)
	local name = AGENT_COMMANDS[cmd]
	if name then
		return name, cmd, running_line
	end
	for _, candidate in { pane.program, tab and tab.program or nil } do
		if type(candidate) == "string" and candidate ~= "" then
			local key = string.lower(basename(candidate))
			name = AGENT_COMMANDS[key]
			if name then
				return name, key, running_line
			end
		end
	end
	return nil
end

local function pane_agent_state(pane)
	if pane.exited ~= nil then
		return "exited"
	end
	if pane.alert == true then
		return "waiting_input"
	end
	if pane.busy == true then
		return "working"
	end
	return "idle"
end

local function safe(fn, fallback)
	local ok, value = pcall(fn)
	if ok and value ~= nil then
		return value
	end
	return fallback
end

local function shorten(text, limit)
	if type(text) ~= "string" then
		return ""
	end
	text = string.gsub(text, "%s+", " ")
	if #text <= limit then
		return text
	end
	local cut = limit
	while cut > 0 and not utf8.len(string.sub(text, 1, cut)) do
		cut -= 1
	end
	return string.sub(text, 1, cut) .. "..."
end

local EXPANDED_KEY = "expanded_spaces"

local function expanded_spaces(cx)
	local saved = tern.kv.get(EXPANDED_KEY)
	local set = {}
	if type(saved) == "table" then
		for _, id in saved do
			local n = tonumber(id)
			if n then
				set[n] = true
			end
		end
		return set
	end
	local cur = safe(function()
		return cx.sessions:current()
	end, nil)
	if cur and cur.id then
		set[cur.id] = true
	end
	return set
end

local function save_expanded(set)
	local list = {}
	for id in pairs(set) do
		table.insert(list, id)
	end
	table.sort(list)
	tern.kv.set(EXPANDED_KEY, list)
end

local SPACE_ORDER_KEY = "space_order"

local function ordered_sessions(sessions)
	local saved = tern.kv.get(SPACE_ORDER_KEY)
	local rank = {}
	if type(saved) == "table" then
		for i, id in saved do
			local n = tonumber(id)
			if n and rank[n] == nil then
				rank[n] = i
			end
		end
	end
	local decorated = {}
	for i, s in ipairs(sessions) do
		decorated[#decorated + 1] = { s = s, rank = rank[s.id] or (1000000 + i), pos = i }
	end
	table.sort(decorated, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.pos < b.pos
	end)
	local out = {}
	for _, d in ipairs(decorated) do
		out[#out + 1] = d.s
	end
	return out
end

local function current_order_ids(cx)
	local list = ordered_sessions(safe(function()
		return cx.sessions:list()
	end, {}) or {})
	local ids = {}
	for _, s in list do
		ids[#ids + 1] = s.id
	end
	return ids
end

local function save_space_order(ids)
	tern.kv.set(SPACE_ORDER_KEY, ids)
end

local function sidebar_width()
	local n = tonumber(tern.kv.get(SIDEBAR_WIDTH_KEY))
	if not n then
		return SIDEBAR_WIDTH_DEFAULT
	end
	n = math.floor(n + 0.5)
	if n < SIDEBAR_WIDTH_MIN then
		return SIDEBAR_WIDTH_MIN
	end
	if n > SIDEBAR_WIDTH_MAX then
		return SIDEBAR_WIDTH_MAX
	end
	return n
end

local function apply_sidebar_width()
	local width = sidebar_width()
	local source = ""
	if width ~= SIDEBAR_WIDTH_DEFAULT then
		source = ":root{--hd-sidebar:" .. tostring(width) .. "px}"
	end
	pcall(function()
		tern.css("sidebar-width", source)
	end)
end

local function adjust_sidebar_width(cx, dir)
	local width = sidebar_width() + dir * SIDEBAR_WIDTH_STEP
	if width < SIDEBAR_WIDTH_MIN then
		width = SIDEBAR_WIDTH_MIN
	end
	if width > SIDEBAR_WIDTH_MAX then
		width = SIDEBAR_WIDTH_MAX
	end
	tern.kv.set(SIDEBAR_WIDTH_KEY, width)
	apply_sidebar_width()
end

local function build_model(cx)
	local sessions = safe(function()
		return cx.sessions:list()
	end, {}) or {}
	local tabs = safe(function()
		return cx.session:tabs()
	end, {}) or {}
	local panes = safe(function()
		return cx.session:panes()
	end, {}) or {}
	local raw_agents = safe(function()
		return cx.agents:list()
	end, {}) or {}
	local focused = safe(function()
		return cx.session:focused()
	end, nil)

	local tab_by_id = {}
	local tabs_by_session = {}
	local pane_by_id = {}
	local session_name = {}
	for _, s in sessions do
		session_name[s.id] = s.name or "Space"
		tabs_by_session[s.id] = 0
	end
	for _, tab in tabs do
		tab_by_id[tab.id] = tab
		if tab.session ~= nil then
			tabs_by_session[tab.session] = (tabs_by_session[tab.session] or 0) + 1
		end
	end
	for _, p in panes do
		pane_by_id[p.pane] = p
	end

	local active_tab_id = nil
	if focused ~= nil and pane_by_id[focused] then
		active_tab_id = pane_by_id[focused].tab
	end
	local expanded = expanded_spaces(cx)
	local tab_rows_by_session = {}
	for _, tab in tabs do
		if tab.session ~= nil then
			local sub_parts = {}
			if tab.program and tab.program ~= "" then
				table.insert(sub_parts, tab.program)
			end
			local where = basename(tab.cwd or "")
			if where ~= "" then
				table.insert(sub_parts, where)
			end
			local tab_name = tab.name
			if not tab_name or tab_name == "" then
				tab_name = tab.title
			end
			tab_rows_by_session[tab.session] = tab_rows_by_session[tab.session] or {}
			table.insert(tab_rows_by_session[tab.session], {
				id = tab.id,
				name = shorten(tab_name or "Tab", 60),
				sub = shorten(table.concat(sub_parts, " · "), 48),
				active = active_tab_id ~= nil and tab.id == active_tab_id,
				meta = tab.position and tostring(tab.position) or "",
				panes = tab.panes or 1,
			})
		end
	end

	local agents = {}
	local attention_by_session = {}
	local working_by_session = {}
	local count_by_session = {}
	local seen_agents = {}
	for _, a in raw_agents do
		seen_agents[a.pane] = true
		local pane = pane_by_id[a.pane]
		local tab_id = pane and pane.tab or nil
		local tab = tab_id and tab_by_id[tab_id] or nil
		local sid = tab and tab.session or nil
		local cwd = a.cwd or (pane and pane.cwd) or ""
		local name = nil
		if tab then
			if tab.name and tab.name ~= "" then
				name = tab.name
			elseif tab.title and tab.title ~= "" then
				name = tab.title
			end
		end
		if not name or name == "" then
			name = (pane and pane.title) or a.command or "Agent"
		end
		local state = a.state or "idle"
		local sub_parts = {}
		if a.command and a.command ~= "" then
			table.insert(sub_parts, a.command)
		end
		if a.model and a.model ~= "" then
			table.insert(sub_parts, a.model)
		end
		local sub = table.concat(sub_parts, " · ")
		if sub == "" then
			sub = shorten(cwd, 40)
		end
		local row = {
			pane = a.pane,
			name = shorten(name, 80),
			sub = shorten(sub, 60),
			state = state,
			label = STATE_LABEL[state] or state,
			detail = shorten(a.last_message or "", 180),
			where = basename(cwd),
			session = sid or 0,
			session_name = sid and (session_name[sid] or "") or "",
			focused = focused ~= nil and focused == a.pane or false,
			priority = STATE_PRIORITY[state] or 4,
		}
		table.insert(agents, row)
		if sid then
			count_by_session[sid] = (count_by_session[sid] or 0) + 1
			if state == "waiting_input" then
				attention_by_session[sid] = (attention_by_session[sid] or 0) + 1
			elseif state == "working" then
				working_by_session[sid] = (working_by_session[sid] or 0) + 1
			end
		end
	end
	for _, p in panes do
		if not seen_agents[p.pane] then
			local tab = p.tab and tab_by_id[p.tab] or nil
			local display, cmd = agent_name_for_pane(p, tab)
			if display then
				local sid = tab and tab.session or nil
				local cwd = p.cwd or (tab and tab.cwd) or ""
				local state = pane_agent_state(p)
				local sub_parts = { cmd }
				local where = basename(cwd)
				if where ~= "" then
					table.insert(sub_parts, where)
				end
				local row = {
					pane = p.pane,
					name = shorten(display, 80),
					sub = shorten(table.concat(sub_parts, " · "), 60),
					state = state,
					label = STATE_LABEL[state] or state,
					detail = shorten(p.title or "", 180),
					where = where,
					session = sid or 0,
					session_name = sid and (session_name[sid] or "") or "",
					focused = focused ~= nil and focused == p.pane or false,
					priority = STATE_PRIORITY[state] or 4,
				}
				table.insert(agents, row)
				if sid then
					count_by_session[sid] = (count_by_session[sid] or 0) + 1
					if state == "waiting_input" then
						attention_by_session[sid] = (attention_by_session[sid] or 0) + 1
					elseif state == "working" then
						working_by_session[sid] = (working_by_session[sid] or 0) + 1
					end
				end
			end
		end
	end
	table.sort(agents, function(x, y)
		if x.priority ~= y.priority then
			return x.priority < y.priority
		end
		if x.focused ~= y.focused then
			return x.focused
		end
		if x.name ~= y.name then
			return x.name < y.name
		end
		return x.pane < y.pane
	end)

	local spaces = {}
	local active_id = nil
	local active_name = nil
	for _, s in ordered_sessions(sessions) do
		local count = tabs_by_session[s.id] or 0
		local attention = attention_by_session[s.id] or 0
		local working = working_by_session[s.id] or 0
		local mark = "st-idle"
		if attention > 0 then
			mark = "st-wait"
		elseif working > 0 then
			mark = "st-work"
		elseif s.current then
			mark = "st-on"
		end
		local agent_state = "idle"
		if attention > 0 then
			agent_state = "waiting"
		elseif working > 0 then
			agent_state = "working"
		end
		local agent_total = count_by_session[s.id] or 0
		local title = (s.name or "Space") .. " · " .. tostring(count) .. (count == 1 and " tab" or " tabs")
		if agent_state == "waiting" then
			title = title .. " · " .. tostring(attention) .. " agent waiting"
		elseif agent_state == "working" then
			title = title .. " · " .. tostring(working) .. " agent working"
		elseif agent_total > 0 then
			title = title .. " · " .. tostring(agent_total) .. (agent_total == 1 and " agent idle" or " agents idle")
		end
		if s.current then
			active_id = s.id
			active_name = s.name
		end
		table.insert(spaces, {
			id = s.id,
			name = shorten(s.name or "Space", 48),
			meta = tostring(count),
			current = s.current == true,
			locked = s.locked == true,
			mark = mark,
			agent = agent_state,
			agents = agent_total,
			expanded = expanded[s.id] == true,
			tabs = tab_rows_by_session[s.id] or {},
			title = title,
		})
	end

	local counts = { wait = 0, work = 0, idle = 0, off = 0, total = #agents }
	for _, a in agents do
		if a.state == "waiting_input" then
			counts.wait += 1
		elseif a.state == "working" then
			counts.work += 1
		elseif a.state == "exited" then
			counts.off += 1
		else
			counts.idle += 1
		end
	end

	local parts = {}
	if counts.wait > 0 then
		table.insert(parts, tostring(counts.wait) .. " needs you")
	end
	if counts.work > 0 then
		table.insert(parts, tostring(counts.work) .. " working")
	end
	if #parts == 0 and #agents > 0 then
		table.insert(parts, tostring(#agents) .. " idle")
	end

	return {
		active = active_name or "Tern",
		active_id = active_id or 0,
		sessions = spaces,
		agents = agents,
		counts = counts,
		summary = table.concat(parts, " · "),
		agent_meta = if #agents == 0 then "none yet" else (tostring(#agents) .. (if #agents == 1 then " agent" else " agents")),
		sidebar_width = sidebar_width(),
	}
end

local function refresh(cx)
	local ok, err = pcall(function()
		tern.ui.update(MOUNT_ID, build_model(cx))
	end)
	if not ok then
		tern.log.warn("kyotern: refresh failed: " .. tostring(err))
	end
end

local function request_layout(cx)
	local layout = safe(function()
		return cx.settings:get("layout")
	end, nil)
	local tabs = safe(function()
		return cx.settings:get("tabs")
	end, nil)
	local saved = tern.kv.get(SAVED_KEY)
	if type(saved) ~= "table" then
		tern.kv.set(SAVED_KEY, { layout = layout, tabs = tabs })
	end
	local ok, err = pcall(function()
		cx.settings:set_many({ layout = "Studio", tabs = "Vertical" })
	end)
	if not ok then
		return false, tostring(err)
	end
	return true
end

local function apply_layout(cx, quiet)
	local ok, err = request_layout(cx)
	if not ok then
		if not quiet then
			cx:toast("error", "KyoTern: layout not applied", err)
		end
		return
	end
	tern.kv.set(APPLIED_KEY, true)
	refresh(cx)
	if not quiet then
		cx:toast("success", "KyoTern layout applied")
	end
end

local function restore_layout(cx)
	local saved = tern.kv.get(SAVED_KEY)
	if type(saved) ~= "table" then
		cx:toast("info", "KyoTern", "No saved layout to restore")
		return
	end
	local patch = {}
	if saved.layout ~= nil then
		patch.layout = saved.layout
	end
	if saved.tabs ~= nil then
		patch.tabs = saved.tabs
	end
	local ok, err = pcall(function()
		cx.settings:set_many(patch)
	end)
	if not ok then
		cx:toast("error", "KyoTern: layout not restored", tostring(err))
		return
	end
	tern.kv.set(SAVED_KEY, {})
	tern.kv.set(APPLIED_KEY, true)
	refresh(cx)
	cx:toast("success", "KyoTern layout restored")
end

local function auto_apply(cx)
	apply_sidebar_width()
	if tern.kv.get(APPLIED_KEY) == true then
		refresh(cx)
		return
	end
	local layout = safe(function()
		return cx.settings:get("layout")
	end, nil)
	local tabs = safe(function()
		return cx.settings:get("tabs")
	end, nil)
	if layout ~= "Studio" or tabs ~= "Vertical" then
		request_layout(cx)
	end
	tern.kv.set(APPLIED_KEY, true)
	refresh(cx)
end

local function focused_cwd(cx)
	local focused = safe(function()
		return cx.session:focused()
	end, nil)
	if not focused then
		return nil
	end
	local pane = safe(function()
		return cx.session:pane(focused)
	end, nil)
	if pane and pane.cwd and pane.cwd ~= "" then
		return pane.cwd
	end
	return nil
end

local function new_space(cx)
	local existing = safe(function()
		return cx.sessions:list()
	end, {}) or {}
	local used = {}
	for _, s in existing do
		used[s.name] = true
	end
	local n = #existing + 1
	local name = "Space " .. n
	while used[name] do
		n += 1
		name = "Space " .. n
	end
	local ok, result = pcall(function()
		return cx.sessions:create({ name = name, cwd = focused_cwd(cx) })
	end)
	if not ok then
		cx:toast("error", "KyoTern: space not created", tostring(result))
		return
	end
	refresh(cx)
end

local function switch_and_toggle_space(cx, raw)
	local id = tonumber(raw)
	if not id then
		return
	end
	local current = safe(function()
		return cx.sessions:current()
	end, nil)
	local set = expanded_spaces(cx)
	if current and current.id == id then
		if set[id] then
			set[id] = nil
		else
			set[id] = true
		end
	else
		local ok, err = pcall(function()
			cx.sessions:switch(id)
		end)
		if not ok then
			cx:toast("error", "KyoTern: space not switched", tostring(err))
			return
		end
		set[id] = true
	end
	save_expanded(set)
	refresh(cx)
end

local function focus_tab(cx, raw)
	local tab_id = tonumber(raw)
	if not tab_id then
		return
	end
	local all_tabs = safe(function()
		return cx.session:tabs()
	end, {}) or {}
	local target = nil
	for _, t in all_tabs do
		if t.id == tab_id then
			target = t
			break
		end
	end
	if not target then
		cx:toast("info", "KyoTern", "That tab is no longer open")
		return
	end
	local current = safe(function()
		return cx.sessions:current()
	end, nil)
	if target.session and (not current or current.id ~= target.session) then
		pcall(function()
			cx.sessions:switch(target.session)
		end)
	end
	if target.pane then
		pcall(function()
			cx.layout:focus(target.pane)
		end)
	end
	refresh(cx)
end

local function focus_agent(cx, raw)
	local pane = tonumber(raw)
	if not pane then
		return
	end
	local tab_id = safe(function()
		return cx.session:tab_of(pane)
	end, nil)
	if not tab_id then
		cx:toast("info", "KyoTern", "That agent is no longer open")
		return
	end
	local tabs = safe(function()
		return cx.session:tabs()
	end, {}) or {}
	local target_session = nil
	for _, t in tabs do
		if t.id == tab_id then
			target_session = t.session
			break
		end
	end
	local current = safe(function()
		return cx.sessions:current()
	end, nil)
	if target_session and (not current or current.id ~= target_session) then
		pcall(function()
			cx.sessions:switch(target_session)
		end)
	end
	pcall(function()
		cx.layout:focus(pane)
	end)
	refresh(cx)
end

local function open_space(cx, raw)
	local id = tonumber(raw)
	if not id then
		return
	end
	local current = safe(function()
		return cx.sessions:current()
	end, nil)
	if not current or current.id ~= id then
		local ok, err = pcall(function()
			cx.sessions:switch(id)
		end)
		if not ok then
			cx:toast("error", "KyoTern: space not switched", tostring(err))
			return
		end
	end
	local set = expanded_spaces(cx)
	set[id] = true
	save_expanded(set)
	refresh(cx)
end

local function toggle_space_only(cx, raw)
	local id = tonumber(raw)
	if not id then
		return
	end
	local set = expanded_spaces(cx)
	if set[id] then
		set[id] = nil
	else
		set[id] = true
	end
	save_expanded(set)
	refresh(cx)
end

local function close_space(cx, raw)
	local id = tonumber(raw)
	if not id then
		return
	end
	local ok, err = pcall(function()
		cx.sessions:close(id)
	end)
	if not ok then
		cx:toast("error", "KyoTern: space not closed", tostring(err))
		return
	end
	local set = expanded_spaces(cx)
	set[id] = nil
	save_expanded(set)
	refresh(cx)
end

local function close_tab(cx, raw)
	local tab_id = tonumber(raw)
	if not tab_id then
		return
	end
	local all_panes = safe(function()
		return cx.session:panes()
	end, {}) or {}
	local closed = 0
	for _, p in all_panes do
		if p.tab == tab_id then
			local ok = pcall(function()
				cx.layout:close(p.pane)
			end)
			if ok then
				closed += 1
			end
		end
	end
	if closed == 0 then
		cx:toast("info", "KyoTern", "That tab is no longer open")
		return
	end
	refresh(cx)
end

local function close_pane(cx, raw)
	local pane = tonumber(raw)
	if not pane then
		return
	end
	pcall(function()
		cx.layout:close(pane)
	end)
	refresh(cx)
end

local function move_space(cx, raw, dir)
	local id = tonumber(raw)
	if not id then
		return
	end
	local ids = current_order_ids(cx)
	local at = nil
	for i, v in ipairs(ids) do
		if v == id then
			at = i
			break
		end
	end
	if not at then
		return
	end
	local to = at + dir
	if to < 1 or to > #ids then
		return
	end
	ids[at], ids[to] = ids[to], ids[at]
	save_space_order(ids)
	refresh(cx)
end

local function reorder_space(cx, raw)
	local dragged_raw, target_raw = string.match(raw or "", "^(%d+):(%d+)$")
	local dragged, target = tonumber(dragged_raw), tonumber(target_raw)
	if not dragged or not target then
		return
	end
	local ids = current_order_ids(cx)
	local from = nil
	for i, v in ipairs(ids) do
		if v == dragged then
			from = i
			break
		end
	end
	if not from then
		return
	end
	table.remove(ids, from)
	local at = #ids + 1
	if target ~= 0 and target ~= dragged then
		for i, v in ipairs(ids) do
			if v == target then
				at = i
				break
			end
		end
	end
	table.insert(ids, at, dragged)
	save_space_order(ids)
	refresh(cx)
end

local function reorder_tab(cx, raw)
	local dragged_raw, target_raw = string.match(raw or "", "^(%d+):(%d+)$")
	local dragged, target = tonumber(dragged_raw), tonumber(target_raw)
	if not dragged or not target then
		return
	end
	local all_tabs = safe(function()
		return cx.session:tabs()
	end, {}) or {}
	local session_id = nil
	for _, t in all_tabs do
		if t.id == dragged then
			session_id = t.session
			break
		end
	end
	if not session_id then
		return
	end
	local session_tabs = {}
	for _, t in all_tabs do
		if t.session == session_id then
			table.insert(session_tabs, t)
		end
	end
	table.sort(session_tabs, function(a, b)
		return (a.position or 0) < (b.position or 0)
	end)
	local ids = {}
	for _, t in session_tabs do
		ids[#ids + 1] = t.id
	end
	local from = nil
	for i, v in ipairs(ids) do
		if v == dragged then
			from = i
			break
		end
	end
	if not from then
		return
	end
	table.remove(ids, from)
	local at = #ids + 1
	if target ~= 0 and target ~= dragged then
		for i, v in ipairs(ids) do
			if v == target then
				at = i
				break
			end
		end
	end
	table.insert(ids, at, dragged)
	for i, tab_id in ipairs(ids) do
		pcall(function()
			cx.layout:order_tab(tab_id, i)
		end)
	end
	refresh(cx)
end

local function rename_tab(cx, raw)
	local tab_id = tonumber(raw)
	if not tab_id then
		return
	end
	local all_tabs = safe(function()
		return cx.session:tabs()
	end, {}) or {}
	local current_name = ""
	for _, t in all_tabs do
		if t.id == tab_id then
			current_name = t.name or ""
			break
		end
	end
	cx:prompt({ value = current_name, placeholder = "Tab name", action = "rename tab" }):next(function(text, _err, next_cx)
		if not next_cx or text == nil then
			return
		end
		local name = text
		if name == "" then
			name = nil
		end
		pcall(function()
			next_cx.layout:name_tab(tab_id, name)
		end)
		refresh(next_cx)
	end)
end

local function handle_action(cx, action)
	if action == "new_space" then
		new_space(cx)
	elseif action == "new_tab" then
		cx:command("new_tab")
	elseif action == "new_tab_space" then
		cx:command("new_tab")
	elseif action == "files" then
		cx:command("files")
	elseif action == "palette" then
		cx:action("palette")
	elseif action == "settings" then
		cx:command("preferences")
	elseif action == "width_down" then
		adjust_sidebar_width(cx, -1)
	elseif action == "width_up" then
		adjust_sidebar_width(cx, 1)
	elseif action == "apply" then
		apply_layout(cx)
	elseif action == "restore" then
		restore_layout(cx)
	elseif string.sub(action, 1, 9) == "space_up:" then
		move_space(cx, string.sub(action, 10), -1)
	elseif string.sub(action, 1, 11) == "space_down:" then
		move_space(cx, string.sub(action, 12), 1)
	elseif string.sub(action, 1, 11) == "space_move:" then
		reorder_space(cx, string.sub(action, 12))
	elseif string.sub(action, 1, 9) == "tab_move:" then
		reorder_tab(cx, string.sub(action, 10))
	elseif string.sub(action, 1, 11) == "tab_rename:" then
		rename_tab(cx, string.sub(action, 12))
	elseif string.sub(action, 1, 11) == "space_open:" then
		open_space(cx, string.sub(action, 12))
	elseif string.sub(action, 1, 13) == "space_toggle:" then
		toggle_space_only(cx, string.sub(action, 14))
	elseif string.sub(action, 1, 12) == "space_close:" then
		close_space(cx, string.sub(action, 13))
	elseif string.sub(action, 1, 6) == "space:" then
		switch_and_toggle_space(cx, string.sub(action, 7))
	elseif string.sub(action, 1, 9) == "tab_open:" then
		focus_tab(cx, string.sub(action, 10))
	elseif string.sub(action, 1, 10) == "tab_close:" then
		close_tab(cx, string.sub(action, 11))
	elseif string.sub(action, 1, 4) == "tab:" then
		focus_tab(cx, string.sub(action, 5))
	elseif string.sub(action, 1, 11) == "agent_open:" then
		focus_agent(cx, string.sub(action, 12))
	elseif string.sub(action, 1, 12) == "agent_close:" then
		close_pane(cx, string.sub(action, 13))
	elseif string.sub(action, 1, 6) == "agent:" then
		focus_agent(cx, string.sub(action, 7))
	end
end

local pending_actions = {}
local dispatch_scheduled = false

local function run_pending(cx)
	if not cx then
		return
	end
	local actions = pending_actions
	pending_actions = {}
	for _, action in actions do
		local ok, err = pcall(handle_action, cx, action)
		if not ok then
			tern.log.warn("kyotern: action failed: " .. tostring(err))
		end
	end
	refresh(cx)
end

local function dispatch(action)
	table.insert(pending_actions, action)
	if dispatch_scheduled then
		return
	end
	dispatch_scheduled = true
	local ok = pcall(function()
		tern.timer(0, function(cx)
			dispatch_scheduled = false
			run_pending(cx)
		end)
	end)
	if not ok then
		dispatch_scheduled = false
	end
end

local function on_mount_event(ev)
	if ev.ev == "drop" then
		local payload, before = string.match(tostring(ev.value or ""), "^([^\t]*)\t([^\t]*)$")
		local kind, pid = string.match(payload or "", "^(%a+):(%d+)$")
		if kind == "space" and pid then
			local target = tonumber(string.match(before or "", "^space_(%d+)")) or 0
			dispatch("space_move:" .. pid .. ":" .. target)
		elseif kind == "tab" and pid then
			local target = tonumber(string.match(before or "", "^tab_(%d+)")) or 0
			dispatch("tab_move:" .. pid .. ":" .. target)
		end
		return
	end
	if ev.ev == "menu" then
		local choice = tostring(ev.value or "")
		if choice == "" then
			return
		end
		local mkey = tostring(ev.key or "")
		local mspace = string.match(mkey, "^space_(%d+)")
		local mtab = string.match(mkey, "^tab_(%d+)")
		local mpane = string.match(mkey, "^agent_(%d+)")
		if mspace then
			dispatch("space_" .. choice .. ":" .. mspace)
		elseif mtab then
			dispatch("tab_" .. choice .. ":" .. mtab)
		elseif mpane then
			dispatch("agent_" .. choice .. ":" .. mpane)
		end
		return
	end
	if ev.ev ~= "click" then
		return
	end
	local key = tostring(ev.key or "")
	local action = nil
	local space_id = string.match(key, "^space_(%d+)")
	local tab_id = string.match(key, "^tab_(%d+)")
	local pane_id = string.match(key, "^agent_(%d+)")
	if space_id then
		action = "space:" .. space_id
	elseif tab_id then
		action = "tab:" .. tab_id
	elseif pane_id then
		action = "agent:" .. pane_id
	elseif string.sub(key, 1, 4) == "act_" then
		action = string.sub(key, 5)
	end
	if action then
		dispatch(action)
	end
end

tern.ui.mount(MOUNT_ID, {
	ui = "sidebar",
	slot = "sidebar.panel",
	model = {
		active = "Tern",
		sessions = {},
		agents = {},
		counts = { wait = 0, work = 0, idle = 0, off = 0, total = 0 },
		summary = "",
		agent_meta = "none yet",
		sidebar_width = sidebar_width(),
	},
	event = on_mount_event,
})

tern.command({
	id = "apply",
	title = "KyoTern: Apply layout",
	icon = "terminal",
	group = "KyoTern",
	run = function(cx)
		apply_layout(cx)
	end,
})

tern.command({
	id = "restore",
	title = "KyoTern: Restore Tern layout",
	icon = "terminal",
	group = "KyoTern",
	run = function(cx)
		restore_layout(cx)
	end,
})

tern.command({
	id = "new-space",
	title = "KyoTern: New space",
	icon = "terminal",
	group = "KyoTern",
	run = function(cx)
		new_space(cx)
	end,
})

tern.on("window_start", function(cx)
	auto_apply(cx)
end)

for _, name in { "focus", "pane_created", "pane_closed", "tab_created", "tab_closed", "agent_state", "agent_finished", "command_started", "command_finished", "session_ended", "title", "cwd" } do
	tern.on(name, function(_ev, cx)
		refresh(cx)
	end)
end

pcall(function()
	tern.timer(0, function(cx)
		if cx then
			auto_apply(cx)
		end
	end)
end)
