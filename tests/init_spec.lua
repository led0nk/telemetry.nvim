local init = require("telemetry.init")

describe("init.open_source", function()
	local notified = {}
	before_each(function()
		notified = {}
		vim.notify = function(msg, level)
			table.insert(notified, { msg = tostring(msg), level = level })
		end
	end)
	after_each(function()
		vim.notify = function() end
	end)

	it("shows the notice message instead of crashing on a dev-file notice source", function()
		init.open_source({ type = "notice", name = "dev source error", message = "the actual lua error" })
		assert.are.equal(1, #notified)
		assert.truthy(notified[1].msg:find("the actual lua error", 1, true))
	end)

	it("shows a clean message for an unknown provider type instead of crashing", function()
		init.open_source({ type = "does-not-exist", name = "x", url = "http://localhost:1" })
		assert.are.equal(1, #notified)
		assert.truthy(notified[1].msg:find("provider", 1, true))
	end)
end)
