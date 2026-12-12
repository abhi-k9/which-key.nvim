local State = require("which-key.state")
local View = require("which-key.view")
local wk = require("which-key")

describe("popup selection", function()
  local buf, read
  before_each(function()
    buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_set_current_buf(buf)
    read = State.getchar
  end)
  after_each(function()
    State.getchar = read
    State.stop()
    View.hide()
    vim.api.nvim_buf_delete(buf, { force = true })
  end)

  it("executes the generated multi-key action instead of replaying an unrelated mapping", function()
    local action
    vim.keymap.set("n", "ab", function()
      action = "unrelated"
    end, { buf = buf })
    wk.add({
      {
        ";d",
        buf = buf,
        group = "dynamic",
        expand = function()
          return {
            {
              "ab",
              function()
                action = "selected"
              end,
              desc = "choice",
            },
          }
        end,
      },
    })
    vim.api.nvim_feedkeys("ab", "mt", false)
    wk.show(";d")
    vim.api.nvim_feedkeys("", "x", false)
    assert.equal("selected", action)
  end)

  it("does not reassign the displayed shortcut when its buffer disappears", function()
    local first, second = vim.api.nvim_create_buf(true, false), vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(first, "apple.txt")
    vim.api.nvim_buf_set_name(second, "banana.txt")
    wk.add({ { ";p", buf = buf, group = "picker", expand = require("which-key.extras").expand.buf } })
    State.getchar = function()
      View.show()
      local text = table.concat(vim.api.nvim_buf_get_lines(View.view.buf, 0, -1, false))
      local shortcut = assert(text:match("(%d)[^%d]-apple%.txt"))
      vim.api.nvim_buf_delete(first, { force = true })
      return true, shortcut
    end
    wk.show(";p")
    local current = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_delete(second, { force = true })
    assert.equal(buf, current)
  end)

  it("looks up and replays literal less-than without interpreting it as an operator", function()
    local called = false
    vim.keymap.set("n", ";<lt>x", function()
      called = true
    end, { buf = buf })
    vim.api.nvim_feedkeys("<x", "mt", false)
    wk.show(";")
    vim.api.nvim_feedkeys("", "x", false)
    assert.is_true(called)
  end)

  it("cleans up the current session and propagates errors from generated actions", function()
    wk.add({
      {
        ";a",
        buf = buf,
        group = "errors",
        expand = function()
          return {
            {
              "x",
              function()
                error("picker error")
              end,
              desc = "error",
            },
          }
        end,
      },
    })
    State.getchar = function()
      View.show()
      return true, "x"
    end
    local ok, err = pcall(wk.show, ";a")
    assert.is_false(ok)
    assert.matches("picker error", err)
    assert.is_nil(State.state)
    assert.is_nil(View.view)
    assert.is_nil(View.footer)
  end)

  it("uses mapping scope when leader and localleader coincide", function()
    vim.keymap.set("n", "<leader>fb", function() end, { buf = buf, desc = "LocalChoice" })
    vim.keymap.set("n", "<leader>fa", function() end, { desc = "GlobalChoice" })
    local text
    State.getchar = function()
      View.show()
      text = table.concat(vim.api.nvim_buf_get_lines(View.view.buf, 0, -1, false))
      return true, vim.keycode("<Esc>")
    end
    wk.show({ global = false })
    vim.keymap.del("n", "<leader>fa")
    assert.matches("LocalChoice", text)
    assert.is_nil(text:find("GlobalChoice"))
  end)
end)
