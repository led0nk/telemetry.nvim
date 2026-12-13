local M = {}

local config = require("telemetry.config")
local ui = require("telemetry.ui")

---@param opts table user config, sees spec §5
-- { type = string, name = string, url = string, headers? = table, insecure? = boolean }
-- Opening one source from the source picker. Notice sources (e.g. a broken
-- dev file) surface their message here; an unknown type must not traceback.
function M.open_source(src)
	if src.type == "notice" then
		ui.error(src.message or src.name or "dev source error")
		return
	end
	local ok, provider = pcall(require, "telemetry.providers." .. src.type)
	if not ok or not (provider and provider.open) then
		ui.error(string.format("provider '%s' is not available yet", src.type))
		return
	end
	provider.open({ source = src })
end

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
		ui.picker("telemetry sources", items, M.open_source)
	end, { desc = "Browse observability backends" })
end

return M
