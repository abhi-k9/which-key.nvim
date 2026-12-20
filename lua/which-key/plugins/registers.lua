---@diagnostic disable: missing-fields, inject-field
---@type wk.Plugin
local M = {}

M.name = "registers"

M.mappings = {
  icon = { icon = "󰅍 ", color = "blue" },
  plugin = "registers",
  { '"', mode = { "n", "x" }, desc = "registers" },
  { "<c-r>", mode = { "i", "c" }, desc = "registers" },
}

M.registers = '*+"-:.%/#=_abcdefghijklmnopqrstuvwxyz0123456789'

local labels = {
  ['"'] = "last deleted, changed, or yanked content",
  ["0"] = "last yank",
  ["-"] = "deleted or changed content smaller than one line",
  ["."] = "last inserted text",
  ["%"] = "name of the current file",
  [":"] = "most recent executed command",
  ["#"] = "alternate buffer",
  ["="] = "result of an expression",
  ["+"] = "synchronized with the system clipboard",
  ["*"] = "synchronized with the selection clipboard",
  ["_"] = "black hole",
  ["/"] = "last search pattern",
}

M.replace = {
  ["<Space>"] = " ",
  ["<lt>"] = "<",
  ["<NL>"] = "\n",
  ["\r"] = "",
}

-- Truncate before keytrans and pattern processing. A saved register can hold
-- an entire file. Back up from the first omitted byte to a UTF-8 boundary.
local function preview(value)
  if #value <= 512 then
    return value
  end
  local cut = 513
  while cut > 1 and value:byte(cut) >= 0x80 and value:byte(cut) < 0xC0 do
    cut = cut - 1
  end
  return value:sub(1, cut - 1) .. "…"
end

function M.expand()
  local items = {} ---@type wk.Plugin.item[]

  -- Reading + or * can contact the terminal clipboard. For OSC 52, show a
  -- placeholder so opening the register menu doesn't issue a clipboard query.
  local provider = vim.g.clipboard
  -- Neovim also selects OSC 52 automatically on a capable terminal.
  local is_osc52 = provider == "osc52"
    or (type(provider) == "table" and provider.name == "OSC 52")
    or (not provider and vim.o.clipboard == "" and (vim.g.termfeatures or {}).osc52)
  local has_clipboard = vim.g.loaded_clipboard_provider == 2

  for i = 1, #M.registers, 1 do
    local key = M.registers:sub(i, i)
    local value = ""
    local clipboard = key == "+" or key == "*"
    if is_osc52 and clipboard then
      value = "OSC 52 clipboard preview disabled"
    elseif has_clipboard or not clipboard then
      local ok, reg_value = pcall(vim.fn.getreg, key, 1)
      value = (ok and reg_value or "") --[[@as string]]
    end
    if value ~= "" then
      value = vim.fn.keytrans(preview(value)) --[[@as string]]
      for k, v in pairs(M.replace) do
        value = value:gsub(k, v) --[[@as string]]
      end
      table.insert(items, { key = key, desc = labels[key] or "", value = value })
    end
  end
  return items
end

return M
