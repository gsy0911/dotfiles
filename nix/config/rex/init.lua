-- Rex configuration, migrated from zellij, Herdr, Ghostty, WezTerm and iTerm2.

------------------------------------------------------------------------
-- Helper actions
------------------------------------------------------------------------

rex.action{
  name  = "then_normal",
  title = "Run an action and return to normal mode",
  args  = { action = "string", args = "object?" },
  run   = function(ctx, args)
    rex.client.queue(args.action, args.args or {})
    rex.client.queue("client.mode.exit_all")
  end,
}

-- zellij's SwitchToMode from one mode to another: leave the current mode, enter the next.
rex.action{
  name  = "switch_mode",
  title = "Switch to another key mode",
  args  = { name = "string" },
  run   = function(ctx, args)
    rex.client.queue("client.mode.exit_all")
    rex.client.queue("client.mode.enter", { name = args.name })
  end,
}

-- Herdr's new-space.sh: a session with fixed tabs, opened on the first one.
-- The tabs start in the focused terminal's working directory.
rex.action{
  name  = "new_space",
  title = "New Session from Template (control-agent / nvim / shell)",
  run   = function(ctx, args)
    local options = {}
    if ctx.block_id then
      local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
      if p and p.foreground then options.cwd = p.foreground.cwd end
    end

    local windows = {}
    for _, label in ipairs({ "control-agent", "nvim", "shell" }) do
      windows[#windows + 1] = {
        window_label = label,
        layout = rex.layout.block{
          flavor  = "com.superlogical.terminal.shell",
          options = options,
        },
      }
    end

    local s, err = rex.call("session.create", { initial_windows = windows })
    if err ~= nil then error(err, 0) end
    -- The last window starts active, so ask for the first one.
    rex.client.queue("session.select", {
      session_id = s.session_id,
      window_id  = s.initial_windows[1].window_id,
    })
    return { session_id = s.session_id }
  end,
}

------------------------------------------------------------------------
-- Herdr (~/.config/herdr/config.toml), prefix ctrl+t
------------------------------------------------------------------------

rex.bind("ctrl+shift+h", "client.tab.previous")
rex.bind("ctrl+shift+l", "client.tab.next")
rex.bind("ctrl+shift+j", "client.tab.previous")
rex.bind("ctrl+shift+k", "client.tab.next")
rex.bind("ctrl+t>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+t>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+t>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+t>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+t>n", "session.new")
rex.bind("ctrl+t>shift+n", "new_space")
rex.bind("ctrl+t>r", "client.tab.rename")
rex.bind("ctrl+t>shift+r", "session.rename")
rex.bind("ctrl+t>shift+z", "client.mode.enter", { name = "resize" })
rex.bind("ctrl+t>shift+e", "client.config.reload")
rex.bind("ctrl+t>d", "pane.close")
rex.bind("ctrl+t>x", "client.tab.close")
rex.bind("ctrl+t>shift+x", "session.close")
-- Programs that use ctrl+t themselves still receive it.
rex.bind("ctrl+t>ctrl+t", "pane.send_key", { key = "ctrl+t" })

-- Herdr's resize mode (also zellij's resize mode, below)
rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })

------------------------------------------------------------------------
-- WezTerm (~/.config/wezterm/wezterm.lua); wins over Ghostty on
-- shift+cmd+h, shift+cmd+l and cmd+n by your decision
------------------------------------------------------------------------

rex.bind("cmd+n", "client.tab.new")
rex.bind("shift+cmd+h", "client.tab.previous")
rex.bind("shift+cmd+l", "client.tab.next")
rex.bind("cmd+j", "client.scroll.pages", { count = 1 })
rex.bind("shift+cmd+k", "client.scroll.lines", { count = -5 })
rex.bind("shift+cmd+j", "client.scroll.lines", { count = 5 })
rex.bind("shift+cmd+b", "client.tab.move", { direction = "backward" })
rex.bind("shift+cmd+f", "client.tab.move", { direction = "forward" })

------------------------------------------------------------------------
-- Tab navigation
-- Rex defaults (kept): shift+cmd+[ / shift+cmd+] = previous / next tab,
-- ctrl+tab / ctrl+shift+tab = next / previous tab.
-- cmd+1..8 jump to that tab (1-based); cmd+9 jumps to the last tab.
------------------------------------------------------------------------

