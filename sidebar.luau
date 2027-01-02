local state = {
	session_sig = "",
	agent_sig = "",
	session_keys = {},
	agent_keys = {},
	model = nil,
}

local function set_classes(ui, key, classes)
	ui.classes(key, classes)
end

local function attr(ui, key, name, value)
	ui.attr(key, name, tostring(value or ""))
end

local function set_text(ui, key, value)
	ui.text(key, type(value) == "string" and value or tostring(value or ""))
end

local function update_tab_row(ui, parent, tab)
	local key = "tab_" .. tostring(tab.id)
	ui.el(key, parent, "button")
	attr(ui, key, "type", "button")
	ui.bind(key, "click")
	ui.bind(key, "contextmenu")
	ui.drag(key, "tab:" .. tostring(tab.id), { threshold = 4, axis = "y" })
	ui.el(key .. "_dot", key, "span")
	ui.el(key .. "_body", key, "span")
	ui.el(key .. "_name", key .. "_body", "span")
	ui.el(key .. "_sub", key .. "_body", "span")
	ui.el(key .. "_meta", key, "span")
	set_classes(ui, key, "hd-tab" .. (if tab.active then " on" else ""))
	local title = tab.name or "Tab"
	if tab.sub and tab.sub ~= "" then
		title = title .. " - " .. tab.sub
	end
	attr(ui, key, "title", title)
	set_classes(ui, key .. "_dot", "hd-tab-dot" .. (if tab.active then " on" else ""))
	set_classes(ui, key .. "_body", "hd-agent-body")
	set_classes(ui, key .. "_name", "hd-tab-name")
	set_classes(ui, key .. "_sub", "hd-agent-sub")
	set_classes(ui, key .. "_meta", "hd-tab-meta")
	set_text(ui, key .. "_name", tab.name or "")
	set_text(ui, key .. "_sub", tab.sub or "")
	set_text(ui, key .. "_meta", tab.meta or "")
	return key
end

local function update_session_row(ui, row, fresh)
	local key = "space_" .. tostring(row.id)
	local group = key .. "_group"
	local tabs_key = key .. "_tabs"
	if fresh then
		ui.el(group, "spaces-list", "div")
		set_classes(ui, group, "hd-space")
		ui.drag(group, "space:" .. tostring(row.id), { threshold = 4, axis = "y" })
		ui.el(key, group, "button")
		attr(ui, key, "type", "button")
		ui.bind(key, "click")
		ui.bind(key, "contextmenu")
		ui.el(key .. "_grip", key, "span")
		ui.el(key .. "_mark", key, "span")
		ui.el(key .. "_chev", key, "span")
		ui.el(key .. "_name", key, "span")
		ui.el(key .. "_agent", key, "span")
		ui.el(key .. "_meta", key, "span")
		ui.el(tabs_key, group, "div")
		ui.bind(tabs_key, "drop")
		attr(ui, tabs_key, "data-drop-accept", "tab:")
		for _, tab in row.tabs or {} do
			update_tab_row(ui, tabs_key, tab)
		end
	end
	local is_open = row.expanded == true
	set_classes(ui, key, "hd-row" .. (if row.current then " on" else ""))
	attr(ui, key, "title", row.title or row.name or "")
	set_classes(ui, key .. "_grip", "hd-grip")
	set_classes(ui, key .. "_mark", "hd-mark " .. tostring(row.mark or "st-idle"))
	set_classes(ui, key .. "_chev", "hd-chev" .. (if is_open then " open" else ""))
	set_text(ui, key .. "_chev", "›")
	set_classes(ui, key .. "_name", "hd-row-name")
	set_classes(ui, key .. "_agent", "hd-agent-ind " .. tostring(row.agent or "idle"))
	set_classes(ui, key .. "_meta", "hd-row-meta")
	set_text(ui, key .. "_name", row.name or "")
	set_text(ui, key .. "_meta", row.meta or "")
	set_classes(ui, tabs_key, if is_open then "hd-tabs" else "hd-tabs hide")
	return group
end

