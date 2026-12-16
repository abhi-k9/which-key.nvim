local child = require("mini.test").new_child_neovim()

describe("automatic mode triggers", function()
  before_each(function()
    child.start()
    child.lua([[
      vim.opt.rtp:prepend(vim.uv.cwd())
      require("which-key").setup({})
      require("which-key.config").ensure_loaded()
      vim.api.nvim_set_current_line("one two three")
      events = {}
      local state = require("which-key.state")
      local read = state.getchar
      state.getchar = function()
        table.insert(events, "read")
        -- Release the real input loop as soon as it starts waiting.
        vim.schedule(function() vim.api.nvim_input(next_key) end)
        return read()
      end
      vim.api.nvim_create_autocmd("ModeChanged", {
        pattern = "n:*",
        callback = function(ev)
          table.insert(events, ev.match)
        end,
      })
    ]])
  end)
  after_each(function()
    child.stop()
  end)

  local function check(first, next_key, transition, expected)
    child.lua("next_key = ...", { next_key })
    child.type_keys(first)
    assert(vim.wait(2000, function()
      return not child.is_blocked() and child.lua_get('vim.fn.mode(1) == "n" and #events >= 2')
    end))
    assert.same({ transition, "read" }, child.lua_get("events"))
    assert.equal(expected, child.api.nvim_get_current_line())
  end

  it("lets later Visual handlers run before waiting for Escape", function()
    check("v", "<Esc>", "n:v", "one two three")
  end)

  it("lets later operator handlers run before reading the counted motion", function()
    check("2d", "w", "n:no", "three")
  end)

  it("leaves a complete queued edit to Neovim", function()
    child.lua('next_key = "<Esc>"')
    child.type_keys("dw")
    assert.equal("two three", child.api.nvim_get_current_line())
    assert.same({ "n:no" }, child.lua_get("events"))
  end)
end)
