local Config = require("which-key.config")
local Tree = require("which-key.tree")
local Triggers = require("which-key.triggers")
local Util = require("which-key.util")

---@class wk.Mode
---@field buf wk.Buffer
---@field mode string
---@field tree wk.Tree
---@field triggers wk.Node[]
local Mode = {}
Mode.__index = Mode

---@param node wk.Node
local function is_special(node)
  return (node:is_plugin() or node:is_proxy()) and not node.keymap
end

--- Checks if it's safe to add a trigger for the given node
---@param node wk.Node
---@param no_single? boolean
local function is_safe(node, no_single)
  if node.keymap or is_special(node) or not node:is_group() then
    return false
  end
  if no_single and #node.path == 1 then
    local key = node.path[1]
    -- only z or g are safe
    if key:match("^[a-z]$") and not key:match("^[gz]$") then
      return false
    end
    -- only Z is safe
    if key:match("^[A-Z]$") and not key:match("^[Z]$") then
      return false
    end
  end
  return true
end

function Mode:__tostring()
  return string.format("Mode(%s:%d)", self.mode, self.buf.buf)
end

---@param buf wk.Buffer
---@param mode string
function Mode.new(buf, mode)
  local self = setmetatable({}, Mode)
  self.buf = buf
  self.mode = mode
  self.tree = Tree.new()
  self.triggers = {}
  self:update()
  return self
end

function Mode:attach()
  self.triggers = {}

  -- NOTE: order is important for nowait to work!
  -- * first add plugin mappings
  -- * then add triggers
  self.tree:walk(function(node)
    if is_special(node) and not node:has_nowait_ancestor() then
      table.insert(self.triggers, node)
      return false
    end
  end)

  -- ModeChanged already starts the operator tree. After a motion count,
  -- a second Lua prefix map would finish the operator before its replayed
  -- keys arrive, making Neovim execute them in Normal mode.
  if self.mode ~= "o" and Config.triggers.modes[self.mode] then
    -- Returning false prunes the walk. Once a prefix can open WhichKey,
    -- the active session can read the remaining keys itself.
    self.tree:walk(function(node)
      if Util.nowait(node.keymap) then
        return false
      end
      if is_safe(node, true) then
        table.insert(self.triggers, node)
        return false
      end
    end)
  end

  -- Manual triggers
  for _, t in ipairs(Config.triggers.mappings) do
    if self:has(t) then
      local node = self.tree:find(t.lhs)
      if node and is_safe(node) and not node:has_nowait_ancestor() then
        table.insert(self.triggers, node)
      end
    end
  end

  Triggers.schedule(self)
end

function Mode:xo()
  return self.mode:find("[xo]") ~= nil
end

function Mode:clear()
  Triggers.detach(self)
  self.tree:clear()
end

---@param mode string
function Mode:is(mode)
  if mode == "v" then
    return self.mode == "x" or self.mode == "s"
  end
  return self.mode == mode
end

---@param mapping wk.Keymap
function Mode:has(mapping)
  return self:is(mapping.mode) and (not mapping.buffer or mapping.buffer == self.buf.buf)
end

function Mode:update()
  self.tree:clear()

  -- A tree node holds one active keymap. Adding buffer-local maps last mirrors Neovim's lookup order.
  local mappings = vim.api.nvim_get_keymap(self.mode)
  vim.list_extend(mappings, vim.api.nvim_buf_get_keymap(self.buf.buf, self.mode))
  ---@cast mappings wk.Keymap[]

  for _, mapping in ipairs(mappings) do
    if Triggers.owns(mapping) then
      -- ignore which-key triggers
    elseif Util.is_nop(mapping.rhs) then
      self.tree:add(mapping, true)
    elseif mapping.lhs:sub(1, 6) ~= "<Plug>" and mapping.lhs:sub(1, 5) ~= "<SNR>" then
      self.tree:add(mapping)
    end
  end

  -- Overlay WhichKey descriptions and groups on the same nodes as their Neovim keymaps.
  -- Local descriptions have the same precedence as local keymaps.
  for _, list in ipairs({ Config.mappings, Config.local_mappings[self.buf.buf] }) do
    for _, m in ipairs(list) do
      if self:has(m) then
        self.tree:add(m, true)
      end
    end
  end

  self.tree:fix()
  self:attach()
  vim.schedule(function()
    require("which-key.state").update()
  end)
