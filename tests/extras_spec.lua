local Extras = require("which-key.extras")

describe("dynamic pickers", function()
  it("keeps the numeric default and accepts more than ten custom shortcuts", function()
    local buffers, keys = {}, {}
    for i = 1, 12 do
      buffers[i] = vim.api.nvim_create_buf(true, false)
      keys[i] = string.char(96 + i)
    end
    local default = Extras.expand.buf()
    local custom = Extras.expand.buf(keys)
    assert.equal(10, #default)
    assert.equal("0", default[1][1])
    assert.equal("9", default[10][1])
    assert.equal(12, #custom)
    assert.equal("l", custom[12][1])
    for _, buf in ipairs(buffers) do
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end)

  it("selects a listed buffer and ignores the same action after it is wiped", function()
    local original = vim.api.nvim_get_current_buf()
    local target = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(target, vim.fn.tempname())
    local name = Extras.bufname(target)
    local maps = Extras.expand.buf()
    local found = false
    for _, map in ipairs(maps) do
      if map.desc == name then
        map[2]()
        assert.equal(target, vim.api.nvim_get_current_buf())
        vim.api.nvim_set_current_buf(original)
        vim.api.nvim_buf_delete(target, { force = true })
        -- Invoke the closure from the original popup after its target disappears.
        map[2]()
        assert.equal(original, vim.api.nvim_get_current_buf())
        found = true
        break
      end
    end
    assert.is_true(found)
  end)

  it("keeps a closed window from receiving a stale picker action", function()
    vim.cmd("only")
    local original = vim.api.nvim_get_current_win()
    vim.cmd("split")
    local other = vim.api.nvim_get_current_win()
    local mapping = Extras.expand.win({ "j" })[1]
    assert.equal("j", mapping[1])
    mapping[2]()
    assert.equal(original, vim.api.nvim_get_current_win())
    vim.api.nvim_win_close(original, true)
    mapping[2]()
    assert.equal(other, vim.api.nvim_get_current_win())
  end)
end)
