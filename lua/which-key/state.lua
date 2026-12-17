local Buf = require("which-key.buf")
local Config = require("which-key.config")
local Events = require("which-key.events")
local Triggers = require("which-key.triggers")
local Util = require("which-key.util")

local uv = vim.uv

local M = {}

---@class wk.State
---@field mode wk.Mode
---@field win number
---@field node wk.Node
---@field filter wk.Filter
---@field snapshot wk.Snapshot
---@field started number
---@field show boolean

---@type wk.State?
M.state = nil
local window_start, starts = 0, 0
M.redraw_timer = uv.new_timer()

function M.stop()
  Events.cancel_pending()
  if M.state == nil then
    return
  end
  Util.debug("state:stop")
  M.state = nil
  M.redraw_timer:stop()
  vim.schedule(function()
    if not M.state then
      require("which-key.view").hide()
    end
  end)
end

---@param state wk.State
---@param key? string
---@return wk.Node? node
function M.check(state, key)
  local View = require("which-key.view")
  local node = key == nil and state.node or (key and state.node:find(key, { expand = true, snapshot = state.snapshot }))

  local delta = uv.hrtime() / 1e6 - state.started
  local timedout = vim.o.timeout and delta > vim.o.timeoutlen

  if node then
    -- NOTE: a node can be both a keymap and a group
    -- when it's both, we honor timeoutlen and nowait to decide what to do
    local has_children = node:count(state.snapshot) > 0
    if not has_children and node:is_proxy() and not node.keymap then
      return
    end
    local is_nowait = node.keymap and (Util.nowait(node.keymap) or not timedout)
    local is_action = node.action ~= nil
    if has_children and not is_nowait and not is_action then
      Util.debug("continue", node.keys, tostring(state.mode), node.plugin)
      return node
    end
  elseif key == "<Esc>" then
    if state.mode:xo() then
      Util.exit() -- cancel and exit if in xo mode
    end
    return
  elseif key == "<BS>" then
    return state.node.parent or state.mode.tree.root
  elseif View.valid() and key == Config.keys.scroll_down then
    View.scroll(false)
    return state.node
  elseif View.valid() and key == Config.keys.scroll_up then
    View.scroll(true)
    return state.node
  end
  M.execute(state, key, node)
end

---@param state wk.State
---@param key? string
---@param node? wk.Node
---@return false|wk.Node?
function M.execute(state, key, node)
  -- Replayed keys must reach Neovim's original mapping without re-entering this trigger.
  Triggers.suspend(state.mode)

  if node and node.action then
    return node.action()
  end

  local keystr = node and node.keys or (state.node.keys .. (key or ""))
  if not state.mode:xo() then
    -- Replay the count and register with the command. In Visual or
    -- Operator-pending mode Neovim already holds that context.
    if vim.v.count > 0 and state.mode.mode ~= "i" and state.mode.mode ~= "c" then
      keystr = vim.v.count .. keystr
    end
    if vim.v.register ~= Util.reg() and state.mode.mode ~= "i" and state.mode.mode ~= "c" then
      keystr = '"' .. vim.v.register .. keystr
    end
  end
  Util.debug("feedkeys", tostring(state.mode), keystr)
  local feed = vim.keycode(keystr)
  vim.api.nvim_feedkeys(feed, "mit", false)
end

-- Interrupted reads and failed actions must not leave an operator waiting
-- for the user's next motion. A replacement window owns its own input.
local function cancel_command(state)
  if
    state
    and state.mode:xo()
    and vim.api.nvim_get_current_win() == state.win
    and vim.api.nvim_get_current_buf() == state.mode.buf.buf
    and Util.mapmode() == state.mode.mode
  then
    Util.exit()
  end
end

function M.getchar()
  return pcall(vim.fn.getcharstr)
end

---@param state wk.State
---@return wk.Node? node, boolean? exit
function M.step(state)
  M.redraw_timer:start(
    50,
    0,
    vim.schedule_wrap(function()
      vim.api.nvim__redraw({ cursor = true, valid = true, flush = true })
    end)
  )
  vim.schedule(function() end)
  Util.debug("getchar")
  local ok, char = M.getchar()
  if not ok and char ~= "Keyboard interrupt" then
    error(char, 0)
  end
  if M.state ~= state then
    return nil, true
  end
  if not ok then
    -- getcharstr consumes Ctrl-C before Neovim can cancel the command.
    cancel_command(state)
    Util.debug("nok", char)
    return nil, true
  end
  local key = vim.fn.keytrans(char)
  Util.debug("got", key)

  local node = M.check(state, key)
  if node == state.node then
    return M.step(state) -- same node, so try again (scrolling)
  end
  return node, key == "<Esc>"
