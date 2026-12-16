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
  local pending = vim.fn.getcharstr(1)
  if pending ~= "" then
    return false, "pending " .. ("%q"):format(vim.fn.strtrans(pending))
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

function M.setup(State)
  local group = vim.api.nvim_create_augroup("wk", { clear = true })

  if Config.debug then
    vim.on_key(function(_raw, key)
      if key and #key > 0 then
        key = vim.fn.keytrans(key)
        if not key:find("ScrollWheel") and not key:find("Mouse") then
          Util.debug("on_key", key)
        end
      end
    end)
  end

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

  local function defer()
    local mode = vim.api.nvim_get_mode().mode
    local mode_keys = Util.keys(mode)
    local ctx = {
      operator = mode:find("o") and vim.v.operator or nil,
      mode = mode_keys[1],
    }
    return Config.defer(ctx)
  end

  local cooldown = Util.cooldown()
  local function safe(mode, match)
    local ok, reason = M.safe(match)
    Util.debug(ok and "Safe(true)" or ("Unsafe(" .. reason .. ")"))
    if not ok then
      if mode then
        Triggers.suspend(mode)
      end
      -- Wait until recording or pending input has finished.
      cooldown(true)
      State.stop()
    end
    return ok
  end

  local pending
  local function schedule_start(ev, mode)
    local win = vim.api.nvim_get_current_win()
    local opts = { defer = defer() }
    pending = ev
    -- getcharstr blocks the rest of ModeChanged. Let the other handlers
    -- finish, then check that the same transition still owns the input.
    vim.schedule(function()
      if pending ~= ev then
        return
      end
      pending = nil
      if
        State.state
        or cooldown()
        or vim.api.nvim_get_current_win() ~= win
        or vim.api.nvim_get_current_buf() ~= ev.buf
      then
        return
      end
      local current = Buf.get()
      if current and current.mode == mode.mode and Config.triggers.modes[current.mode] and safe(current, ev.match) then
        State.start(opts)
      end
    end)
  end

  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    callback = function(ev)
      pending = nil
      Util.trace("ModeChanged(" .. ev.match .. ")")
      local mode = Buf.get()

      if cooldown() then
        Util.debug("cooldown")
      elseif safe(mode, ev.match) then
        if mode and Util.xo() then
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
        vim.schedule(Buf.get)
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
      current_buf = ev.buf ---@type number
      Util.trace(ev.event .. "(" .. ev.buf .. ")")
      Buf.get()
      Util.trace()
    end,
  })

  -- HACK: ModeChanged does not always trigger, so we need to manually
  -- check for mode changes. This seems to be due to the usage of `:norm` in autocmds.
  -- See https://github.com/folke/which-key.nvim/issues/787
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
