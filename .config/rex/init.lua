-- tmux の choose-tree（prefix w）と同じ手癖でセッションピッカーを開く
rex.bind("ctrl+t>w", "session.switch")

-- tmux (~/.tmux.conf), prefix ctrl+t
rex.bind("ctrl+t>ctrl+t", "pane.send_key", { key = "ctrl+t" })
rex.bind("ctrl+t>c", "client.tab.new")
rex.bind("ctrl+t>k", "client.tab.close")
rex.bind("ctrl+t>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+t>-", "pane.split", { direction = "down" })
rex.bind("ctrl+t>z", "pane.zoom")
rex.bind("ctrl+t>ctrl+[", "pane.copy_mode.enter")
rex.bind("ctrl+t>ctrl+]", "pane.paste")
-- 方向移動にしないのは、tmux の prefix h/l が前後巡回で手癖がそちらに付いているため
rex.bind("ctrl+t>h", "pane.focus_previous")
rex.bind("ctrl+t>l", "pane.focus_next")

-- tmux bind -r: Rex has no repeat timer, so ctrl+t r enters a mode that repeats them
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+t>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/ctrl+[", "pane.copy_mode.enter")
rex.bind("repeat/ctrl+]", "pane.paste")
rex.bind("repeat/h", "pane.focus_previous")
rex.bind("repeat/l", "pane.focus_next")

-- Ghostty (~/.config/ghostty/config)
rex.bind("cmd+0", "client.font.reset")
