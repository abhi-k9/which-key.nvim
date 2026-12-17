local child = require("mini.test").new_child_neovim()

describe("automatic mode triggers", function()
  before_each(function()
    child.start()
    child.lua([[
      vim.opt.rtp:prepend(vim.uv.cwd())
      vim.api.nvim_create_autocmd("ModeChanged", {
        pattern = "n:*",
        callback = function()
          if before_start then vim.schedule(before_start) end
        end,
      })
      require("which-key").setup({ disable = { ft = { "disabled" } } })
      require("which-key.config").ensure_loaded()
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "one two three", "abc def" })
      events, shown, answers = {}, {}, {}
      state = require("which-key.state")
      local read = state.getchar
      state.getchar = function()
        table.insert(events, "read")
        table.insert(shown, state.state.show)
        -- Release the real input loop, including an unexpected extra read.
        if not wait_for_draw then
          vim.schedule(function() vim.api.nvim_input(table.remove(answers, 1) or "<Esc>") end)
        end
        return read()
      end
      listeners = vim.on_key()
      vim.api.nvim_create_autocmd("ModeChanged", {
        pattern = "n:*",
        callback = function(ev)
          table.insert(events, ev.match)
          vim.wo.statusline = "mode=" .. vim.fn.mode(1)
          vim.cmd.redrawstatus()
          if after then after() end
          -- This runs after WhichKey's scheduled start, even if it was cancelled.
          vim.schedule(function() settled = true end)
        end,
      })
    ]])
  end)
  after_each(function()
    child.stop()
  end)

  local function input(first, ...)
    child.lua("settled, answers = false, { ... }", { ... })
    child.type_keys(first)
    assert(vim.wait(2000, function()
      return not child.is_blocked() and child.lua_get("settled and not state.state")
    end))
    assert.is_true(child.lua_get("vim.on_key() == listeners"))
    assert.is_true(child.lua_get("not require('which-key.view').valid()"))
  end

  local function check(first, next_key, transition, expected)
    input(first, next_key)
    assert.same({ transition, "read" }, child.lua_get("events"))
    assert.equal("mode=" .. transition:sub(3), child.lua_get("vim.wo.statusline"))
    assert.equal("n", child.lua_get("vim.fn.mode(1)"))
    assert.same({ 1, 0 }, child.api.nvim_win_get_cursor(0))
    assert.equal(expected, child.api.nvim_get_current_line())
  end

  it("lets later Visual handlers run before waiting for Escape", function()
    check("v", "<Esc>", "n:v", "one two three")
  end)

  it("lets later operator handlers run before reading the counted motion", function()
    check("2d", "w", "n:no", "three")
  end)

  it("preserves a count typed after the operator", function()
    check("d", "2w", "n:no", "three")
  end)

  it("preserves a named register through a multi-key text object", function()
    input('"ay', "i", "w")
    assert.same({ "n:no", "read", "read" }, child.lua_get("events"))
    assert.equal("one", child.fn.getreg("a"))
    assert.same({ 1, 0 }, child.api.nvim_win_get_cursor(0))
    assert.equal("one two three", child.api.nvim_get_current_line())
  end)

  for _, case in ipairs({
    { "v", "lly", "one", true },
    { "V", "jy", "one two three\nabc def\n", false },
    { "<C-v>", "jly", "on\nab", false },
  }) do
    it("preserves selection and initial display for " .. case[1], function()
      check(case[1], case[2], "n:" .. vim.keycode(case[1]), "one two three")
      assert.same({ case[4] }, child.lua_get("shown"))
      assert.equal(case[3], child.fn.getreg('"'))
    end)
  end

  it("leaves a complete queued edit to Neovim", function()
    input("dw")
    assert.equal("two three", child.api.nvim_get_current_line())
    assert.same({ "n:no" }, child.lua_get("events"))
  end)

  it("leaves input queued by an earlier scheduled handler to Neovim", function()
    child.lua([[before_start = function() vim.api.nvim_feedkeys("w", "mt", false) end]])
    input("d")
    assert.equal("two three", child.api.nvim_get_current_line())
    assert.same({ "n:no" }, child.lua_get("events"))
  end)

  it("lets the next transition open after a cancelled request", function()
    child.lua([[after = function() state.stop() end]])
    input("v")
    child.type_keys("<Esc>")
    child.lua("after = nil")
    input("d", "w")
    assert.equal("two three", child.api.nvim_get_current_line())
    assert.same({ "n:v", "n:no", "read" }, child.lua_get("events"))
  end)

  it("does not intercept a recording or its playback", function()
    input("qadwq")
    assert.equal("dw", child.fn.getreg("a"))
    input("@a")
    assert.equal("three", child.api.nvim_get_current_line())
    assert.same({ "n:no", "n:no" }, child.lua_get("events"))
  end)

  it("does not capture the motion after an interrupted operator", function()
    check("d", "<C-c>", "n:no", "one two three")
    child.type_keys("w")
    assert.same({ 1, 4 }, child.api.nvim_win_get_cursor(0))
    assert.equal("one two three", child.api.nvim_get_current_line())
  end)

  it("cancels Ctrl-C queued just before the scheduled input check", function()
    child.lua([[before_start = function() vim.api.nvim_input("<C-c>") end]])
    input("d")
    assert.same({ "n:no" }, child.lua_get("events"))
    assert.equal("n", child.fn.mode(1))
    assert.equal("", child.v.errmsg)
    child.type_keys("w")
    assert.equal("one two three", child.api.nvim_get_current_line())
    assert.same({ 1, 4 }, child.api.nvim_win_get_cursor(0))
  end)

  local function interrupt_peek()
    child.lua([[
      before_start = function()
        local read = vim.fn.getcharstr
        vim.fn.getcharstr = function(peek)
          vim.fn.getcharstr = read
          assert(peek == 1)
          if replace then replace() end
          error("Keyboard interrupt", 0)
        end
      end
    ]])
  end

  it("unwinds an interrupt raised by the scheduled peek", function()
    interrupt_peek()
    input("d")
    assert.equal("", child.v.errmsg)
    assert.equal("n", child.fn.mode(1))
    child.type_keys("w")
    assert.equal("one two three", child.api.nvim_get_current_line())
    assert.same({ 1, 4 }, child.api.nvim_win_get_cursor(0))
  end)

  it("leaves a replacement tab alone when the original read is interrupted", function()
    interrupt_peek()
    child.lua([[
      replace = function()
        vim.cmd("tab split")
        require("which-key.util").exit = function() cancelled = true end
      end
    ]])
    input("v")
    assert.equal(2, #child.api.nvim_list_tabpages())
    assert.is_true(child.lua_get("cancelled == nil"))
    assert.equal("", child.v.errmsg)
  end)

  it("does not swallow unexpected errors from the input check", function()
    child.lua([[
      vim.fn.getcharstr = function() error("failed probe") end
      probe_ok, probe_err = pcall(require("which-key.events").safe, "n:no")
    ]])
    assert.is_false(child.lua_get("probe_ok"))
    assert.matches("failed probe", child.lua_get("probe_err"))
  end)

  it("allows sustained independent yanks without a pause between bursts", function()
    child.lua([[vim.notify = function(message) failure = message end]])
    for _ = 1, 55 do
      input("y", "i", "w")
      assert.equal("", child.lua_get('failure or ""'))
      assert.equal("one", child.fn.getreg("0"))
      vim.wait(20)
    end
    assert.equal(55 * 3, #child.lua_get("events"))
  end)

  it("breaks a mapping that continually replays its own prefix", function()
    child.lua([[
      calls = 0
      vim.notify = function(message) failure = message end
      vim.keymap.set("n", "<F6>", function()
        calls = calls + 1
        if calls <= 60 then state.start({ keys = "<F6>" }) end
      end)
    ]])
    child.type_keys("<F6>")
    assert(vim.wait(2000, function()
      return child.lua_get("failure ~= nil or calls > 60")
    end))
    assert.matches("Recursion detected", child.lua_get("failure"))
    assert.equal(51, child.lua_get("calls"))
    assert.is_true(child.lua_get("not state.state and vim.on_key() == listeners"))
  end)

  it("drops a request when another handler has already extended the selection", function()
    child.lua([[after = function() vim.api.nvim_input("l") end]])
    input("v")
    assert.same({ "n:v" }, child.lua_get("events"))
    assert.same({ 1, 1 }, child.api.nvim_win_get_cursor(0))
    child.type_keys("y")
    assert.equal("on", child.fn.getreg('"'))
  end)

  for _, case in ipairs({
    { "a stop before the first read", "state.stop()" },
    { "a window change in the same buffer", 'vim.cmd("vsplit")' },
    { "a buffer change", "vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(true, false))" },
    { "a disabled filetype", 'vim.bo.filetype = "disabled"' },
    { "repeated Visual transitions", 'vim.cmd("normal! Vv")' },
  }) do
    it("drops a request after " .. case[1], function()
      child.lua("after = function() " .. case[2] .. " end")
      input("v")
      assert.same({ "n:v" }, child.lua_get("events"))
    end)
  end

  it("allows a transient float that leaves the original window focused", function()
    child.lua([[
      after = function()
        local win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false,
          { relative = "editor", row = 0, col = 0, width = 8, height = 1 })
        vim.api.nvim_win_close(win, true)
      end
    ]])
    check("d", "<Esc>", "n:no", "one two three")
  end)

  it("does not restart after an explicit session takes over", function()
    child.lua([[
      after = function()
        require("which-key").show({ keys = "g" })
      end
    ]])
    input("v", "<Esc>")
    assert.same({ "n:v", "read" }, child.lua_get("events"))
    assert.equal("n", child.fn.mode(1))
  end)

  it("suspends the replayed prefix and restores the owned trigger", function()
    child.lua([[
      local triggers = require("which-key.triggers")
      function owns_prefix()
        return triggers.owns(vim.fn.maparg(";", "x", false, true))
      end
      local suspend = triggers.suspend
      triggers.suspend = function(mode)
        suspend(mode)
        if mode.mode == "x" then suspended = not owns_prefix() end
      end
      executions = 0
      vim.keymap.set("x", ";x", function() executions = executions + 1 end, { buffer = 0 })
      require("which-key.buf").get({ mode = "x", update = true })
    ]])
    assert(vim.wait(2000, function()
      return child.lua_get("owns_prefix()")
    end))
    input("v", ";", "x")
    assert.is_true(child.lua_get("suspended"))
    assert.equal(1, child.lua_get("executions"))
    assert.same({ "n:v", "read", "read" }, child.lua_get("events"))
    assert(vim.wait(2000, function()
      return child.lua_get("owns_prefix()")
    end))
  end)

  for _, case in ipairs({
    { "defer", "config.defer = fail" },
    { "delay", "config.delay = fail" },
    { "input", 'state.getchar = function() return false, "test failure" end' },
    { "draw", "config.delay, config.sort, wait_for_draw = 0, { fail }, true" },
    {
      "action",
      [[
      require("which-key").add({ {
        ";", mode = "o", group = "dynamic",
        expand = function() return { { "a", fail, desc = "failure" } } end,
      } })
    ]],
    },
  }) do
    it("cleans up after a failed " .. case[1] .. " callback", function()
      child.lua([[
        local config = require("which-key.config").options
        local function fail() error("test failure") end
        vim.notify = function(message) failure = message end
      ]] .. case[2])
      input("d", ";a")
      assert.matches("test failure", child.lua_get("failure"))
      assert.equal("n", child.fn.mode(1))
      child.type_keys("w")
      assert.equal("one two three", child.api.nvim_get_current_line())
      assert.same({ 1, 4 }, child.api.nvim_win_get_cursor(0))
    end)
  end
end)
