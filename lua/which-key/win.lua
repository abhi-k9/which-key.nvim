local Util = require("which-key.util")

---@class wk.Win
---@field win? number
---@field buf? number
---@field opts wk.Win.opts
local M = {}
M.__index = M

---@class wk.Win.opts
local override = {
  relative = "editor",
  style = "minimal",
  focusable = false,
  noautocmd = true,
  wo = {
    scrolloff = 0,
    foldenable = false,
    winhighlight = "Normal:WhichKeyNormal,FloatBorder:WhichKeyBorder,FloatTitle:WhichKeyTitle",
    winbar = "",
    statusline = "",
    wrap = false,
  },
  bo = {
    buftype = "nofile",
    bufhidden = "wipe",
    filetype = "wk",
  },
}

---@type wk.Win.opts
local defaults = { col = 0, row = math.huge, zindex = 1000 }

---@param opts? wk.Win.opts
function M.defaults(opts)
  return vim.tbl_deep_extend("force", {}, defaults, opts or {}, override)
end

---@param opts? wk.Win.opts
function M.new(opts)
  local self = setmetatable({}, M)
  self.opts = M.defaults(opts)
  return self
end

local function owns_window(win, buf)
  return win ~= nil and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf
end

function M:valid()
  return owns_window(self.win, self.buf)
end

function M:hide()
  if not (self.buf or self.win) then
    return
  end

  -- A close can be retried after another popup opens. Each retry owns only these captured handles.
  ---@type number?, number?
  local buf, win = self.buf, self.win
  self.buf, self.win = nil, nil

  local retries = 3
  local function try_close()
    if owns_window(win, buf) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    if buf and vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
    -- Textlock can delay disposal. A permanent editor error must not spin
    -- the main loop or close a window that has acquired a different buffer.
    if retries > 0 and buf and vim.api.nvim_buf_is_valid(buf) then
      retries = retries - 1
      vim.schedule(try_close)
    end
  end

  try_close()
end

---@param opts? wk.Win.opts
function M:show(opts)
  if opts then
    self.opts = vim.tbl_deep_extend("force", self.opts, opts)
  end
  local win_opts = vim.deepcopy(self.opts)
  win_opts.wo = nil
  win_opts.bo = nil
  win_opts.padding = nil
  win_opts.no_overlap = nil

  if self:valid() then
    win_opts.noautocmd = nil
    return vim.api.nvim_win_set_config(self.win, win_opts)
  end

  self:hide()
  local ei = vim.go.eventignore
  -- Opening and configuring the scratch buffer can fire user autocmds.
  -- Restore the editor-wide setting even if Neovim rejects a window option.
  vim.go.eventignore = "all"

  local ok, err = pcall(function()
    self.buf = vim.api.nvim_create_buf(false, true)
    Util.bo(self.buf, self.opts.bo or {})
    self.win = vim.api.nvim_open_win(self.buf, false, win_opts)
    Util.wo(self.win, self.opts.wo or {})
  end)
  vim.go.eventignore = ei
  if not ok then
    self:hide()
    error(err, 0)
  end
end

---@param up boolean
function M:scroll(up)
  if not self:valid() then
    return
  end
  local height = vim.api.nvim_win_get_height(self.win)
  local delta = math.ceil((up and -1 or 1) * height / 2)
  local view = vim.api.nvim_win_call(self.win, vim.fn.winsaveview)
  local top = view.topline ---@type number
  top = top + delta
  top = math.max(1, math.min(top, vim.api.nvim_buf_line_count(self.buf) - height + 1))
  vim.api.nvim_win_call(self.win, function()
    vim.fn.winrestview({ topline = top, lnum = top })
  end)
end

return M
