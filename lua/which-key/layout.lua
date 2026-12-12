local Config = require("which-key.config")
local M = {}

local dw = vim.fn.strdisplaywidth

--- Sizes use screen cells. Fractions between -1 and 1 scale with the parent,
--- and negative sizes count back from its far edge. With a parent of 80,
--- 0.25 gives 20, -0.25 gives 60, and -1 gives 79.
---@alias wk.Dim number|{min:number, max:number}

---@param size number
---@param parent number
---@param ... wk.Dim
---@return number
function M.dim(size, parent, ...)
  size = math.abs(size) < 1 and parent * size or size
  size = size < 0 and parent + size or size
  for _, dim in ipairs({ ... } --[[ @as wk.Dim[] ]]) do
    if type(dim) == "number" then
      size = M.dim(dim, parent)
    else
      local min = dim.min and M.dim(dim.min, parent) or 0
      local max = dim.max and M.dim(dim.max, parent) or parent
      size = math.max(min, math.min(max, size))
    end
  end
  return math.floor(math.max(0, math.min(parent, size)) + 0.5)
end

---@class wk.Table: wk.Table.opts
local Table = {}
Table.__index = Table

---@param opts wk.Table.opts
function Table.new(opts)
  local self = setmetatable({}, Table)
  self.cols = opts.cols
  self.rows = opts.rows
  return self
end

---@param opts? {spacing?: number}
---@return string[][], number[], number
function Table:cells(opts)
  opts = opts or {}
  opts.spacing = opts.spacing or 1

  local widths = {} ---@type number[] actual column widths

  local cells = {} ---@type string[][]

  local total = 0
  for c, col in ipairs(self.cols) do
    widths[c] = 0
    local all_ws = true
    for r, row in ipairs(self.rows) do
      cells[r] = cells[r] or {}
      local value = row[col.key] or col.default or ""
      value = tostring(value)
      value = value:gsub("%s*$", "")
      value = value:gsub("\n", Config.icons.keys.NL)
      value = vim.fn.strtrans(value)
      if value:find("%S") then
        all_ws = false
      end
      if col.padding then
        value = (" "):rep(col.padding[1] or 0) .. value .. (" "):rep(col.padding[2] or 0)
      end
      if c ~= #self.cols then
        value = value .. (" "):rep(opts.spacing)
      end
      cells[r][c] = value
      widths[c] = math.max(widths[c], dw(value))
    end
    if all_ws then
      widths[c] = 0
      for _, cell in pairs(cells) do
        cell[c] = ""
      end
    end
    total = total + widths[c]
  end

  return cells, widths, total
end

-- Find the longest prefix that fits, keeping composing characters with their
-- base. Reserve the actual display width of the configured ellipsis.
local function truncate(value, width, spacing)
  local ellipsis = Config.icons.ellipsis
  local suffix = dw(ellipsis)
  if width < suffix then
    return (" "):rep(width)
  end
  local available = math.max(0, width - suffix - spacing)
  local lo, hi = 0, vim.fn.strchars(value, 1)
  while lo < hi do
    local mid = math.ceil((lo + hi) / 2)
    if dw(vim.fn.strcharpart(value, 0, mid, 1)) <= available then
      lo = mid
    else
      hi = mid - 1
    end
  end
  local prefix = vim.fn.strcharpart(value, 0, lo, 1)
  return prefix .. ellipsis .. (" "):rep(width - dw(prefix) - suffix)
end

---@param opts {width: number, spacing?: number}
---@param cells? string[][]
---@param widths? number[]
function Table:layout(opts, cells, widths)
  if not cells or not widths then
    cells, widths = self:cells(opts)
  else
    -- A caller may reuse its measurements for different window sizes.
    widths = vim.list_slice(widths)
  end

  local free = opts.width

  -- Reserve the natural width of fields such as the key and separator first.
  -- Fields with a width limit, such as the description, share what remains.
  for c, col in ipairs(self.cols) do
    if not col.width then
      free = free - widths[c]
    end
  end
  free = math.max(free, 0)

  for c, col in ipairs(self.cols) do
    if col.width then
      widths[c] = M.dim(widths[c], free, { max = col.width })
      free = free - widths[c]
    end
  end

  ---@type {value: string, hl?:string}[][]
  local ret = {}

  for _, row in ipairs(cells) do
    ---@type {value: string, hl?:string}[]
    local line = {}
    for c, col in ipairs(self.cols) do
      local value = row[c]
      local width = dw(value)
      if width > widths[c] then
        value = truncate(value, widths[c], opts.spacing or 1)
      else
        local align = col.align or "left"
        if align == "left" then
          value = value .. (" "):rep(widths[c] - width)
        elseif align == "right" then
          value = (" "):rep(widths[c] - width) .. value
        elseif align == "center" then
          local pad = (widths[c] - width) / 2
          value = (" "):rep(math.floor(pad)) .. value .. (" "):rep(math.ceil(pad))
        end
      end
      line[#line + 1] = { value = value, hl = col.hl }
    end
    ret[#ret + 1] = line
  end
  return ret
end

M.new = Table.new

return M
