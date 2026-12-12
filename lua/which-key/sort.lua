local Config = require("which-key.config")

local M = {}

---@alias wk.Sorter fun(node:wk.Item): (string|number)

---@type table<string, wk.Sorter>
M.fields = {
  order = function(item)
    return item.order and item.order or 1000
  end,
  ["local"] = function(item)
    return item.keymap and item.keymap.buffer ~= 0 and 0 or 1000
  end,
  manual = function(item)
    return item.mapping and item.mapping.idx or 10000
  end,
  desc = function(item)
    return item.desc or "~"
  end,
  group = function(item)
    return item.group and 1 or 0
  end,
  alphanum = function(item)
    return item.key:find("^%w+$") and 0 or 1
  end,
  mod = function(item)
    return item.raw_key:find("^<.*>$") and 1 or 0
  end,
  case = function(item)
    return item.key:lower() == item.key and 0 or 1
  end,
  natural = function(item)
    local ret = item.key:gsub("%d+", function(d)
      return ("%09d"):format(tonumber(d))
    end)
    return ret:lower()
  end,
}

---@param nodes wk.Item[]
---@param fields? (string|wk.Sorter)[]
function M.sort(nodes, fields)
  if #nodes < 2 then
    return
  end
  local sorters = {}
  for _, field in ipairs(fields or Config.sort) do
    sorters[#sorters + 1] = type(field) == "function" and field or M.fields[field]
  end
  -- Natural order then case break ties, including keys like 2 and 10.
  vim.list_extend(sorters, { M.fields.natural, M.fields.case })

  -- Run each sorter once per row, even when table.sort compares the row repeatedly.
  local ranks = {}
  for _, item in ipairs(nodes) do
    local row = {}
    for i, sorter in ipairs(sorters) do
      row[i] = sorter(item)
    end
    ranks[item] = row
  end
  table.sort(nodes, function(a, b)
    local left, right = ranks[a], ranks[b]
    for i = 1, #sorters do
      if left[i] ~= right[i] then
        return left[i] < right[i]
      end
    end
    return a.raw_key < b.raw_key
  end)
end

return M
