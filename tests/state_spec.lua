local State = require("which-key.state")

describe("focus loss", function()
  it("does not send Escape after the waiting session stops", function()
    local original = vim.api.nvim_input
    local input = {}
    vim.api.nvim_input = function(keys)
      input[#input + 1] = keys
      return #keys
    end
    local fire
    local timer = {
      start = function(_, _, _, callback)
        fire = callback
      end,
    }
    local focus = require("which-key.events").focus_handler(State, timer)
    State.state = {}
    focus({ event = "FocusLost" })
    State.stop()
    fire()
    State.state = {}
    fire()
    State.stop()
    vim.api.nvim_input = original
    assert.same({}, input)
  end)
end)

describe("direct mappings", function()
  it("finishes the session when its initial node is a leaf", function()
    vim.keymap.set("n", "<F11>", function() end, { buf = 0 })
    local executed = State.start({ mode = "n", keys = "<F11>" })
    local active = State.state ~= nil
    State.stop()
    vim.api.nvim_feedkeys("", "x", false)
    vim.keymap.del("n", "<F11>", { buf = 0 })
    assert.is_true(executed)
    assert.is_false(active)
  end)
end)