end

---@param opts? wk.Filter
local function start(opts)
  Util.trace("State(start)", function()
    local mode = opts and opts.mode or Util.mapmode()
    local buf = opts and opts.buf or 0
    local keys = opts and opts.keys or ""
    return { "Mode(" .. mode .. ":" .. buf .. ") Node(" .. keys .. ")", opts }
  end)

  opts = vim.tbl_extend("force", {}, opts or {})
  local mode = Buf.get(vim.tbl_extend("force", opts, { update = true }))
  if not mode then
    Util.debug("no mode")
    Util.trace()
    return false
  end
  local snapshot = {}
  local node = mode.tree:find(opts.keys or {}, { expand = true, snapshot = snapshot })
  if not node then
    Util.debug("no node")
    Util.trace()
    return false
  end

  local mapmode = mode.mode
  -- A mapping can feed itself back after start() returns. Bound the burst
  -- from its first start so ordinary typing cannot keep extending the window.
  local now = uv.hrtime() / 1e6
  if now - window_start >= 500 then
    window_start, starts = now, 0
  end
  starts = starts + 1
  if starts > 50 then
    Util.error({
      "Recursion detected.",
      "Are you manually loading which-key in a keymap?",
      "Use `opts.triggers` instead.",
      "Please check the docs.",
    })
    Util.debug("recursion detected. Aborting")
    Util.trace()
    return false
  end

  local View = require("which-key.view")

  M.state = {
    mode = mode,
    win = vim.api.nvim_get_current_win(),
    node = node,
    filter = opts,
    snapshot = snapshot,
    started = uv.hrtime() / 1e6 - (opts.waited or 0),
    show = opts.defer ~= true,
  }

  local state = M.state
  -- A trigger can land directly on an action. Only groups need the input loop.
  if not M.check(state) then
    if M.state == state then
      M.stop()
    end
    Util.debug("executed")
    Util.trace()
    return true
  end

  local exit = false

  -- Reading a key can run scheduled callbacks. A stop during step() clears
  -- M.state, so check again before advancing to the next prefix.
  while M.state == state do
    mode = Buf.get(opts)
    if not mode or mode.mode ~= mapmode then
      break
    end
    if M.state.show then
      View.update(opts)
    end
    local child, _exit = M.step(M.state)
    if child and M.state == state then
      M.state.node = child
      M.state.show = true
    else
      exit = _exit or false
      break
    end
  end
  M.redraw_timer:stop()

  if M.state ~= state then
    Util.trace()
    return true
  end
  if opts.loop and not exit then
    -- NOTE: flush pending keys to prevent a trigger loop
    vim.api.nvim_feedkeys("", "x", false)
    vim.schedule(function()
      M.start(opts)
    end)
  else
    M.state = nil
    View.hide()
  end
  Util.trace()
  return true
end

-- User actions, expansion and rendering can all throw. Unwind the session
-- before propagating the original traceback to the invoking keymap.
function M.start(opts)
  -- Even a session that finishes immediately supersedes a scheduled mode trigger.
  Events.cancel_pending()
  local ok, result = xpcall(start, debug.traceback, opts)
  if not ok then
    cancel_command(M.state)
    M.stop()
    require("which-key.view").hide()
    Util.trace()
    error(result, 0)
  end
  return result
end

function M.update()
  if not M.state then
    return
  end
  local mode = Buf.get()
  if mode ~= M.state.mode or next(M.state.snapshot) then
    return
  end
  -- A buffer refresh replaces the tree and its nodes. Recover the active
  -- prefix by path before asking the view to redraw.
  local node = mode.tree:find(M.state.node.path)
  if not node then
    return
  end
  M.state.node = node
  require("which-key.view").update({ schedule = false })
end

---@param opts {delay?:number, mode:string, keys:string, plugin?:string, waited?: number}
function M.delay(opts)
  local delay = opts.delay or type(Config.delay) == "function" and Config.delay(opts) or Config.delay --[[@as number]]
  if opts.waited then
    delay = delay - opts.waited
  end
  return math.max(0, delay)
end

return M
