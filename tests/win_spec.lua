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

  it("leaves a reused window and its new buffer alone", function()
    local popup = Win.new({ width = 10, height = 2 })
    popup:show()
    local win = popup.win
    local other = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(win, other)
    popup:hide()
    local intact = vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == other
    vim.api.nvim_buf_delete(other, { force = true })
    assert.is_true(intact)
  end)

  it("bounds retries when the editor keeps refusing to close a popup", function()
    local popup = Win.new({ width = 10, height = 2 })
    popup:show()
    local win = popup.win
    local close, delete, schedule = vim.api.nvim_win_close, vim.api.nvim_buf_delete, vim.schedule
    local retry, attempts = nil, 0
    vim.schedule = function(callback)
      retry = callback
    end
    vim.api.nvim_win_close = function()
      attempts = attempts + 1
      error("busy")
    end
    vim.api.nvim_buf_delete = function()
      error("busy")
    end
    popup:hide()
    while retry and attempts < 10 do
      local callback = retry
      retry = nil
      callback()
    end
    vim.api.nvim_win_close, vim.api.nvim_buf_delete, vim.schedule = close, delete, schedule
    close(win, true)
    assert.is_true(attempts > 1 and attempts < 10)
    assert.is_nil(retry)
  end)
end)
