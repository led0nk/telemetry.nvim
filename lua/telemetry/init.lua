local M = {}

local config = require("telemetry.config")
local ui = require("telemetry.ui")

---@param opts table user config, sees spec §5
-- { type = string, name = string, url = string, headers? = table, insecure? = boolean }
function M.setup(opts)
  config.setup(opts or {})
  vim.api.nvim_create_user_command("Telemetry", function()
    local srcs = config.sources()
    if #srcs == 0 then
      ui.error("no sources configured — add them via require('telemetry').setup {}")
      return
    end
    local items = {}
    for i, src in ipairs(srcs) do
      items[i] = {
        text = string.format("%s/%s%s", src.type, src.name, src.dev and "  (dev)" or ""),
        value = src,
      }
    end
    ui.picker("telemetry sources", items, function(src)
      local provider = require("telemetry.providers." .. src.type)
      if not (provider and provider.open) then
        ui.error(string.format("provider '%s' not implemented yet", src.type))
        return
      end
      provider.open({ source = src })
    end)
  end, { desc = "Browse observability backends" })
end

return M
