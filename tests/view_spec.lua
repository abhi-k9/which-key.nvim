local Buf = require("which-key.buf")
local Config = require("which-key.config")
local State = require("which-key.state")
local View = require("which-key.view")

describe("literal key labels", function()
  local buf
  before_each(function()
    buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_current_buf(buf)
  end)
  after_each(function()
    vim.api.nvim_buf_delete(buf, { force = true })
  end)

  local keys = { "|", "\\" }
  for _, mappings in ipairs({ { "f|", "f\\" }, { "f<Bar>", "f<Bslash>" } }) do
    it("displays and selects " .. table.concat(mappings, " and "), function()
      local selected
      for i, lhs in ipairs(mappings) do
        local key = keys[i]
        vim.keymap.set("n", lhs, function()
          selected = key
        end, { buffer = buf })
      end

      local tree = Buf.get({ mode = "n", update = true }).tree
      for i, key in ipairs(keys) do
        local node = assert(tree:find("f"):find(vim.fn.keytrans(key)))
        assert.same("f" .. key, View.format(mappings[i]))
        assert.same("f" .. key, View.item(node, { parent = tree.root }).key)

        -- Start at the prefix so the input loop reads the literal key, then
        -- flush the replayed mapping to observe which callback ran.
        vim.api.nvim_feedkeys(key, "nt", false)
        assert.is_true(State.start({ mode = "n", keys = "f", defer = true }))
        vim.api.nvim_feedkeys("", "x", false)
        assert.same(key, selected)
      end
    end)
  end
end)

describe("configured key icons", function()
  local icons
  before_each(function()
    icons = Config.icons.keys
    Config.icons.keys = vim.tbl_extend("force", icons, { Esc = "esc!", Bar = "pipe!", Bslash = "slash!" })
  end)
  after_each(function()
    Config.icons.keys = icons
  end)

  it("preserves literal less-than and the configured labels for named keys", function()
    assert.same("<esc!", View.format("<lt><Esc>"))
    if vim.fn.keytrans("|") == "<Bar>" then
      assert.same("pipe!slash!", View.format("<Bar><Bslash>"))
    end
  end)
end)