local function update_agent_row(ui, row, fresh)
	local key = "agent_" .. tostring(row.pane)
	if fresh then
		ui.el(key, "agents-list", "button")
		attr(ui, key, "type", "button")
		ui.bind(key, "click")
		ui.bind(key, "contextmenu")
		ui.el(key .. "_dot", key, "span")
		ui.el(key .. "_body", key, "span")
		ui.el(key .. "_name", key .. "_body", "span")
		ui.el(key .. "_sub", key .. "_body", "span")
		ui.el(key .. "_label", key, "span")
	end
	local state = tostring(row.state or "idle")
	set_classes(ui, key, "hd-agent state-" .. state .. (if row.focused then " on" else ""))
	local title = row.name or "Agent"
	if row.detail and row.detail ~= "" then
		title = title .. " - " .. row.detail
	end
	attr(ui, key, "title", title)
	set_classes(ui, key .. "_dot", "hd-dot state-" .. state)
	set_classes(ui, key .. "_body", "hd-agent-body")
	set_classes(ui, key .. "_name", "hd-agent-name")
	set_classes(ui, key .. "_sub", "hd-agent-sub")
	set_classes(ui, key .. "_label", "hd-agent-label")
	set_text(ui, key .. "_name", row.name or "")
	set_text(ui, key .. "_sub", row.sub or "")
	set_text(ui, key .. "_label", row.label or "")
	return key
end

