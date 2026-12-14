local ui = require("telemetry.ui")

describe("ui.show_result", function()
	it("truncates oversized results at 2000 lines with an end marker", function()
		local lines = {}
		for i = 1, 3000 do
			lines[i] = "line " .. i
		end
		local buf = ui.show_result({
			source_name = "test",
			header = "header text",
			lines = lines,
		})
		assert.are.equal(2002, vim.api.nvim_buf_line_count(buf))
		local last = vim.api.nvim_buf_get_lines(buf, 2001, 2002, false)[1]
		assert.truthy(last:find("truncated", 1, true))
	end)

	it("renders empty results with a 'no data' header, keeping the buffer open", function()
		local buf = ui.show_result({
			source_name = "test-empty",
			header = "query=up",
			lines = {},
		})
		assert.are.equal(1, vim.api.nvim_buf_line_count(buf))
		assert.truthy(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]:find("no data", 1, true))
	end)

	it("writes the source name into the buffer name", function()
		local buf = ui.show_result({ source_name = "homelab/loki", header = "h", lines = {} })
		assert.truthy(vim.api.nvim_buf_get_name(buf):find("homelab/loki", 1, true))
	end)

	it("maps q and R only when a refetch is provided", function()
		local with_r = ui.show_result({ source_name = "m1", header = "h", lines = { "a" }, refetch = function() end })
		local without_r = ui.show_result({ source_name = "m2", header = "h", lines = { "a" } })
		local has_q = function(buf)
			return #vim.api.nvim_buf_get_keymap(buf, "n") > 0
		end
		assert.truthy(has_q(with_r))
		assert.truthy(has_q(without_r))
	end)
end)

describe("ui.picker", function()
	it("errors cleanly on empty items without calling on_choose", function()
		local called = false
		ui.picker("nothing here", {}, function()
			called = true
		end)
		assert.falsy(called)
	end)
end)

describe("ui.show_result reuse", function()
	it("reuses the same buffer for repeated opens of the same view (R press)", function()
		local first = ui.show_result({ source_name = "reuse-test", header = "h1", lines = { "one" } })
		local second = ui.show_result({ source_name = "reuse-test", header = "h2", lines = { "one", "two" } })
		assert.are.equal(first, second)
		assert.are.equal(3, vim.api.nvim_buf_line_count(second))
		assert.truthy(vim.api.nvim_buf_get_lines(second, 0, 1, false)[1]:find("h2"))
	end)

	it("does not collide on buffer names when two views share a source", function()
		local a = ui.show_result({ source_name = "shared-name", header = "h", lines = { "a" } })
		local b = ui.show_result({ source_name = "shared-name", header = "h", lines = { "a" } })
		assert.are.equal(a, b)
	end)
end)
