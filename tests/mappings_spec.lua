local Mappings = require("which-key.mappings")

before_each(function()
  Mappings.notifs = {}
end)

describe("specs v1", function()
  local tests = {
    {
      spec = { buf = "Buffer command" },
      mappings = { { lhs = "buf", desc = "Buffer command", mode = "n" } },
    },
    {
      spec = {
        ["<leader>"] = {
          name = "leader",
          ["a"] = { "a" },
          ["b"] = { "b" },
          ["c"] = { "c" },
        },
      },
      mappings = {
        { lhs = "<leader>", group = true, desc = "leader", mode = "n" },
        { lhs = "<leader>a", desc = "a", mode = "n" },
        { lhs = "<leader>b", desc = "b", mode = "n" },
        { lhs = "<leader>c", desc = "c", mode = "n" },
      },
    },
    {
      spec = {
        mode = "v",
        ["<leader>"] = {
          name = "leader",
          ["a"] = { "a" },
          ["b"] = { "b" },
          ["c"] = { "c" },
        },
      },
      mappings = {
        { lhs = "<leader>", group = true, desc = "leader", mode = "v" },
        { lhs = "<leader>a", desc = "a", mode = "v" },
        { lhs = "<leader>b", desc = "b", mode = "v" },
        { lhs = "<leader>c", desc = "c", mode = "v" },
      },
    },
    {
      spec = { desc = "foo", noremap = true },
      mappings = {},
    },
    {
      spec = { a = { desc = "which_key_ignore" } },
      mappings = {
        { lhs = "a", hidden = true, mode = "n" },
      },
    },
    {
      spec = { a = { "foo", cond = false } },
      mappings = {},
    },
    {
      spec = { a = { "foo", cond = true } },
      mappings = {
        { desc = "foo", lhs = "a", mode = "n" },
      },
    },
    {
      spec = {
        a = { "a", cmd = "aa" },
        b = { "b", callback = "bb" },
        c = { "cc", "c" },
        d = { "dd", desc = "d" },
      },
      mappings = {
        { lhs = "a", desc = "a", rhs = "aa", mode = "n", silent = true },
        { lhs = "b", desc = "b", rhs = "bb", mode = "n", silent = true },
        { lhs = "c", desc = "c", rhs = "cc", mode = "n", silent = true },
        { lhs = "d", desc = "dd", mode = "n" },
      },
    },
    {
      spec = {
        a = { "a1" },
        b = { "b1", "b2" },
        c = { "c1", desc = "c2" },
      },
      mappings = {
        { lhs = "a", desc = "a1", mode = "n" },
        { lhs = "b", desc = "b2", rhs = "b1", mode = "n", silent = true },
        { lhs = "c", desc = "c1", mode = "n" },
      },
    },
  }

  -- Legacy specs can produce migration warnings and still parse successfully.
  -- Check the normalized entries and fail on parser errors.
  for t, test in ipairs(tests) do
    it(tostring(t), function()
      local result = Mappings.parse(test.spec, { version = 1 })
      assert.same(test.mappings, result)
      local errors = vim.tbl_filter(function(n)
        return n.level >= vim.log.levels.ERROR
      end, Mappings.notifs)
      assert.same({}, errors)
    end)
  end
end)

describe("buffer-local specs", function()
  it("inherits the target buffer and honors overrides in either spelling", function()
    local current = vim.api.nvim_get_current_buf()
    local other = vim.api.nvim_create_buf(false, true)
    local function desc(buf, key)
      return vim.api.nvim_buf_call(buf, function()
        return vim.fn.maparg(key, "n", false, true).desc
      end)
    end

    Mappings.parse({
      buf = other,
      { "<F6>", "<Nop>", desc = "inherited" },
      { "<F7>", "<Nop>", buffer = true, desc = "current" },
      { buffer = other, { "<F8>", "<Nop>", buf = 0, desc = "override" } },
    }, { create = true })
    local inherited = desc(other, "<F6>")
    local in_current = { desc(current, "<F7>"), desc(current, "<F8>") }
    local leaked = desc(other, "<F7>") or desc(other, "<F8>") or desc(current, "<F6>")
    vim.api.nvim_buf_delete(other, { force = true })
    vim.keymap.del("n", "<F7>", { buf = current })
    vim.keymap.del("n", "<F8>", { buf = current })

    assert.is_nil(leaked)
    assert.same("inherited", inherited)
    assert.same({ "current", "override" }, in_current)
  end)
end)

describe("reusable mapping specs", function()
  it("preserves nested specs, options and legacy prefixes across parses", function()
    for _, spec in ipairs({
      { mode = "nx", buf = 0, { "a", group = "group" }, { "ab", "rhs", desc = "desc" } },
      { version = 1, a = { name = "group", b = { "rhs", "desc" } } },
    }) do
      local original = vim.deepcopy(spec)
      local opts = { notify = false }
      local mappings = Mappings.parse(spec, opts)
      assert(#mappings > 0)
      assert.same(original, spec)
      assert.same({ notify = false }, opts)
      assert.same(mappings, Mappings.parse(spec, opts))
    end
  end)

  it("keeps diagnostics local during nested parses", function()
    Mappings.parse({
      {
        "a",
        cond = function()
          Mappings.parse({ "x", invalid = true })
          return true
        end,
      },
      { "b", invalid = true },
    }, { notify = false })
    assert.equal(1, #Mappings.notifs)
  end)
end)
