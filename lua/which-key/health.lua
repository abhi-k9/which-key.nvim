local Config = require("which-key.config")

local M = {}

-- TODO: Add more checks
-- * duplicate desc
-- * mapping.desc ~= keymap.desc
-- * check for old-style mappings

function M.check()
  -- Check the editor before loading modules that allocate timers and inspect keymaps.
  if not Config.check_version(vim.health.error) then
    return
  end

  Config.ensure_loaded()
  local Buf = require("which-key.buf")
  local Icons = require("which-key.icons")
  local Mappings = require("which-key.mappings")
  local Migrate = require("which-key.migrate")
  local Util = require("which-key.util")

  vim.health.ok(
    "Most of these checks are for informational purposes only.\n"
      .. "WARNINGS should be treated as a warning, and don't necessarily indicate a problem with your config.\n"
      .. "Please |DON'T| report these warnings as an issue."
  )

  vim.health.start("Checking your config")

  if #Config.issues > 0 then
    local msg = {
      "There are issues with your config:",
    }
    vim.list_extend(
      msg,
      vim.tbl_map(function(issue)
        return "- `opts." .. issue.opt .. "`: " .. issue.msg
      end, Config.issues)
    )
    msg[#msg + 1] = "Please refer to the docs for more info."
    vim.health.warn(table.concat(msg, "\n"))
  end

  local have_icons = false
  for _, provider in ipairs(Icons.providers) do
    if provider.available == nil then
      provider.available = pcall(require, provider.name)
    end
    if provider.available then
      vim.health.ok("|" .. provider.name .. "| is installed")
      have_icons = true
    else
      vim.health.warn("|" .. provider.name .. "| is not installed")
    end
  end
  if not have_icons then
    vim.health.warn("Keymap icon support will be limited.")
  end

  vim.health.start("Checking for issues with your mappings")
  if #Mappings.notifs == 0 then
    vim.health.ok("No issues reported")
  end
  for _, notif in ipairs(Mappings.notifs) do
    local msg = notif.msg
    if notif.spec then
      msg = msg .. ": >\n" .. vim.inspect(notif.spec)
      if msg:find("old version") then
        local fixed = Migrate.migrate(notif.spec)
        msg = msg .. "\n\n-- Suggested Spec:\n" .. fixed
      end
    end
    (notif.level >= vim.log.levels.ERROR and vim.health.error or vim.health.warn)(msg)
  end

  vim.health.start("checking for overlapping keymaps")
  local found = false

  Buf.cleanup()
  Buf.get()

  -- Global keymaps appear in multiple buffer trees. Report each overlapping
  -- mode/prefix once so the same warning doesn't fill the health report.
  ---@type table<string, boolean>
  local reported = {}
  local duplicates = {}
  local proxy_errors = {}

  local mapmodes = vim.split("nixsotc", "")

  for _, buf in pairs(Buf.bufs) do
    for _, mapmode in ipairs(mapmodes) do
      local mode = Buf.get({ buf = buf.buf, mode = mapmode })
      if mode then
        for id, entries in pairs(mode.tree.dups) do
          -- Global registrations are repeated in every buffer tree.
          local scope = ""
          for entry in pairs(entries) do
            if entry.buffer and entry.buffer ~= 0 then
              scope = " (buffer " .. buf.buf .. ")"
              break
            end
          end
          duplicates[id .. scope] = { scope = scope, entries = entries }
        end
        -- The overlap walk prunes subtrees. Inspect proxies independently so a
        -- shorter overlapping binding cannot hide a cycle in a deeper prefix.
        mode.tree:walk(function(node)
          if node:is_proxy() then
            local err = require("which-key.expand").proxy_error(node)
            if err then
              proxy_errors[err] = true
            end
          end
        end)
        mode.tree:walk(function(node)
          local km = node.keymap
          if not km or Util.is_nop(km.rhs) or node.keys:sub(1, 6) == "<Plug>" then
            return
          end
          if node.keymap and next(node._children) then
            local id = mode.mode .. ":" .. node.keys
            if reported[id] then
              return
            end
            reported[id] = true
            local overlaps = {}
            local descs = {}
            if node.desc and node.desc ~= "" then
              descs[#descs + 1] = "- <" .. node.keys .. ">: " .. node.desc
            end
            local queue = vim.tbl_values(node._children)
            while #queue > 0 do
              local child = table.remove(queue)
              if child.keymap then
                table.insert(overlaps, "<" .. child.keys .. ">")
                if child.desc and child.desc ~= "" then
                  descs[#descs + 1] = "- <" .. child.keys .. ">: " .. child.desc
                end
              end
              vim.list_extend(queue, vim.tbl_values(child._children))
            end
            if #overlaps > 0 then
              found = true
              vim.health.warn(
                "In mode `"
                  .. mode.mode
                  .. "`, <"
                  .. node.keys
                  .. "> overlaps with "
                  .. table.concat(overlaps, ", ")
                  .. ":\n"
                  .. table.concat(descs, "\n")
              )
            end
            return false
          end
        end)
      end
    end
  end

  if found then
    vim.health.ok(
      "Overlapping keymaps are only reported for informational purposes.\n"
        .. "This doesn't necessarily mean there is a problem with your config."
    )
  else
    vim.health.ok("No overlapping keymaps found")
  end

  if next(proxy_errors) then
    vim.health.start("Checking proxy mappings")
  end
  for err in pairs(proxy_errors) do
    vim.health.error(err)
  end

  vim.health.start("Checking for duplicate mappings")

  if vim.tbl_isempty(duplicates) then
    vim.health.ok("No duplicate mappings found")
  else
    for _, group in pairs(duplicates) do
      ---@type wk.Mapping[]
      local mappings = vim.tbl_keys(group.entries)
      local first = mappings[1]
      vim.health.warn(
        "Duplicates for <"
          .. first.lhs
          .. "> in mode `"
          .. first.mode
          .. "`"
          .. group.scope
          .. ":\n"
          .. table.concat(
            vim.tbl_map(function(m)
              m = vim.deepcopy(m)
              local desc = (m.desc and (m.desc .. ": ") or "")
              m.desc = nil
              m.idx = nil
              m.mode = nil
              m.lhs = nil
              return "* " .. desc .. "`" .. vim.inspect(m):gsub("%s+", " ") .. "`"
            end, mappings),
            "\n"
          )
      )
    end
    vim.health.ok(
      "Duplicate mappings are only reported for informational purposes.\n"
        .. "This doesn't necessarily mean there is a problem with your config."
    )
  end
end

return M
