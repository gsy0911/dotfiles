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
-- Asks for a directory (ghq), a worktree (worktrunk) and a session name.
-- Every question is skipped when its argument is given:
--   rex do new_space dir=~/src/app branch=feature/x name=app
--   (branch= with no value uses the directory as it is)

-- The Rex server may not have Homebrew on its PATH.
local TOOL_PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

-- Run a command; returns its trimmed stdout, or nil and an error message.
local function run(argv, timeout)
  local r, err = rex.exec(argv, { env = { PATH = TOOL_PATH }, timeout = timeout or 10 })
  if r == nil then return nil, err end
  if r.timed_out then return nil, argv[1] .. ": timed out" end
  if not r.ok then return nil, r.stderr ~= "" and r.stderr or (argv[1] .. " failed") end
  return (r.stdout:gsub("%s+$", ""))
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function basename(path) return path:match("([^/]+)/*$") or path end

-- A prompt without an answer: cancelling ends quietly, anything else is an error.
local function no_answer(why, detail)
  if why ~= "cancelled" then error("new_space: " .. (detail or why or "no answer"), 0) end
end

-- The focused terminal's directory, then the ghq repositories. Linked worktrees
-- (.git is a file there) are left out: the next question lists them.
local function directory_items(cwd)
  local items = {}
  if cwd then
    items[1] = { id = cwd, title = basename(cwd), subtitle = cwd, icon = "terminal", detail = "current" }
  end
  for path in (run({ "ghq", "list", "--full-path" }) or ""):gmatch("[^\n]+") do
    local head = path ~= cwd and io.open(path .. "/.git/HEAD", "r")
    if head then
      head:close()
      items[#items + 1] = { id = path, title = basename(path), subtitle = path, icon = "folder" }
    end
  end
  return items
end

-- The repository's worktrees, main one first; nil outside a git repository.
local function list_worktrees(dir)
  local out = run({ "git", "-C", dir, "worktree", "list", "--porcelain" })
  if not out then return nil end
  local list = {}
  for line in out:gmatch("[^\n]+") do
    local path = line:match("^worktree (.+)$")
    local last = list[#list]
    if path then
      list[#list + 1] = { path = path }
    elseif line:match("^branch ") then
      last.branch = line:match("^branch refs/heads/(.+)$")
    elseif line == "bare" or line:match("^prunable") then
      last.unusable = true
    end
  end
  return list
end

-- Switch to the branch's worktree with worktrunk, creating what is missing.
local function open_worktree(dir, branch)
  local argv = { "wt", "-C", dir, "switch", "--no-cd", "--format", "json" }
  -- for-each-ref also lists what is below a name: review/x for review.
  local refs = run({ "git", "-C", dir, "for-each-ref", "--format=%(refname)",
    "refs/heads/" .. branch, "refs/remotes/*/" .. branch })
  local exists = refs == nil or branch:match("^pr:%d+$") ~= nil
  for ref in (refs or ""):gmatch("[^\n]+") do
    local below = "refs/heads/" .. branch .. "/"
    if ref:sub(1, #below) == below then
      error(("cannot create branch %s: git does not allow it next to %s"):format(branch, ref:sub(12)), 0)
    end
    if ref == "refs/heads/" .. branch or ref:match("^refs/remotes/[^/]+/(.+)$") == branch then exists = true end
  end
  if not exists then argv[#argv + 1] = "--create" end
  argv[#argv + 1] = branch
  local out, err = run(argv, 25) -- an action has 30 seconds in total
  if not out then error(err, 0) end
  local path = rex.json.decode(out).path
  if not path then error("wt did not report the worktree's path", 0) end
  return path
end

rex.action{
  name  = "new_space",
  title = "New Session from Template (agent / shell)",
  args  = { dir = "string?", branch = "string?", name = "string?" },
  run   = function(ctx, args)
    -- 1. Directory
    local dir = args.dir
    if not dir then
      local cwd
      if ctx.block_id then
        local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
        cwd = p and p.foreground and p.foreground.cwd
      end
      local why, detail
      dir, why, detail = rex.ui.pick{
        title       = "New session: directory",
        placeholder = "Filter repositories, or type a path",
        items       = directory_items(cwd),
        allow_other = true,
      }
      if dir == nil then return no_answer(why, detail) end
      if type(dir) == "table" then dir = trim(dir.text) end
    end
    dir = dir:gsub("^~", function() return os.getenv("HOME") end)
    -- Rex would silently fall back to the home directory.
    if not run({ "test", "-d", dir }) then error("no such directory: " .. dir, 0) end

    -- 2. Worktree
    local branch = args.branch
    local worktrees = list_worktrees(dir)
    if worktrees and not branch then
      local items = { { id = dir, title = "Use this directory", subtitle = dir, icon = "folder" } }
      for _, w in ipairs(worktrees) do
        if w.path ~= dir and not w.unusable then
          items[#items + 1] = { id = w.path, title = w.branch or "(detached)", subtitle = w.path, icon = "branch" }
        end
      end
      items[#items + 1] = { id = "new", title = "New worktree…", icon = "plus" }

      local choice, why, detail = rex.ui.pick{
        title = "New session: worktree", placeholder = "Filter worktrees", items = items,
      }
      if choice == nil then return no_answer(why, detail) end
      if choice == "new" then
        branch, why, detail = rex.ui.input{
          title = "New worktree: branch", placeholder = "feature/… (new or existing), or pr:123",
        }
        if branch == nil then return no_answer(why, detail) end
        if trim(branch) == "" then error("no branch name given", 0) end
      else
        dir = choice
      end
    end
    branch = trim(branch or "")
    if branch:match("^%-") then error("invalid branch name: " .. branch, 0) end
    if branch ~= "" and not worktrees then error("not a git repository: " .. dir, 0) end

    -- 3. Name, suggested from the directory
    local name = args.name
    if not name then
      local suggestion = basename(dir)
      if branch ~= "" then
        suggestion = basename(worktrees[1].path) .. "-wt-" .. branch:gsub("[/\\:]", "-")
      end
      local why, detail
      name, why, detail = rex.ui.input{ title = "New session: name", value = suggestion }
      if name == nil then return no_answer(why, detail) end
    end
    name = trim(name)

    -- Everything is answered: only now create the worktree and the session.
    if branch ~= "" then dir = open_worktree(dir, branch) end

    local function shell()
      return rex.layout.block{
        flavor  = "com.superlogical.terminal.shell",
        options = { cwd = dir },
      }
    end
    local windows = {
      -- Two panes side by side; the left one has focus.
      { window_label = "agent", layout = rex.layout.horizontal(0.5, shell(), shell()) },
      { window_label = "shell", layout = shell() },
    }

    local s, err = rex.call("session.create", {
      label           = name ~= "" and name or nil,
      initial_windows = windows,
    })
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
rex.bind("ctrl+shift+k", "client.tab.previous")
rex.bind("ctrl+shift+j", "client.tab.next")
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
