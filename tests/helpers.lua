local M = {}

---@param lines? string[]
function M.reset(lines)
  vim.o.showmode = false
  -- Finish pending input in Normal mode before replacing the test buffer and closing splits.
  vim.api.nvim_feedkeys(vim.keycode("<Ignore><C-\\><C-n><esc>"), "nx", false)
  vim.cmd("enew")
  vim.cmd.only({ mods = { silent = true } })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines or {})
end

return M
