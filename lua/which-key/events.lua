local Buf = require("which-key.buf")
local Config = require("which-key.config")
local Triggers = require("which-key.triggers")
local Util = require("which-key.util")
local uv = vim.uv
local M = {}

---@return boolean safe, string? reason
function M.safe(mode_change)
  local old, _new = unpack(vim.split(mode_change, ":", { plain = true }))
  if old == "c" then
    return false, "command-mode"
  elseif Util.in_macro() then
    return false, "macro"
  elseif mode_change:lower() == "v:v" then
    return false, "visual-block"
  end
  local ok, pending = pcall(vim.fn.getcharstr, 1)
  if not ok then
    if pending == "Keyboard interrupt" then
      return false, "interrupt"
    end
    error(pending, 0)
  end
  if pending ~= "" then
    return false, "pending input"
  end
  return true
end

-- The callback owns its timer. Tests can advance it without waiting five seconds.
function M.focus_handler(State, hide)
  return function(ev)
    if ev.event == "FocusGained" then
      hide:stop()
    elseif State.state then
      -- A new session can open during the grace period. Escape belongs only to this one.
      local state = State.state
      hide:start(5000, 0, function()
        if State.state == state then
          vim.api.nvim_input("<esc>")
        end
      end)
    end
  end
end

local ctrl_c = vim.keycode("<C-c>")
local input_ns = vim.api.nvim_create_namespace("which-key.pending")
local pending

-- A key can already have been consumed by the time getcharstr(1) runs,
-- even when the mode is unchanged (for example, a Visual motion).
function M.cancel_pending()
  if pending then
    pending = nil
    vim.on_key(nil, input_ns)
  end
end

function M.setup(State)
  local group = vim.api.nvim_create_augroup("wk", { clear = true })

  vim.api.nvim_create_autocmd("RecordingEnter", {
    group = group,
    callback = function(ev)
      Buf.clear({ buf = ev.buf })
      State.stop()
    end,
  })

  vim.api.nvim_create_autocmd({ "FocusLost", "FocusGained" }, {
    group = group,
    callback = M.focus_handler(State, uv.new_timer()),
  })

  local cooldown = Util.cooldown()
  local function owns_input(ev, win)
    return vim.api.nvim_get_current_win() == win
      and vim.api.nvim_get_current_buf() == ev.buf
      and vim.api.nvim_get_mode().mode == ev.match:match(":(.*)$")
  end

  local function safe(mode, ev)
    local win, state = vim.api.nvim_get_current_win(), State.state
    local ok, reason = M.safe(ev.match)
    Util.debug(ok and "Safe(true)" or ("Unsafe(" .. reason .. ")"))
    if not ok then
      -- Even a nonblocking peek can consume Ctrl-C. Only cancel the command
      -- that owned the read, never a replacement window or session.
      if reason == "interrupt" then
        if State.state ~= state or not owns_input(ev, win) then
          return false
        end
        if mode and mode:xo() then
          Util.exit()
        end
      end
      if mode then
        Triggers.suspend(mode)
      end
      -- Wait until recording or pending input has finished.
      cooldown(true)
      State.stop()
    end
    return ok
  end

  local function schedule_start(ev, mode)
    local win = vim.api.nvim_get_current_win()
    local raw = ev.match:match(":(.*)$")
    if raw ~= vim.api.nvim_get_mode().mode then
      return
    end
    local function take_request()
      if pending ~= ev then
        return false
      end
      M.cancel_pending()
      return not State.state and owns_input(ev, win)
    end

    local interrupted = false
    pending = ev
    vim.on_key(function(key)
      -- Neovim can consume Ctrl-C before the scheduled peek and still be
      -- waiting for a motion. Check ownership once the key has been handled.
      if key == ctrl_c then
        interrupted = true
      else
        M.cancel_pending()
      end
    end, input_ns)

    -- Preserve the original defer context, even if a later handler changes modes.
    local ok, defer = pcall(Config.defer, {
      operator = mode.mode == "o" and vim.v.operator or nil,
      mode = Util.keys(raw)[1],
    })
    if not ok then
      if take_request() then
        Util.exit()
      end
      return Util.error(defer)
    end

    -- getcharstr blocks the rest of ModeChanged. Let the other handlers
    -- finish, then check that this transition still owns the input.
    vim.schedule(function()
      if not take_request() then
        return
      end
      if interrupted then
        return Util.exit()
      end
      if cooldown() or not Config.triggers.modes[mode.mode] then
        return
      end
      local current = Buf.get()
      if current and safe(current, ev) then
        -- An uncaught scheduled error flushes the keys that cancel a failed operator.
        local success, err = pcall(State.start, { defer = defer })
        if not success then
          Util.error(err)
        end
      end
    end)
  end

  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    callback = function(ev)
      M.cancel_pending()
      Util.trace("ModeChanged(" .. ev.match .. ")")
      local mode = Buf.get()

      if cooldown() then
        Util.debug("cooldown")
      elseif safe(mode, ev) then
        if mode and mode:xo() then
          if Config.triggers.modes[mode.mode] and not State.state then
            schedule_start(ev, mode)
          end
        elseif not ev.match:find("c") then
          State.stop()
        end
      end
      Util.trace()
    end,
  })

  vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach", "BufReadPost", "BufNew", "RecordingLeave" }, {
    group = group,
    callback = function(ev)
      Buf.clear({ buf = ev.buf })
      if ev.buf == vim.api.nvim_get_current_buf() then
        local mode = Util.mapmode()
        vim.schedule(function()
          -- A temporary window context can be active when this callback runs.
          if vim.api.nvim_buf_is_loaded(ev.buf) then
            Buf.get({ buf = ev.buf, mode = mode })
          end
        end)
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(ev)
      if Buf.bufs[ev.buf] or Config.local_mappings[ev.buf] then
        -- A rename also fires BufWipeout, but the same buffer survives.
        vim.schedule(function()
          if not vim.api.nvim_buf_is_valid(ev.buf) then
            Buf.evict(ev.buf)
            Triggers.cleanup()
          end
        end)
      end
    end,
  })

  local current_buf = vim.api.nvim_get_current_buf()
  local function options_changed(ev)
    if not vim.api.nvim_buf_is_valid(ev.buf) then
      return
    end
    if Buf.disabled(ev.buf) then
      Buf.clear({ buf = ev.buf })
      if State.state and State.state.mode.buf.buf == ev.buf then
        State.stop()
      end
    elseif ev.buf == vim.api.nvim_get_current_buf() then
      vim.schedule(Buf.get)
    end
  end
  vim.api.nvim_create_autocmd("FileType", { group = group, callback = options_changed })
  vim.api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = { "filetype", "buftype" },
    callback = options_changed,
  })
  vim.api.nvim_create_autocmd({ "BufEnter" }, {
    group = group,
    callback = function(ev)
      -- An unfocused float can emit BufEnter without gaining focus. Read
      -- the foreground buffer once Neovim has restored the window context.
      vim.schedule(function()
        current_buf = vim.api.nvim_get_current_buf()
      end)
      Util.trace(ev.event .. "(" .. ev.buf .. ")")
      Buf.get()
      Util.trace()
    end,
  })

  -- :normal inside an autocmd can skip ModeChanged. Poll only for missing modes.
  local timer = uv.new_timer()
  -- Autocommands handle normal changes. Poll more slowly as a fallback for missed events.
  timer:start(0, 250, function()
    local mode = Util.mapmode()
    -- check if the mode exists for the current buffer
    if Buf.bufs[current_buf] and Buf.bufs[current_buf].modes[mode] then
      return
    end
    vim.schedule(Buf.get)
  end)
end

return M
