local Config = require("which-key.config")
local Format = require("which-key.format")
local Layout = require("which-key.layout")
local Plugins = require("which-key.plugins")
local State = require("which-key.state")
local Text = require("which-key.text")
local Util = require("which-key.util")
local Win = require("which-key.win")

local M = {}
M.view = nil ---@type wk.Win?
M.footer = nil ---@type wk.Win?
M.timer = vim.uv.new_timer()

-- Retain the view helpers used by existing integrations.
M.format = Format.format
M.item = Format.item
M.replace = Format.replace
M.trail = Format.trail
M.sort = require("which-key.sort").sort

function M.valid()
  return M.view and M.view:valid()
end

---@param opts? {delay?: number, schedule?: boolean, waited?: number}
function M.update(opts)
  local state = State.state

  if not state then
    M.hide()
    return
  end

  opts = opts or {}
  if M.valid() then
    M.show()
  elseif opts.schedule ~= false then
    -- Delay the first draw only. The timer reads the live session in show()
    -- because the user may have typed another key or closed the popup.
    local delay = opts.delay
      or State.delay({
        mode = state.mode.mode,
        keys = state.node.keys,
        plugin = state.node.plugin,
        waited = opts.waited,
      })
    M.timer:start(
      delay,
      0,
      vim.schedule_wrap(function()
        if State.state ~= state then
          return
        end
        local ok, err = xpcall(M.show, debug.traceback)
        if not ok then
          -- Let the owning read handle Escape so it also cancels the
          -- underlying Visual selection or pending operator.
          if State.state == state then
            vim.api.nvim_input("<Esc>")
          end
          Util.error(err)
        end
      end)
    )
  end
end

function M.hide()
  M.timer:stop()
  if M.view then
    M.view:hide()
    M.view = nil
  end
  if M.footer then
    M.footer:hide()
    M.footer = nil
  end
end