for i = 1, 8 do
  rex.bind("cmd+" .. i, "client.tab.goto", { index = i })
end
rex.bind("cmd+9", "client.tab.goto", { index = -1 })

------------------------------------------------------------------------
-- iTerm2 (Default profile's Keyboard Map): single-byte hex codes
------------------------------------------------------------------------

rex.bind("ctrl+-", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+2", "pane.send_key", { key = "ctrl+space" })   -- 0x00
rex.bind("ctrl+3", "pane.send_key", { key = "esc" })          -- 0x1b
rex.bind("ctrl+4", "pane.send_key", { key = "ctrl+\\" })      -- 0x1c
rex.bind("ctrl+5", "pane.send_key", { key = "ctrl+]" })       -- 0x1d
rex.bind("ctrl+6", "pane.send_key", { key = "ctrl+shift+6" }) -- 0x1e
rex.bind("ctrl+7", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+8", "pane.send_key", { key = "backspace" })    -- 0x7f

------------------------------------------------------------------------
-- zellij (~/.config/zellij/config.kdl, clear-defaults=true)
-- Normal mode = no Rex mode. tab mode is not migrated: its entry key
-- ctrl+t went to Herdr by your decision.
------------------------------------------------------------------------

local zmodes = { "pane", "resize", "move", "scroll", "session", "tmux" }
for _, m in ipairs(zmodes) do
  if m ~= "resize" then -- declared above with Herdr's resize mode
    rex.mode(m, { exclusive = true })
  end
end

-- Bind key in normal mode (plain) and in every zellij mode not in `except`.
-- In normal mode `normal_action` is used; inside a mode `mode_action`.
local function shared(key, except, normal_action, normal_args, mode_action, mode_args)
  local skip = {}
  for _, m in ipairs(except or {}) do skip[m] = true end
  if not skip.normal then
    rex.bind(key, normal_action, normal_args)
  end
  for _, m in ipairs(zmodes) do
    if not skip[m] then
      rex.bind(m .. "/" .. key, mode_action or normal_action, mode_args or normal_args)
    end
  end
end

-- shared_except "locked"
shared("alt+left",  {}, "pane.focus", { direction = "left" })
shared("alt+down",  {}, "pane.focus", { direction = "down" })
shared("alt+up",    {}, "pane.focus", { direction = "up" })
shared("alt+right", {}, "pane.focus", { direction = "right" })
shared("alt+h",     {}, "pane.focus", { direction = "left" })
shared("alt+j",     {}, "pane.focus", { direction = "down" })
shared("alt+k",     {}, "pane.focus", { direction = "up" })
shared("alt+l",     {}, "pane.focus", { direction = "right" })
shared("alt+i",     {}, "client.tab.move", { direction = "backward" })
shared("alt+o",     {}, "client.tab.move", { direction = "forward" })
shared("alt+n",     {}, "pane.split", { direction = "auto" })
shared("ctrl+g",    {}, "client.mode.enter", { name = "locked" }, "switch_mode", { name = "locked" })

-- Mode entry keys (shared_except "locked" "<mode>")
shared("ctrl+h", { "move" },             "client.mode.enter", { name = "move" },    "switch_mode", { name = "move" })
shared("ctrl+o", { "session" },          "client.mode.enter", { name = "session" }, "switch_mode", { name = "session" })
shared("ctrl+b", { "scroll", "tmux" },   "client.mode.enter", { name = "tmux" },    "switch_mode", { name = "tmux" })
shared("ctrl+s", { "scroll" },           "client.mode.enter", { name = "scroll" },  "switch_mode", { name = "scroll" })
shared("ctrl+p", { "pane" },             "client.mode.enter", { name = "pane" },    "switch_mode", { name = "pane" })
shared("ctrl+n", { "resize" },           "client.mode.enter", { name = "resize" },  "switch_mode", { name = "resize" })

-- shared_except "normal" "locked" ...: enter and esc return to normal
-- (resize/enter and resize/escape are set above, from Herdr)
for _, m in ipairs({ "pane", "move", "scroll", "session", "tmux" }) do
  rex.bind(m .. "/enter", "client.mode.exit_all")
  rex.bind(m .. "/esc", "client.mode.exit_all")
end

-- locked: only ctrl+g leaves it
rex.bind("locked/ctrl+g", "client.mode.exit")

-- pane
rex.bind("pane/left",  "pane.focus", { direction = "left" })
rex.bind("pane/down",  "pane.focus", { direction = "down" })
rex.bind("pane/up",    "pane.focus", { direction = "up" })
rex.bind("pane/right", "pane.focus", { direction = "right" })
rex.bind("pane/h",     "pane.focus", { direction = "left" })
rex.bind("pane/j",     "pane.focus", { direction = "down" })
rex.bind("pane/k",     "pane.focus", { direction = "up" })
rex.bind("pane/l",     "pane.focus", { direction = "right" })
rex.bind("pane/c", "then_normal", { action = "pane.rename" })
rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("pane/f", "then_normal", { action = "pane.zoom" })
rex.bind("pane/n", "then_normal", { action = "pane.split", args = { direction = "auto" } })
rex.bind("pane/p", "pane.focus_next")
rex.bind("pane/ctrl+p", "client.mode.exit")
rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("pane/x", "then_normal", { action = "pane.close" })

-- resize (arrows come from Herdr above, identical)
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "right" })
rex.bind("resize/ctrl+n", "client.mode.exit")

-- move
rex.bind("move/left",  "pane.move", { direction = "left" })
rex.bind("move/down",  "pane.move", { direction = "down" })
rex.bind("move/up",    "pane.move", { direction = "up" })
rex.bind("move/right", "pane.move", { direction = "right" })
rex.bind("move/h",     "pane.move", { direction = "left" })
rex.bind("move/j",     "pane.move", { direction = "down" })
rex.bind("move/k",     "pane.move", { direction = "up" })
rex.bind("move/l",     "pane.move", { direction = "right" })
rex.bind("move/ctrl+h", "client.mode.exit")

-- scroll (shared_among "scroll" "search")
rex.bind("scroll/pagedown", "client.scroll.page_down")
rex.bind("scroll/pageup",   "client.scroll.page_up")
rex.bind("scroll/left",     "client.scroll.page_up")
rex.bind("scroll/down",     "client.scroll.lines", { count = 1 })
rex.bind("scroll/up",       "client.scroll.lines", { count = -1 })
rex.bind("scroll/right",    "client.scroll.page_down")
rex.bind("scroll/ctrl+b",   "client.scroll.page_up")
rex.bind("scroll/ctrl+c",   "then_normal", { action = "client.scroll.bottom" })
rex.bind("scroll/d",        "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/ctrl+f",   "client.scroll.page_down")
rex.bind("scroll/h",        "client.scroll.page_up")
rex.bind("scroll/j",        "client.scroll.lines", { count = 1 })
rex.bind("scroll/k",        "client.scroll.lines", { count = -1 })
rex.bind("scroll/l",        "client.scroll.page_down")
rex.bind("scroll/ctrl+s",   "client.mode.exit")
rex.bind("scroll/u",        "client.scroll.pages", { count = -0.5 })

-- session
rex.bind("session/ctrl+o", "client.mode.exit")

-- tmux
rex.bind("tmux/left",  "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("tmux/down",  "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("tmux/up",    "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("tmux/right", "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("tmux/h",     "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("tmux/j",     "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("tmux/k",     "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("tmux/l",     "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("tmux/shift+'", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("tmux/shift+5", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("tmux/,", "then_normal", { action = "client.tab.rename" })
rex.bind("tmux/[", "switch_mode", { name = "scroll" })
rex.bind("tmux/ctrl+b", "then_normal", { action = "pane.send_key", args = { key = "ctrl+b" } })
rex.bind("tmux/c", "then_normal", { action = "client.tab.new" })
rex.bind("tmux/n", "then_normal", { action = "client.tab.next" })
rex.bind("tmux/o", "pane.focus_next")
rex.bind("tmux/p", "then_normal", { action = "client.tab.previous" })
rex.bind("tmux/z", "then_normal", { action = "pane.zoom" })
rex.bind("tmux/x", "then_normal", { action = "pane.close" })
