local Buf = require("which-key.buf")
local Config = require("which-key.config")
local Icons = require("which-key.icons")
local State = require("which-key.state")
local Util = require("which-key.util")

local M = {}

-- Neovim 0.13 spells typed | and \ as <Bar> and <Bslash> in keytrans().
-- Keep those tokens for tree lookup and use the glyphs as display fallbacks.
local literal_labels = { lt = "<", Bar = "|", Bslash = "\\" }

---@param lhs string
function M.format(lhs)
  local keys = Util.keys(lhs)
  local ret = vim.tbl_map(function(key)
    local inner = key:match("^<(.*)>$")
    if not inner then
      return key
    end
    if inner == "NL" then
      inner = "C-J"
    end
    local parts = vim.split(inner, "-", { plain = true })
    for i, part in ipairs(parts) do
      if i == 1 or i ~= #parts or not part:match("^%w$") then
        parts[i] = Config.icons.keys[part] or literal_labels[part] or part
      end
    end
    return table.concat(parts, "")
  end, keys)
  return table.concat(ret, "")
end

---@param field string
---@param value string
---@return string
function M.replace(field, value)
  for _, repl in ipairs(Config.replace[field]) do
    value = type(repl) == "function" and (repl(value) or value) or value:gsub(repl[1], repl[2])
  end
  return value
end

---@param node wk.Node
function M.icon(node, desc)
  -- plugin items should not get icons
  if node.parent and node.parent.plugin then
    return
  end
  local explicit = node.mapping and node.mapping.icon
  if explicit then
    return Icons.get(explicit)
  end
  local icon, icon_hl = Icons.get({ keymap = node.keymap, desc = desc })
  if icon then
    return icon, icon_hl
  end
  if node.parent then
    return M.icon(node.parent, node.parent.desc)
  end
end

---@param node wk.Node
---@param opts? {default?: "count"|"path", parent?: wk.Node, group?: boolean}
function M.item(node, opts)
  opts = opts or {}
  opts.default = opts.default or "count"
  local child_count = (node:can_expand() or opts.group == false) and 0 or node:count()
  local desc = node.desc
  local icon, icon_hl = M.icon(node, desc)
  if not desc and node.keymap and node.keymap.rhs ~= "" and type(node.keymap.rhs) == "string" then
    desc = node.keymap.rhs --[[@as string]]
  end
  if not desc and opts.default == "count" and child_count > 0 then
    desc = child_count .. " keymap" .. (child_count > 1 and "s" or "")
  end
  if not desc and opts.default == "path" then
    desc = node.keys
  end
  desc = M.replace("desc", desc or "")

  local raw_key = node.key
  if opts.parent and opts.parent ~= node and node.keys:find(opts.parent.keys, 1, true) == 1 then
    raw_key = node.keys:sub(opts.parent.keys:len() + 1)
  end

  local group = opts.group ~= false and node:is_group()
  ---@type wk.Item
  return setmetatable({
    node = node,
    icon = icon or "",
    icon_hl = icon_hl,
    key = M.replace("key", raw_key),
    raw_key = raw_key,
    desc = group and Config.icons.group .. desc or desc,
    group = group,
  }, { __index = node })
end

---@param node wk.Node
---@param opts? {title?: boolean}
function M.trail(node, opts)
  opts = opts or {}

  ---@param group? string
  local function hl(group)
    return opts.title and "WhichKeyTitle" or (group and ("WhichKey" .. group) or "WhichKeyGroup")
  end

  local trail = {} ---@type string[][]
  local did_op = false
  while node do
    local label = node.desc
    local desc = label and (Config.icons.group .. M.replace("desc", label))
      or node.key and M.replace("key", node.key)
      or ""
    node = node.parent
    if desc ~= "" then
      if node and #trail > 0 then
        table.insert(trail, 1, { " " .. Config.icons.breadcrumb .. " ", hl("Separator") })
      end
      table.insert(trail, 1, { desc, hl() })
    end
    local m = State.state.mode.mode
    if not did_op and not node and (m == "x" or m == "o") then
      -- The initiating operator lives in the Normal-mode tree. Include its
      -- label when the breadcrumb reaches the root of the current mode.
      did_op = true
      local mode = Buf.get({ buf = State.state.mode.buf.buf, mode = "n" })
      if mode then
        node = mode.tree:find(m == "x" and "v" or vim.v.operator)
      end
    end
  end
  if #trail > 0 then
    table.insert(trail, 1, { " ", hl() })
    table.insert(trail, { " ", hl() })
    return trail
  end
end

return M
