local Util = require("which-key.util")

---@class wk.Node
---@field _children table<string, wk.Node>
local M = {}

---@param parent? wk.Node
---@param key? string
---@return wk.Node
function M.new(parent, key)
  local self = setmetatable({}, M)
  self.parent = parent
  self.key = key or ""
  self.path = {}
  self.global = true
  self._children = {}
  self.keys = (parent and parent.keys or "") .. self.key
  for _, p in ipairs(parent and parent.path or {}) do
    table.insert(self.path, p)
  end
  if key then
    table.insert(self.path, key)
  end
  return self
end

function M:has_nowait_ancestor()
  local node = self
  while node do
    if Util.nowait(node.keymap) then
      return true
    end
    node = node.parent
  end
  return false
end

function M:matches_scope(want_local, own)
  -- A leader is just a prefix. Its spelling cannot tell us the scope of a binding.
  local binding = self.keymap or self.mapping
  if binding then
    local is_local = (binding.buffer or 0) > 0
    if is_local == want_local then
      return true
    end
  end
  if own then
    return false
  end
  for _, child in pairs(self._children) do
    if child:matches_scope(want_local) then
      return true
    end
  end
  return false
end

function M:__index(k)
  -- A field read such as node.desc checks the WhichKey spec before falling
  -- back to Neovim's keymap. Use rawget here to avoid re-entering this lookup.
  if k == "mapping" or k == "keymap" then
    return
  end
  local v = rawget(M, k)
  if v ~= nil then
    return v
  end
  for _, m in ipairs({ "mapping", "keymap" }) do
    local mm = rawget(self, m)
    if mm then
      local value = mm[k]
      if value ~= nil then
        return value
      end
    end
  end
end

function M:__tostring()
  local info = { "Node(" .. self.keys .. ")" }
  if self:is_plugin() then
    info[#info + 1] = "Plugin(" .. self.plugin .. ")"
  end
  if self:is_proxy() then
    info[#info + 1] = "Proxy(" .. self.mapping.proxy .. ")"
  end
  return table.concat(info, " ")
end

---@param depth? number
function M:inspect(depth)
  local indent = ("  "):rep(depth or 0)
  local ret = { indent .. tostring(self) }
  for _, child in ipairs(self:children()) do
    table.insert(ret, child:inspect((depth or 0) + 1))
  end
  return table.concat(ret, "\n")
end

function M:count(snapshot)
  return vim.tbl_count(self:expand(snapshot))
end

function M:is_group()
  return self:can_expand() or self:count() > 0
end

function M:is_proxy()
  return self.mapping and self.mapping.proxy
end

function M:is_plugin()
  return self.plugin ~= nil
end

function M:can_expand()
  return self.plugin or (self.mapping and (self.mapping.proxy or self.mapping.expand))
end

---@param snapshot? wk.Snapshot
---@return wk.Node[]
function M:children(snapshot)
  return vim.tbl_values(self:expand(snapshot))
end

---@param snapshot? wk.Snapshot
---@return table<string, wk.Node>
function M:expand(snapshot)
  if not self:can_expand() then
    return self._children
  end
  return require("which-key.expand").resolve(self, snapshot or {})
end

function M:root()
  local node = self
  while node.parent do
    node = node.parent
  end
  return node
end

---@param path string[]|string
---@param opts? { create?: boolean, expand?: boolean, snapshot?: wk.Snapshot }
---@return wk.Node?
function M:find(path, opts)
  path = (type(path) == "string" and { path } or path) --[[@as string[] ]]
  opts = opts or {}
  local node = self
  for _, key in ipairs(path) do
    local child ---@type wk.Node?
    if opts.expand then
      child = node:expand(opts.snapshot)[key]
    else
      child = node._children[key]
    end
    if not child then
      if not opts.create then
        return
      end
      child = M.new(node, key)
      node._children[key] = child
    end
    node = child
  end
  return node
end

return M
