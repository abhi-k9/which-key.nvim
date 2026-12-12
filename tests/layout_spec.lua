local layout = require("which-key.layout")

describe("dim", function()
  -- Each case gives the requested size, the parent and optional constraints,
  -- and the expected result in screen cells.
  local tests = {
    { 100, { 200 }, 100 },
    { 0.2, { 100 }, 20 },
    { -0.2, { 100 }, 80 },
    { -20, { 100 }, 80 },
    { 1, { 100 }, 1 },
    { 100, { 200, { min = 50 } }, 100 },
    { 100, { 200, { max = 150 } }, 100 },
    { 100, { 200, { max = 150, min = 50 } }, 100 },
    { 100, { 200, { max = 150, min = 150 } }, 150 },
    { 0.2, { 100, { max = 150, min = 20 } }, 20 },
    { 0.2, { 100, { max = 50, min = 20 } }, 20 },
    { math.huge, { 200 }, 200 },
    { -0.5, { 200 }, 100 },
    { 0.5, { 200 }, 100 },
    { 0.5, { 200, { min = 150 } }, 150 },
    { -0.5, { 200, { max = 50 } }, 50 },
    { 300, { 200, { max = 250 } }, 200 },
    { 300, { 200, { min = 250 } }, 200 },
    { -100, { 100, { max = 90, min = 20 } }, 20 },
    { -200, { 100, { max = -50, min = -50 } }, 0 },
    { 0.2, { 100, { min = 0.5 } }, 50 },
    { -200, { 100 }, 0 },
    { -1, { 100 }, 99 },
    { -0.1, { 100 }, 90 },
    { 0.1, { 100 }, 10 },
    { 14, { 212, 0.9 }, 191 },
  }

  for _, test in ipairs(tests) do
    it("size=" .. test[1] .. ", parent=" .. test[2][1] .. ", result = " .. test[3], function()
      assert.are.equal(test[3], layout.dim(test[1], unpack(test[2])))
    end)
  end
end)

describe("column truncation", function()
  it("keeps wide and combining characters within the measured width", function()
    local t = layout.new({
      cols = { { key = "desc", width = math.huge } },
      rows = { { desc = "全世界こんにちは" }, { desc = "été très long" } },
    })
    local cells, widths = t:cells()
    local original = vim.deepcopy(widths)
    for width = 0, 7 do
      local rows = t:layout({ width = width }, cells, widths)
      for _, row in ipairs(rows) do
        assert.equal(width, vim.fn.strdisplaywidth(row[1].value))
      end
    end
    assert.same(original, widths)
    assert.equal("é… ", t:layout({ width = 3 }, cells, widths)[2][1].value)
  end)

  it("accounts for custom ellipses wider than one cell", function()
    local icons = require("which-key.config").icons
    local saved = icons.ellipsis
    icons.ellipsis = "..."
    local t = layout.new({ cols = { { key = "desc", width = math.huge } }, rows = { { desc = "abcdefghi" } } })
    local tiny = t:layout({ width = 2 })
    local wide = t:layout({ width = 5 })
    icons.ellipsis = saved
    assert.equal("  ", tiny[1][1].value)
    assert.equal("a... ", wide[1][1].value)
  end)
end)
