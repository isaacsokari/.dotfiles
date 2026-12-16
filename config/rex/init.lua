-- Rex configuration, migrated from tmux, Herdr, Ghostty, kitty, WezTerm and iTerm2.

-- tmux prefix
local leader = "ctrl+b"

-- Pressing the prefix twice sends it to the program in the pane.
rex.bind(leader .. ">" .. leader, "pane.send_key", { key = leader })

-- tmux: custom bindings
-- ~/.config/tmux/conf/tmux-settings.conf:25  bind '"' split-window -v
rex.bind(leader .. ">shift+'", "pane.split", { direction = "down" })

-- ~/.config/tmux/conf/tmux-settings.conf:26  bind % split-window -h
rex.bind(leader .. ">shift+5", "pane.split", { direction = "right" })

-- ~/.config/tmux/conf/tmux-lean_bindings.conf:8-11  select-pane -L/-D/-U/-R
-- Like tmux, when several panes lie that way, go to the one you were last in.
-- Rex 1.0's built-in pane.focus always picks the same one. Its docs say later
-- servers remember, so this can become pane.focus again after an upgrade.
local left_at = {} -- block_id -> the move on which focus last left it
local moves = 0

local function add_rects(node, rects)
	if node.split then
		add_rects(node.split.before, rects)
		add_rects(node.split.after, rects)
	else
		local x, y, w, h = unpack(node.rect)
		rects[node.block_id] = { left = x, right = x + w, up = y, down = y + h }
	end
	return rects
end

-- The most recently left pane on that side of block_id, or nil if none was visited.
local function last_neighbor(rects, block_id, direction)
	local opposite = { left = "right", right = "left", up = "down", down = "up" }
	local horizontal = direction == "left" or direction == "right"
	local near, far = "left", "right"
	if horizontal then
		near, far = "up", "down"
	end

	local from, slack = rects[block_id], 0.0001
	local edge = from[direction]
	-- At the window's edge, wrap around to the other side, as pane.focus does.
	if edge < slack then
		edge = 1
	elseif edge > 1 - slack then
		edge = 0
	end

	local best
	for id, rect in pairs(rects) do
		local borders = math.abs(rect[opposite[direction]] - edge) < slack
		local overlaps = rect[near] < from[far] - slack and rect[far] > from[near] + slack
		if id ~= block_id and borders and overlaps and left_at[id] then
			if best == nil or left_at[id] > left_at[best] then
				best = id
			end
		end
	end
	return best
end

rex.action({
	name = "focus_pane",
	title = "Focus Pane, Returning to the Last One Used",
	args = { direction = "string" },
	run = function(ctx, args)
		local view, err = rex.session.view({})
		if err ~= nil then
			error(err, 0)
		end

		moves = moves + 1
		left_at[ctx.block_id] = moves

		local target
		for _, window in ipairs(view.windows) do
			local tiled = window.layers[1]
			local rects = tiled.layout and add_rects(tiled.layout, {}) or {}
			if rects[ctx.block_id] then
				target = last_neighbor(rects, ctx.block_id, args.direction)
			end
		end

		local _, focus_err
		if target then
			_, focus_err = rex.session.focus_block({ block_id = target })
		else
			_, focus_err = rex.session.focus_direction({ direction = args.direction, wrap = true })
		end
		if focus_err ~= nil then
			error(focus_err, 0)
		end
	end,
})
-- left
rex.bind(leader .. ">h", "focus_pane", { direction = "left" })
rex.bind(leader .. ">Left", "focus_pane", { direction = "left" })
-- down
rex.bind(leader .. ">j", "focus_pane", { direction = "down" })
rex.bind(leader .. ">Down", "focus_pane", { direction = "down" })
-- up
rex.bind(leader .. ">k", "focus_pane", { direction = "up" })
rex.bind(leader .. ">Up", "focus_pane", { direction = "up" })
-- right
rex.bind(leader .. ">l", "focus_pane", { direction = "right" })
rex.bind(leader .. ">Right", "focus_pane", { direction = "right" })

-- ~/.config/tmux/conf/tmux-lean_bindings.conf:13  resize-pane -R 40
-- tmux resizes by columns; Rex's amount is a percentage of the split.
rex.bind(leader .. ">shift+r", "pane.resize", { direction = "right", amount = 20 })

-- ~/.config/tmux/conf/tmux-lean_bindings.conf:16  tmux-equalize-panes
rex.bind(leader .. ">shift+e", "pane.balance")

-- tmux: stock bindings
rex.bind(leader .. ">c", "client.tab.new")
rex.bind(leader .. ">n", "client.tab.next")
rex.bind(leader .. ">p", "client.tab.previous")

-- Goes back to the last place you were that fits filter, and has the app show it.
local function go_back(ctx, filter)
	local last, err = rex.call("focus_history.reverse", filter)
	if err ~= nil then
		error(err, 0)
	end

	-- That only moves the server's focus, so have the app show the tab too.
	-- From the CLI (origin "api") there may be no app to ask.
	if last.reversed and ctx.origin ~= "api" then
		rex.client.queue("session.select", {
			session_id = last.session_id,
			window_id = last.window_id,
		})
	end
end

-- last-window: return to the tab you were in before. Press again to go back.
rex.action({
	name = "last_window",
	title = "Go to Last Used Tab",
	run = function(ctx)
		local view, err = rex.session.view({})
		if err ~= nil then
			error(err, 0)
		end
		go_back(ctx, { session_id = ctx.session_id, not_window_id = view.active_window_id })
	end,
})
rex.bind(leader .. ">b", "last_window")

-- switch-client -l: the same, for sessions.
rex.action({
	name = "last_session",
	title = "Go to Last Used Session",
	run = function(ctx)
		go_back(ctx, { not_session_id = ctx.session_id })
	end,
})
rex.bind(leader .. ">shift+l", "last_session")

for i = 1, 9 do
	rex.bind(leader .. ">" .. i, "client.tab.goto", { index = i })
end

rex.bind(leader .. ">,", "client.tab.rename")
rex.bind(leader .. ">z", "pane.zoom")
rex.bind(leader .. ">x", "pane.close")
rex.bind(leader .. ">[", "pane.copy_mode.enter")
rex.bind(leader .. ">s", "session.switch")
rex.bind(leader .. ">shift+4", "session.rename") -- $

-- { and } swap the focused pane with the previous or next one, wrapping around.
-- Rex's built-in pane.move only goes by direction.
rex.action({
	name = "swap_pane",
	title = "Swap Pane with Previous or Next",
	args = { step = "integer" },
	run = function(ctx, args)
		local view, err = rex.session.view({})
		if err ~= nil then
			error(err, 0)
		end

		for _, window in ipairs(view.windows) do
			for _, layer in ipairs(window.layers) do
				for i, block in ipairs(layer.blocks) do
					if block.block_id == ctx.block_id then
						local other = layer.blocks[(i - 1 + args.step) % #layer.blocks + 1]
						if other.block_id ~= block.block_id then
							local _, swap_err = rex.session.swap_blocks({
								block_id = block.block_id,
								other_block_id = other.block_id,
							})
							if swap_err ~= nil then
								error(swap_err, 0)
							end
						end
						return
					end
				end
			end
		end
	end,
})
rex.bind(leader .. ">shift+[", "swap_pane", { step = -1 })
rex.bind(leader .. ">shift+]", "swap_pane", { step = 1 })

-- WezTerm
-- ~/.wezterm.lua:42-46  { key = "Enter", mods = "SUPER", action = ToggleFullScreen }
rex.bind("cmd+enter", "client.window.fullscreen.toggle")
