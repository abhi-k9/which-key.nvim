local Marks = require("which-key.plugins.marks")
local Registers = require("which-key.plugins.registers")
local Spelling = require("which-key.plugins.spelling")

describe("built-in sources", function()
  it("bounds large register previews at a UTF-8 boundary and preserves register text", function()
    local before = vim.fn.getreginfo("a")
    local text = ("x"):rep(511) .. ("界"):rep(100000)
    vim.fn.setreg("a", text)
    local preview
    for _, item in ipairs(Registers.expand()) do
      if item.key == "a" then
        preview = item.value
      end
    end
    local stored = vim.fn.getreg("a")
    vim.fn.setreg("a", before)
    assert.equal(("x"):rep(511) .. "…", preview)
    assert.equal(text, stored)
  end)

  it("labels the beginning of a visual selection", function()
    vim.api.nvim_buf_set_mark(0, "<", 1, 0, {})
    for _, mark in ipairs(Marks.expand()) do
      if mark.key == "<" then
        assert.matches("beginning", mark.desc)
        return
      end
    end
    error("missing visual selection")
  end)

  it("falls back to native spelling on a blank line", function()
    local previous = vim.api.nvim_get_current_line()
    vim.api.nvim_set_current_line("")
    local items = Spelling.expand()
    vim.api.nvim_set_current_line(previous)
    assert.same({}, items)
  end)

  it("only assigns selectable, distinct shortcuts to spelling suggestions", function()
    local old = vim.fn.spellsuggest
    local line = vim.api.nvim_get_current_line()
    vim.api.nvim_set_current_line("typoo")
    vim.fn.spellsuggest = function()
      return vim.fn.range(1, 70)
    end
    local ok, items = pcall(Spelling.expand)
    vim.fn.spellsuggest = old
    vim.api.nvim_set_current_line(line)
    assert(ok, items)
    assert.equal(62, #items)
    assert.equal("Z", items[62].key)
  end)

  it("never reads a terminal clipboard just to draw the register picker", function()
    local old, loaded, features = vim.g.clipboard, vim.g.loaded_clipboard_provider, vim.g.termfeatures
    local getreg, queried = vim.fn.getreg, {}
    vim.g.loaded_clipboard_provider = 2
    vim.fn.getreg = function(key)
      if key == "+" or key == "*" then
        queried[#queried + 1] = key
      end
      return ""
    end
    vim.g.clipboard = "osc52"
    Registers.expand()
    vim.g.clipboard = { name = "OSC 52" }
    Registers.expand()
    vim.g.clipboard, vim.g.termfeatures = nil, { osc52 = true }
    Registers.expand()
    vim.g.clipboard = "pbcopy"
    Registers.expand()
    vim.fn.getreg = getreg
    vim.g.clipboard, vim.g.loaded_clipboard_provider, vim.g.termfeatures = old, loaded, features
    assert.same({ "*", "+" }, queried)
  end)
end)
