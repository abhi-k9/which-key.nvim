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
        end, { buf = buf })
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

describe("formatting and sorting", function()
  it("computes custom ranks once per item and uses natural order to break ties", function()
    local calls = 0
    local rows = {}
    for _, key in ipairs({ "10", "2", "1", "a" }) do
      rows[#rows + 1] = { key = key, raw_key = key }
    end
    View.sort(rows, {
      function(item)
        calls = calls + 1
        return item.key == "a" and 0 or 1
      end,
    })
    assert.equal(#rows, calls)
    assert.same(
      { "a", "1", "2", "10" },
      vim.tbl_map(function(row)
        return row.key
      end, rows)
    )
  end)

  it("evaluates each description and icon once for a row", function()
    local calls = { desc = 0, icon = 0 }
    local mapping = require("which-key.mappings").parse({
      "a",
      desc = function()
        calls.desc = calls.desc + 1
        return "File"
      end,
      icon = function()
        calls.icon = calls.icon + 1
        return "F"
      end,
    })[1]
    local tree = require("which-key.tree").new()
    tree:add(mapping, true)
    local item = View.item(tree:find("a"))
    assert.equal("File", item.desc)
    assert.equal("F", item.icon)
    assert.same({ desc = 1, icon = 1 }, calls)
  end)
end)