end

---@class wk.Buffer
---@field buf number
---@field modes table<string, wk.Mode>
local Buf = {}
Buf.__index = Buf

---@param buf? number
local function resolve_buf(buf)
  -- Neovim's 0 follows the current buffer. Cache entries need its concrete handle.
  return (not buf or buf == 0) and vim.api.nvim_get_current_buf() or buf
end

---@param buf? number
function Buf.new(buf)
  local self = setmetatable({}, Buf)
  self.buf = resolve_buf(buf)
  self.modes = {}
  return self
end

---@param opts? wk.Filter
function Buf:clear(opts)
  opts = opts or {}
  assert(not opts.buf or resolve_buf(opts.buf) == self.buf, "buffer mismatch")
  ---@type string[]
  local modes = opts.mode and { opts.mode } or vim.tbl_keys(self.modes)
  for _, m in ipairs(modes) do
    local mode = self.modes[m]
    if mode then
      mode:clear()
      self.modes[m] = nil
    end
  end
end

function Buf:valid()
  return vim.api.nvim_buf_is_valid(self.buf)
end

---@param opts? wk.Filter
---@return wk.Mode?
function Buf:get(opts)
  if not self:valid() then
    return
  end
  opts = opts or {}
  local mode = opts.mode or Util.mapmode()
  local ret = self.modes[mode]
  if not ret then
    self.modes[mode] = Mode.new(self, mode)
    Util.debug("new " .. tostring(self.modes[mode]))
    return self.modes[mode]
  elseif opts.update then
    Util.debug("update " .. tostring(ret))
    ret:update()
  end
  return ret
end

local M = {}
M.Buf = Buf
M.bufs = {} ---@type table<number,wk.Buffer>

function M.disabled(buf)
  return vim.tbl_contains(Config.disable.ft, vim.bo[buf].filetype)
    or vim.tbl_contains(Config.disable.bt, vim.bo[buf].buftype)
end

---@param opts? wk.Filter
function M.get(opts)
  opts = opts or {}
  local buf = resolve_buf(opts.buf)

  if not vim.api.nvim_buf_is_valid(buf) then
    M.evict(buf)
    return
  end

  if M.disabled(buf) then
    if M.bufs[buf] then
      M.clear({ buf = buf })
    end
    return
  end

  if not M.bufs[buf] then
    -- BufWipeout normally evicts stale entries. Sweep on a miss to catch wipes with autocmds disabled.
    M.cleanup()
    M.bufs[buf] = Buf.new(buf)
  end
  return M.bufs[buf]:get(opts)
end

-- An add() batch can affect global modes, local modes, or both. Leave unrelated
-- trees and their installed triggers intact, even in other modes of the same buffer.
---@param affected table<number,table<string,boolean>>
function M.invalidate(affected)
  local function matches(modes, mode)
    return modes and (modes[mode] or (modes.v and (mode == "x" or mode == "s")))
  end
  for buf, entry in pairs(M.bufs) do
    for mode in pairs(entry.modes) do
      if matches(affected[0], mode) or matches(affected[buf], mode) then
        entry:clear({ mode = mode })
        if buf == vim.api.nvim_get_current_buf() and mode == Util.mapmode() then
          -- Rebuild after the current batch of registrations has settled.
          vim.schedule(M.get)
        end
      end
    end
  end
end

function M.evict(buf)
  M.bufs[buf] = nil
  Config.local_mappings[buf] = nil
end

function M.cleanup()
  for buf in pairs(Config.local_mappings) do
    if not vim.api.nvim_buf_is_valid(buf) then
      M.evict(buf)
    end
  end
  for buf, _ in pairs(M.bufs) do
    if not vim.api.nvim_buf_is_valid(buf) then
      M.evict(buf)
    end
  end
end

---@param opts? wk.Filter
function M.clear(opts)
  opts = opts or {}
  if not opts.buf then
    M.cleanup()
  elseif not vim.api.nvim_buf_is_valid(opts.buf) then
    M.evict(opts.buf)
    return
  end
  ---@type number[]
  local bufs = opts.buf and { resolve_buf(opts.buf) } or vim.tbl_keys(M.bufs)
  for _, b in ipairs(bufs) do
    if M.bufs[b] then
      M.bufs[b]:clear(opts)
    end
  end
end

return M
