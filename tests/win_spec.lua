local Win = require("which-key.win")

describe("popup creation", function()
  it("restores eventignore and releases the scratch buffer if opening fails", function()
    -- A zero height fails after the buffer is allocated, exercising partial-open cleanup.
    local win = Win.new({ width = 1, height = 0 })
    local buffers = vim.api.nvim_list_bufs()
    local previous = vim.go.eventignore
    vim.go.eventignore = "CursorMoved"
    local ok = pcall(win.show, win)
    local ignored = vim.go.eventignore
    vim.go.eventignore = previous
    assert.is_false(ok)
    assert.equal("CursorMoved", ignored)
    assert.same(buffers, vim.api.nvim_list_bufs())
    win:show({ height = 1 })
    assert.is_true(win:valid())
    win:hide()
  end)
end)
