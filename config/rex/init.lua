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
rex.bind(leader .. ">h", "pane.focus", { direction = "left" })
rex.bind(leader .. ">j", "pane.focus", { direction = "down" })
rex.bind(leader .. ">k", "pane.focus", { direction = "up" })
rex.bind(leader .. ">l", "pane.focus", { direction = "right" })

-- ~/.config/tmux/conf/tmux-lean_bindings.conf:13  resize-pane -R 40
-- tmux resizes by columns; Rex's amount is a percentage of the split.
rex.bind(leader .. ">shift+r", "pane.resize", { direction = "right", amount = 20 })

-- ~/.config/tmux/conf/tmux-lean_bindings.conf:16  tmux-equalize-panes
rex.bind(leader .. ">shift+e", "pane.balance")

-- tmux: stock bindings
rex.bind(leader .. ">c", "client.tab.new")
rex.bind(leader .. ">n", "client.tab.next")
rex.bind(leader .. ">p", "client.tab.previous")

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
