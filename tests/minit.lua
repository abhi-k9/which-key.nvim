-- Resolve the test tools before adding anything to the editor's runtime path.
-- Use a separate directory per revision so changing a pin never resets a checkout.
local function dependency(repo, revision)
  local path = ".tests/deps/" .. repo .. "/" .. revision
  local function git(dir, ...)
    local result = vim.system({ "git", "-C", dir, ... }, { text = true, timeout = 60000 }):wait()
    assert(result.code == 0 and result.signal == 0, repo .. ": " .. result.stderr)
    return vim.trim(result.stdout)
  end
  if not vim.uv.fs_lstat(path) then
    assert(vim.env.LAZY_OFFLINE ~= "1", "Offline cache missing " .. repo)
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    -- Publish only a complete checkout. Failed fetches can be retried,
    -- and simultaneous test runs can use the first successful install.
    local stage = assert(vim.uv.fs_mkdtemp(path .. ".XXXXXX"))
    local ok, err = pcall(function()
      git(stage, "init", "--quiet")
      git(stage, "fetch", "--depth=1", "https://github.com/" .. repo .. ".git", revision)
      git(stage, "checkout", "--detach", revision)
      local published, reason = vim.uv.fs_rename(stage, path)
      assert(published or vim.uv.fs_lstat(path), reason)
    end)
    vim.fn.delete(stage, "rf")
    if not ok then
      error(err, 0)
    end
  end
  assert(
    git(path, "rev-parse", "HEAD") == revision and git(path, "status", "--porcelain") == "",
    "Check cached " .. path
  )
  return path
end

vim.opt.rtp:prepend(vim.uv.cwd())
if arg[1] == "--docs" then
  vim.opt.rtp:append(dependency("folke/lazy.nvim", "306a05526ada86a7b30af95c5cc81ffba93fef97"))
  return dofile("scripts/docs.lua")
end

local specs = #arg > 0 and arg or vim.fn.globpath("tests", "**/*_spec.lua", true, true)
assert(#specs > 0, "No specs found")
for _, path in ipairs(specs) do
  assert(path:match("_spec%.lua$") and vim.fn.filereadable(path) == 1, "Invalid spec: " .. path)
end

vim.opt.rtp:append(dependency("nvim-mini/mini.test", "e0ef84ad615f8348f451ee29b1d220cb93f6946c"))
local say = dependency("lunarmodules/say", "06484f676e170e822a4b3ff936f8ab15b7541178")
local luassert = dependency("lunarmodules/luassert", "a1c4902b0528d90f04214e2f334a01c2fb747bce")
-- LuaRocks normally maps the files in src/ to the luassert namespace.
package.path = "tests/?.lua;" .. say .. "/src/?/init.lua;" .. package.path
for file, kind in vim.fs.dir(luassert .. "/src", { depth = math.huge }) do
  if kind == "file" and file:match("%.lua$") then
    local name = ("luassert." .. file:gsub("%.lua$", ""):gsub("/", ".")):gsub("%.init$", "")
    package.preload[name] = assert(loadfile(luassert .. "/src/" .. file))
  end
end

assert = require("luassert")
require("which-key").setup({ notify = false })
require("which-key.config").ensure_loaded()
local test = require("mini.test")
test.setup({
  collect = {
    find_files = function()
      return specs
    end,
  },
})
local cases = test.collect()
assert(#cases > 0, "No test cases collected")
test.execute(cases)
