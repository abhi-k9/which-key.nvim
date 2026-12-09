#!/usr/bin/env -S nvim -l

-- Keep the test editor's plugins, lockfile and caches in the checkout.
-- A local lazy.nvim checkout can provide the bootstrap during development.
vim.env.LAZY_STDPATH = ".tests"
vim.env.LAZY_PATH = vim.fs.normalize("~/projects/lazy.nvim")

if vim.fn.isdirectory(vim.env.LAZY_PATH) == 1 then
  loadfile(vim.env.LAZY_PATH .. "/bootstrap.lua")()
else
  load(vim.fn.system("curl -s https://raw.githubusercontent.com/folke/lazy.nvim/main/bootstrap.lua"), "bootstrap.lua")()
end

-- Load the working tree as the plugin under test. scripts/test selects
-- mini.test and passes through any spec filenames on the command line.
require("lazy.minit").setup({
  spec = {
    {
      dir = vim.uv.cwd(),
      opts = {
        notify = false,
      },
    },
  },
})
