local Node = require("which-key.node")
local Util = require("which-key.util")

local M = {}

-- One snapshot per interaction. Counting, drawing and selecting must agree even
-- if a timer closes a buffer or a window while getcharstr() is waiting.
---@alias wk.Snapshot table<wk.Node, table<string, wk.Node>>

-- Health checks can follow static proxies without running user pickers. A
-- proxy pointing to one of its ancestors would include itself in the result.
---@param node wk.Node
function M.proxy_error(node)
  local seen = {}
  local root = node:root()
  while node and node:is_proxy() do
    if seen[node] then
      return "Circular proxy at " .. node.keys
    end
    seen[node] = true
    local target = root:find(Util.keys(node.mapping.proxy))
    local parent = node
    while parent do
      if parent == target then
        return "Circular proxy from " .. node.keys .. " to " .. node.mapping.proxy
      end
      parent = parent.parent
    end
    node = target
  end
end

local function generated(node, entries)
  local tree = require("which-key.tree").new()
  -- Build a detached branch with the original prefix. The cached static tree
  -- must never hold the closures returned by a picker.
  tree.root = Node.new(node)
  for _, mapping in ipairs(require("which-key.mappings").parse(node.mapping.expand())) do
    if type(mapping.rhs) == "string" then
      Util.error("expand mappings only support functions as rhs: " .. mapping.lhs)
    else
      mapping.buffer = mapping.buffer or node.mapping.buffer
      tree:add(mapping, true)
    end
  end
  tree:fix()
  tree:walk(function(child)
    if child.mapping then
      child.action = child.mapping.rhs
    end
  end)
  for key, child in pairs(tree.root._children) do
    child.parent = node
    entries[key] = child
  end
end

---@param node wk.Node
---@param snapshot wk.Snapshot
function M.resolve(node, snapshot)
  if snapshot[node] then
    return snapshot[node]
  end
  local entries = {}
  -- Install the entry before following a proxy through another dynamic prefix.
  snapshot[node] = entries
  if node.plugin then
    local plugin = assert(require("which-key.plugins").plugins[node.plugin], "plugin not found")
    for i, item in ipairs(plugin.expand()) do
      local key = Util.norm(item.key)
      local child = Node.new(node, key)
      child.order = i
      child.mapping = item
      entries[key] = child
    end
  end
  if node:is_proxy() then
    local err = M.proxy_error(node)
    if err then
      Util.warn(err, { once = true })
    else
      -- Retain the original path for replay at the proxy target.
      local target = node:root():find(Util.keys(node.mapping.proxy), { expand = true, snapshot = snapshot })
      if target then
        for key, child in pairs(target:expand(snapshot)) do
          entries[key] = child
        end
      end
    end
  end
  if node.mapping and node.mapping.expand then
    generated(node, entries)
  end
  -- Explicit mappings win over generated entries with the same key.
  for key, child in pairs(node._children) do
    entries[key] = child
  end
  return entries
end

return M
