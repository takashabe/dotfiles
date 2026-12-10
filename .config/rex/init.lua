-- cmd+k: clear the terminal, as in Terminal.app / iTerm2 / Ghostty; the session picker moves under the tmux prefix
rex.bind("cmd+k", "com.superlogical.terminal.clear")
rex.bind("ctrl+t>w", "session.switch")

-- tmux (~/.tmux.conf), prefix ctrl+t
rex.bind("ctrl+t>ctrl+t", "pane.send_key", { key = "ctrl+t" })
rex.bind("ctrl+t>c", "client.tab.new")
rex.bind("ctrl+t>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+t>-", "pane.split", { direction = "down" })
rex.bind("ctrl+t>ctrl+[", "pane.copy_mode.enter")
rex.bind("ctrl+t>ctrl+]", "pane.paste")

-- tmux bind -r: Rex has no repeat timer, so ctrl+t r enters a mode that repeats them
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+t>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/ctrl+[", "pane.copy_mode.enter")
rex.bind("repeat/ctrl+]", "pane.paste")

-- Ghostty (~/.config/ghostty/config)
rex.bind("cmd+0", "client.font.reset")