local function sync_sessions(ui, rows)
	local parts = {}
	for _, row in rows do
		local tab_parts = {}
		for _, tab in row.tabs or {} do
			tab_parts[#tab_parts + 1] = tostring(tab.id) .. ":" .. tostring(tab.name or "") .. ":" .. (if tab.active then "1" else "0") .. ":" .. tostring(tab.sub or "")
		end
		parts[#parts + 1] = tostring(row.id) .. ":" .. (if row.expanded then "1" else "0") .. ":[" .. table.concat(tab_parts, ";") .. "]"
	end
	local sig = table.concat(parts, ",")
	local fresh = sig ~= state.session_sig
	if fresh then
		for _, old in state.session_keys do
			ui.remove(old)
		end
		state.session_keys = {}
	end
	local keys = {}
	for _, row in rows do
		keys[#keys + 1] = update_session_row(ui, row, fresh)
	end
	state.session_keys = keys
	state.session_sig = sig
end

local function sync_agents(ui, rows)
	local parts = {}
	for _, row in rows do
		parts[#parts + 1] = "agent_" .. tostring(row.pane)
	end
	local sig = table.concat(parts, ",")
	local fresh = sig ~= state.agent_sig
	if fresh then
		for _, old in state.agent_keys do
			ui.remove(old)
		end
		state.agent_keys = {}
	end
	local keys = {}
	for _, row in rows do
		keys[#keys + 1] = update_agent_row(ui, row, fresh)
	end
	state.agent_keys = keys
	state.agent_sig = sig
end

local function update(ui, model)
	if type(model) ~= "table" then
		return
	end
	local sessions = model.sessions or {}
	local agents = model.agents or {}
	set_text(ui, "active", model.active or "Tern")
	set_text(ui, "spaces-count", tostring(#sessions))
	set_text(ui, "agents-count", model.agent_meta or "")
	sync_sessions(ui, sessions)
	sync_agents(ui, agents)
	local empty = #agents == 0
	set_classes(ui, "agents-empty", if empty then "hd-empty" else "hd-empty hide")
	set_text(ui, "agents-empty", if empty then "No agents running. Open a chat or run an agent to see it here." else "")
	local summary = model.summary
	if type(summary) ~= "string" or summary == "" then
		summary = if empty then "No agents yet" else "Agents"
	end
	set_text(ui, "summary", summary)
	local width = math.floor(tonumber(model.sidebar_width) or 268)
	set_text(ui, "width_label", tostring(width) .. "px")
	attr(ui, "width_label", "title", "Sidebar width")
	state.model = model
end

local function mount(ui, model)
	ui.el("root", "", "div")
	set_classes(ui, "root", "hd")

	ui.el("top", "root", "div")
	set_classes(ui, "top", "hd-top")
	ui.el("brand", "top", "span")
	set_classes(ui, "brand", "hd-brand")
	attr(ui, "brand", "title", "KyoTern")
	attr(ui, "brand", "aria-label", "KyoTern")
	ui.el("active", "top", "span")
	set_classes(ui, "active", "hd-active")
	ui.el("act_files", "top", "button")
	attr(ui, "act_files", "type", "button")
	attr(ui, "act_files", "title", "Show/hide files  ⌃⌘E")
	attr(ui, "act_files", "aria-label", "Show/hide files")
	ui.bind("act_files", "click")
	set_classes(ui, "act_files", "hd-icon")
	ui.svg("act_files", [[<svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M2 4.5h3.8l1.2 1.5H14v6.5a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1z"/></svg>]])
	ui.el("act_palette", "top", "button")
	attr(ui, "act_palette", "type", "button")
	attr(ui, "act_palette", "title", "Command palette")
	attr(ui, "act_palette", "aria-label", "Command palette")
	ui.bind("act_palette", "click")
	set_classes(ui, "act_palette", "hd-icon")
	set_text(ui, "act_palette", "⌘K")
	ui.el("act_new_tab", "top", "button")
	attr(ui, "act_new_tab", "type", "button")
	attr(ui, "act_new_tab", "title", "New tab")
	attr(ui, "act_new_tab", "aria-label", "New tab")
	ui.bind("act_new_tab", "click")
	set_classes(ui, "act_new_tab", "hd-icon")
	set_text(ui, "act_new_tab", "+")

	ui.el("scroll", "root", "div")
	set_classes(ui, "scroll", "hd-scroll")

	ui.el("spaces", "scroll", "section")
	set_classes(ui, "spaces", "hd-sec hd-sec-spaces")
	ui.el("spaces-head", "spaces", "div")
	set_classes(ui, "spaces-head", "hd-sec-head")
	ui.el("spaces-title", "spaces-head", "span")
	set_classes(ui, "spaces-title", "hd-sec-title")
	set_text(ui, "spaces-title", "SPACES")
	ui.el("spaces-count", "spaces-head", "span")
	set_classes(ui, "spaces-count", "hd-sec-count")
	ui.el("act_new_space", "spaces-head", "button")
	attr(ui, "act_new_space", "type", "button")
	attr(ui, "act_new_space", "title", "New space")
	attr(ui, "act_new_space", "aria-label", "New space")
	ui.bind("act_new_space", "click")
	set_classes(ui, "act_new_space", "hd-mini hd-sec-plus")
	set_text(ui, "act_new_space", "+")
	ui.el("act_new_tab_space", "spaces-head", "button")
	attr(ui, "act_new_tab_space", "type", "button")
	attr(ui, "act_new_tab_space", "title", "New tab in active space")
	attr(ui, "act_new_tab_space", "aria-label", "New tab in active space")
	ui.bind("act_new_tab_space", "click")
	set_classes(ui, "act_new_tab_space", "hd-mini hd-sec-plus hd-sec-tabplus")
	set_text(ui, "act_new_tab_space", "+")
	ui.el("spaces-list", "spaces", "div")
	set_classes(ui, "spaces-list", "hd-list")
	ui.bind("spaces-list", "drop")
	attr(ui, "spaces-list", "data-drop-accept", "space:")

	ui.el("agents", "scroll", "section")
	set_classes(ui, "agents", "hd-sec hd-sec-agents")
	ui.el("agents-head", "agents", "div")
	set_classes(ui, "agents-head", "hd-sec-head")
	ui.el("agents-title", "agents-head", "span")
	set_classes(ui, "agents-title", "hd-sec-title")
	set_text(ui, "agents-title", "AGENTS")
	ui.el("agents-count", "agents-head", "span")
	set_classes(ui, "agents-count", "hd-sec-count")
	ui.el("agents-list", "agents", "div")
	set_classes(ui, "agents-list", "hd-list")
	ui.el("agents-empty", "agents", "div")
	set_classes(ui, "agents-empty", "hd-empty")

	ui.el("foot", "root", "footer")
	set_classes(ui, "foot", "hd-foot")
	ui.el("summary", "foot", "span")
	set_classes(ui, "summary", "hd-summary")
	ui.el("act_width_down", "foot", "button")
	attr(ui, "act_width_down", "type", "button")
	attr(ui, "act_width_down", "title", "Shrink sidebar")
	attr(ui, "act_width_down", "aria-label", "Shrink sidebar")
	ui.bind("act_width_down", "click")
	set_classes(ui, "act_width_down", "hd-foot-btn")
	set_text(ui, "act_width_down", "-")
	ui.el("width_label", "foot", "span")
	set_classes(ui, "width_label", "hd-width-label")
	ui.el("act_width_up", "foot", "button")
	attr(ui, "act_width_up", "type", "button")
	attr(ui, "act_width_up", "title", "Widen sidebar")
	attr(ui, "act_width_up", "aria-label", "Widen sidebar")
	ui.bind("act_width_up", "click")
	set_classes(ui, "act_width_up", "hd-foot-btn")
	set_text(ui, "act_width_up", "+")
	ui.el("act_settings", "foot", "button")
	attr(ui, "act_settings", "type", "button")
	attr(ui, "act_settings", "title", "Settings")
	attr(ui, "act_settings", "aria-label", "Settings")
	ui.bind("act_settings", "click")
	set_classes(ui, "act_settings", "hd-foot-btn")
	set_text(ui, "act_settings", "Settings")

	update(ui, model)
end

local function space_expanded(id)
	local model = state.model
	if type(model) ~= "table" or type(model.sessions) ~= "table" then
		return false
	end
	for _, s in model.sessions do
		if tostring(s.id) == tostring(id) then
			return s.expanded == true
		end
	end
	return false
end

local function menu_rows_for(key)
	local space_id = string.match(key, "^space_(%d+)")
	if space_id then
		return {
			{ id = "open", label = "Open space" },
			{ id = "toggle", label = if space_expanded(space_id) then "Collapse" else "Expand" },
			{ id = "up", label = "Move up" },
			{ id = "down", label = "Move down" },
			"-",
			{ id = "close", label = "Close space", destructive = true },
		}
	end
	if string.match(key, "^tab_(%d+)") then
		return {
			{ id = "open", label = "Open tab" },
			{ id = "rename", label = "Rename tab" },
			"-",
			{ id = "close", label = "Close tab", destructive = true },
		}
	end
	if string.match(key, "^agent_(%d+)") then
		return {
			{ id = "open", label = "Focus agent" },
			"-",
			{ id = "close", label = "Close agent pane", destructive = true },
		}
	end
	return nil
end

local function confirm_title(key)
	if string.match(key, "^space_") then
		return "Close this space?"
	end
	if string.match(key, "^tab_") then
		return "Close this tab?"
	end
	return "Close this agent pane?"
end

local function event(ui, ev)
	if ev.ev == "drop" then
		local payload, _index, before = string.match(tostring(ev.value or ""), "^([^\t]*)\t(%d*)\t([^\t]*)$")
		if payload and payload ~= "" then
			ui.send("spaces-list", "drop", payload .. "\t" .. (before or ""))
		end
		return
	end
	if ev.ev == "contextmenu" then
		local rows = menu_rows_for(tostring(ev.key or ""))
		if rows then
			ui.menu(ev.key, rows, { x = ev.clientX or 0, y = ev.clientY or 0 })
		end
		return
	end
	if ev.ev == "menu" then
		local choice = ev.value or ""
		if choice == "close" then
			ui.confirm(ev.key, {
				title = confirm_title(tostring(ev.key or "")),
				message = "Its panes and programs will end. This cannot be undone.",
				confirm = "Close",
				destructive = true,
				default = "cancel",
			})
		elseif choice ~= "" then
			ui.send(ev.key, "menu", choice)
		end
		return
	end
	if ev.ev == "confirm" then
		if ev.value == "confirm" then
			ui.send(ev.key, "menu", "close")
		end
		return
	end
	ui.send(ev.key, ev.ev, ev.value or "")
end

return {
	mount = mount,
	update = update,
	event = event,
}
