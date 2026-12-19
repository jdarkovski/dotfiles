-- shared/neovim-tools.lua: mason's tools, the missing ones installed and the rest updated; neovim ends with
-- an error, and the names, when any failed, as mason only says so in a message
local failed = {}
local ok, problem = pcall(function()
  require("mason-registry"):on("package:install:failed", function(package) failed[package.name] = true end)
  vim.cmd "MasonToolsInstallSync"
  vim.cmd "MasonToolsUpdateSync"
end)
local names = vim.tbl_keys(failed)
if not ok or #names > 0 then
  table.sort(names)
  io.stderr:write("\n" .. (ok and "these tools failed: " .. table.concat(names, ", ") or problem) .. "\n")
  -- for the warning dot update gives (neovim_run, in shared/neovim.sh)
  if vim.env.DOT_FAILED then vim.fn.writefile({ table.concat(names, ", ") }, vim.env.DOT_FAILED) end
  vim.cmd.cquit()
end
