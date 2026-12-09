local M = {}

---@type table<string, fun(keys?: string[]):wk.Spec>
M.expand = {}

---@return number[]
function M.bufs()
  local current = vim.api.nvim_get_current_buf()
  return vim.tbl_filter(function(buf)
    return buf ~= current and vim.bo[buf].buflisted
  end, vim.api.nvim_list_bufs())
end

function M.bufname(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  return name == "" and "[No Name]" or vim.fn.fnamemodify(name, ":~:.")
end

local digits = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }

--- Assign shortcuts in display-name order. The number of supplied keys also
--- sets the maximum number of targets the picker can offer.
---@param spec wk.Spec[]
---@param keys? string[]
function M.add_keys(spec, keys)
  keys = keys or digits
  table.sort(spec, function(a, b)
    return a.desc < b.desc
  end)
  spec = vim.list_slice(spec, 1, #keys)
  for i, v in ipairs(spec) do
    v[1] = keys[i]
  end
  return spec
end

---@param keys? string[]
function M.expand.buf(keys)
  -- Capture the target at expansion time and check it again at selection
  -- time. A buffer can be wiped while its entry is still on screen.
  local ret = {} ---@type wk.Spec[]

  for _, buf in ipairs(M.bufs()) do
    local name = M.bufname(buf)
    ret[#ret + 1] = {
      "",
      function()
        if vim.api.nvim_buf_is_valid(buf) then
          vim.api.nvim_set_current_buf(buf)
        end
      end,
      desc = name,
      icon = { cat = "file", name = name },
    }
  end
  return M.add_keys(ret, keys)
end

---@param keys? string[]
function M.expand.win(keys)
  ---@type wk.Spec[]
  local ret = {}
  local current = vim.api.nvim_get_current_win()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local is_float = vim.api.nvim_win_get_config(win).relative ~= ""
    if win ~= current and not is_float then
      local buf = vim.api.nvim_win_get_buf(win)
      local name = M.bufname(buf)
      ret[#ret + 1] = {
        "",
        function()
          if vim.api.nvim_win_is_valid(win) then
            vim.api.nvim_set_current_win(win)
          end
        end,
        desc = name,
        icon = { cat = "file", name = name },
      }
    end
  end
  return M.add_keys(ret, keys)
end

return M
