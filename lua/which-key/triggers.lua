local Util = require("which-key.util")

---@class wk.Trigger
---@field buf number
---@field mode string
---@field keys string
---@field plugin? string
---@field callback? fun()

local M = {}
M._triggers = {} ---@type table<string, wk.Trigger>
M.suspended = {} ---@type table<wk.Mode, boolean>

M.timer = vim.uv.new_timer()

-- A description is user-editable. Use the installed callback as proof of ownership.
local callbacks = setmetatable({}, { __mode = "k" })

function M.owns(mapping)
  return callbacks[mapping.callback] == true
end

local function lookup(trigger)
  if not vim.api.nvim_buf_is_valid(trigger.buf) then
    return
  end
  local ok, km = pcall(vim.api.nvim_buf_call, trigger.buf, function()
    return vim.fn.maparg(trigger.keys, trigger.mode, false, true)
  end)
  if ok then
    return km
  end
  -- A buffer under textlock may be inaccessible. Leave its mapping untouched.
  Util.debug("Trigger lookup failed", km)
end

---@param trigger wk.Trigger
function M.add(trigger)
  local km = lookup(trigger)
  if not km or (next(km) and (km.buffer ~= 0 or not Util.is_nop(km.rhs))) then
    return
  end
  trigger.callback = function()
    require("which-key.state").start({ keys = trigger.keys })
  end
  vim.keymap.set(trigger.mode, trigger.keys, trigger.callback, {
    buf = trigger.buf,
    nowait = true,
    desc = "which-key-trigger" .. (trigger.plugin and " " .. trigger.plugin or ""),
  })
  callbacks[trigger.callback] = true
  M._triggers[M.id(trigger)] = trigger
  return true
end

---@param trigger wk.Trigger
function M.del(trigger)
  local id = M.id(trigger)
  local installed = M._triggers[id]
  if not installed then
    return
  end
  local km = lookup(installed)
  if not km and vim.api.nvim_buf_is_valid(installed.buf) then
    return
  end
  if km and km.callback == installed.callback then
    vim.keymap.del(installed.mode, installed.keys, { buf = installed.buf })
  end
  callbacks[installed.callback] = nil
  M._triggers[id] = nil
end

---@param trigger wk.Trigger
function M.id(trigger)
  return trigger.buf .. ":" .. trigger.mode .. ":" .. trigger.keys
end

---@param trigger wk.Trigger
function M.has(trigger)
  local id = M.id(trigger)
  local installed = M._triggers[id]
  if not installed then
    return false
  end
  local current = lookup(installed)
  if current and current.callback ~= installed.callback then
    -- The prefix was removed or replaced outside WhichKey since the last refresh.
    callbacks[installed.callback] = nil
    M._triggers[id] = nil
    return false
  end
  return true
end

--- Reconcile the installed buffer-local keymaps with one mode's desired
--- prefixes. Passing an empty list removes the triggers owned by that mode.
---@param mode wk.Mode
---@param triggers? wk.Trigger[]
function M.update(mode, triggers)
  M.cleanup()
  if not mode.buf:valid() then
    for _, trigger in pairs(M._triggers) do
      if trigger.buf == mode.buf.buf then
        M.del(trigger)
      end
    end
    return
  end
  local adds = {} ---@type string[]
  local dels = {} ---@type string[]
  local keep = {} ---@type table<string, boolean>
  for _, node in ipairs(triggers or mode.triggers) do
    ---@type wk.Trigger
    local trigger = {
      buf = mode.buf.buf,
      mode = mode.mode,
      keys = node.keys,
      plugin = node.plugin,
    }
    local id = M.id(trigger)
    keep[id] = true
    if not M.has(trigger) and M.add(trigger) then
      adds[#adds + 1] = trigger.keys
    end
  end
  for id, trigger in pairs(M._triggers) do
    if trigger.buf == mode.buf.buf and trigger.mode == mode.mode and not keep[id] then
      M.del(trigger)
      dels[#dels + 1] = trigger.keys
    end
  end
  if #adds > 0 then
    Util.debug("Trigger(add) " .. tostring(mode) .. " " .. table.concat(adds, " "))
  end
  if #dels > 0 then
    Util.debug("Trigger(del) " .. tostring(mode) .. " " .. table.concat(dels, " "))
  end
end

---@param mode wk.Mode
function M.attach(mode)
  if M.suspended[mode] or not mode.buf:valid() or require("which-key.buf").disabled(mode.buf.buf) then
    return
  end
  M.update(mode)
end

---@param mode wk.Mode
function M.detach(mode)
  M.suspended[mode] = nil
  M.update(mode, {})
end

---@param mode? wk.Mode
function M.schedule(mode)
  -- A single timer drains all pending modes. Macro recording or playback
  -- postpones the whole batch so triggers cannot intercept macro input.
  if mode then
    M.suspended[mode] = true
  end
  M.timer:start(
    0,
    0,
    vim.schedule_wrap(function()
      if Util.in_macro() then
        return vim.defer_fn(M.schedule, 100)
      end
      for m, _ in pairs(M.suspended) do
        M.suspended[m] = nil
        M.attach(m)
      end
    end)
  )
end

function M.cleanup()
  for _, trigger in pairs(M._triggers) do
    if not vim.api.nvim_buf_is_valid(trigger.buf) then
      M.del(trigger)
    end
  end
end

---@param mode wk.Mode
function M.suspend(mode)
  Util.debug("suspend", tostring(mode))
  M.detach(mode)
  M.suspended[mode] = true
  M.schedule()
end

return M
