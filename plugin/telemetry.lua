-- Loaded by lazy.nvim when the :Telemetry command is first used
vim.api.nvim_create_user_command("Telemetry", function()
  require("telemetry").setup({})
  vim.cmd("Telemetry")
end, { desc = "Browse observability backends (see README for setup)" })
