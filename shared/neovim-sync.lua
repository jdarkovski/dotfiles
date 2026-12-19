-- shared/neovim-sync.lua: lazy.nvim's sync, which says it went fine whether it did or not, and then a look
-- at each plugin: neovim ends with an error, and the names, when any failed
local failed = {}
local ok, problem = pcall(function()
  -- printing git's output as it comes, lazy takes no note of whether git failed
  require("lazy.core.config").options.headless.process = false
  require("lazy").sync { wait = true, show = false }
  for name, plugin in pairs(require("lazy.core.config").plugins) do
    if require("lazy.core.plugin").has_errors(plugin) then table.insert(failed, name) end
  end
end)
if not ok or #failed > 0 then
  table.sort(failed)
  io.stderr:write("\n" .. (ok and "these plugins failed: " .. table.concat(failed, ", ") or problem) .. "\n")
  -- for the warning dot update gives (neovim_run, in shared/neovim.sh)
  if vim.env.DOT_FAILED then vim.fn.writefile({ table.concat(failed, ", ") }, vim.env.DOT_FAILED) end
  vim.cmd.cquit()
end