---@param root wk.Node
---@param node wk.Node
---@param expand fun(node:wk.Node): boolean
---@param filter fun(node:wk.Node, own?:boolean): boolean
---@param ret? wk.Item[]
function M.expand(root, node, expand, filter, ret)
  ret = ret or {}
  if not filter(node) then
    return ret
  end
  if not node:is_plugin() and expand(node) then
    if (node.keymap or node.action) and filter(node, true) then
      ret[#ret + 1] = M.item(node, { group = false, parent = root })
    end
    for _, child in ipairs(node:children(State.state.snapshot)) do
      M.expand(root, child, expand, filter, ret)
    end
  else
    ret[#ret + 1] = M.item(node, { parent = root })
  end
  return ret
end

function M.show()
  local state = State.state
  if not (state and state.show and state.node:is_group()) then
    M.hide()
    return
  end
  local text = Text.new()

  ---@type wk.Node[]
  local children = state.node:children(state.snapshot)

  if state.filter.global == false and state.filter.expand == nil then
    state.filter.expand = true
  end

  ---@param node wk.Node
  local function filter(node, own)
    local l = state.filter["local"] ~= false
    local g = state.filter.global ~= false
    if not g and not l then
      return false
    end
    if g and l then
      return true
    end
    return node:matches_scope(l, own)
  end

  ---@param node wk.Node
  local function expand(node)
    if node:is_plugin() then
      return false
    end
    if state.filter.expand then
      return true
    end
    if node:can_expand() then
      return false
    end
    if type(Config.expand) == "function" then
      return Config.expand(node)
    end
    local child_count = node:count()
    return child_count > 0 and child_count <= Config.expand
  end

  ---@type wk.Item[]
  local items = {}
  for _, node in ipairs(children) do
    vim.list_extend(items, M.expand(state.node, node, expand, filter))
  end

  M.sort(items)

  ---@type wk.Col[]
  local cols = {
    { key = "key", hl = "WhichKey", align = "right" },
    { key = "sep", hl = "WhichKeySeparator", default = Config.icons.separator },
    { key = "icon", padding = { 0, 0 } },
  }
  if state.node.plugin then
    vim.list_extend(cols, Plugins.cols(state.node.plugin))
  end
  cols[#cols + 1] = { key = "desc", width = math.huge }

  local t = Layout.new({ cols = cols, rows = items })

  local opts = Win.defaults(Config.win)
  local container = {
    width = Layout.dim(vim.o.columns, vim.o.columns, opts.width),
    height = Layout.dim(vim.o.lines, vim.o.lines, opts.height),
  }
  local cells, widths, max_row_width = t:cells()
  -- Fit as many columns of mappings as the widest measured row allows, then
  -- divide the space evenly. Items read down each column before moving right.
  local box_width = Layout.dim(max_row_width, container.width, Config.layout.width)
  local box_count = math.max(math.floor(container.width / (box_width + Config.layout.spacing)), 1)
  box_width = math.floor(container.width / box_count)
  local box_height = math.max(math.ceil(#items / box_count), 2)

  local rows = t:layout({ width = box_width - Config.layout.spacing }, cells, widths)

  for _ = 1, Config.win.padding[1] + 1 do
    text:nl()
  end

  for l = 1, box_height do
    text:append(string.rep(" ", Config.win.padding[2]))
    for b = 1, box_count do
      local i = (b - 1) * box_height + l
      local item = items[i]
      local row = rows[i]
      if b ~= 1 or box_count > 1 then
        text:append(string.rep(" ", Config.layout.spacing))
      end
      if item then
        for c, col in ipairs(row) do
          local hl = col.hl
          if cols[c].key == "desc" then
            hl = item.group and "WhichKeyGroup" or "WhichKeyDesc"
          end
          if cols[c].key == "icon" then
            hl = item.icon_hl
          end
          text:append(col.value, hl)
        end
      end
    end
    text:append(string.rep(" ", Config.win.padding[2]))
    text:nl()
  end
  text:trim()

  for _ = 1, Config.win.padding[1] do
    text:nl()
  end

  local show_keys = Config.show_keys

  local has_border = opts.border and opts.border ~= "none"
  if has_border then
    if opts.title == true then
      opts.title = M.trail(state.node, { title = true })
      show_keys = false
    end
    if opts.footer == true then
      opts.footer = M.trail(state.node, { title = true })
      show_keys = false
    end
    if not opts.title then
      opts.title = ""
      opts.title_pos = nil
    end
    if not opts.footer then
      opts.footer = ""
      opts.footer_pos = nil
    end
  else
    opts.footer = nil
    opts.footer_pos = nil
    opts.title = nil
    opts.title_pos = nil
  end

  local bw = has_border and 2 or 0

  opts.width = Layout.dim(text:width() + bw, vim.o.columns, opts.width)
  opts.height = Layout.dim(text:height() + bw, vim.o.lines, opts.height)

  if Config.show_help then
    opts.height = opts.height + 1
  end

  -- top-left
  opts.col = Layout.dim(opts.col, vim.o.columns - opts.width)
  opts.row = Layout.dim(opts.row, vim.o.lines - opts.height - vim.o.cmdheight)

  opts.width = opts.width - bw
  opts.height = opts.height - bw
  M.check_overlap(opts)

  M.view = M.view or Win.new(opts)
  M.view:show(opts)

  if Config.show_help or show_keys then
    -- Anchor the footer in its own float so it stays put while the list scrolls.
    text:nl()
    local footer = Text.new()
    if show_keys then
      footer:append(" ")
      for _, segment in ipairs(M.trail(state.node) or {}) do
        footer:append(segment[1], segment[2])
      end
    end
    if Config.show_help then
      ---@type {key: string, desc: string}[]
      local keys = {
        { key = "<esc>", desc = "close" },
      }
      if state.node.parent then
        keys[#keys + 1] = { key = "<bs>", desc = "back" }
      end
      if opts.height < text:height() then
        keys[#keys + 1] = { key = Config.keys.scroll_down .. "/" .. Config.keys.scroll_up, desc = "scroll" }
      end
      local help = Text.new()
      for k, key in ipairs(keys) do
        help:append(M.replace("key", Util.norm(key.key)), "WhichKey"):append(" " .. key.desc, "WhichKeySeparator")
        if k < #keys then
          help:append("  ")
        end
      end
      local col = footer:col({ display = true })
      local ws = string.rep(" ", math.floor((opts.width - help:width()) / 2) - col)
      footer:append(ws)
      footer:append(help._lines[1])
    end
    footer:trim()
    M.footer = M.footer or Win.new()
    M.footer:show({
      relative = "win",
      win = M.view.win,
      col = 0,
      row = opts.height - 1,
      width = opts.width,
      height = 1,
      zindex = M.view.opts.zindex + 1,
      border = "none",
    })
    footer:render(M.footer.buf)
  end

  text:render(M.view.buf)
  vim.api.nvim_win_call(M.view.win, function()
    vim.fn.winrestview({ topline = 1 })
  end)
  vim.cmd.redraw()
end

---@param opts wk.Win.opts
function M.check_overlap(opts)
  if Config.win.no_overlap == false then
    return
  end
  local row, col = vim.fn.screenrow(), vim.fn.screencol()
  local overlaps = (row >= opts.row and row <= opts.row + opts.height)
    and (col >= opts.col and col <= opts.col + opts.width)
  if overlaps then
    opts.row = row + 1
    opts.height = math.max(vim.o.lines - opts.row, 4)
  end
end

---@param up boolean
function M.scroll(up)
  return M.view and M.view:scroll(up)
end

return M
