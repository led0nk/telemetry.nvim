-- Shared picker/result-buffer helpers. Every provider drilldown runs through
-- these: pickers choose, buffers show, and the header always carries the query.
local M = {}

local FINDERS, PICKERS, CONF, ACTIONS, ACTION_STATE, FINDERS_READY

local function ts()
	if not FINDERS_READY then
		PICKERS = require("telescope.pickers")
		FINDERS = require("telescope.finders")
		CONF = require("telescope.config").values
		ACTIONS = require("telescope.actions")
		ACTION_STATE = require("telescope.actions.state")
		FINDERS_READY = true
	end
end

function M.error(msg)
	vim.notify("[telemetry.nvim] " .. tostring(msg), vim.log.levels.WARN)
end

-- items: { { text = string, value = any } }
function M.picker(prompt, items, on_choose)
	ts()
	if #items == 0 then
		M.error(prompt .. ": no data")
		return
	end
	PICKERS.new({}, {
		prompt_title = prompt,
		finder = FINDERS.new_table({
			results = items,
			entry_maker = function(entry)
				return { display = entry.text, ordinal = entry.text, value = entry.value }
			end,
		}),
		sorter = CONF.generic_sorter({}),
		attach_mappings = function(prompt_bufnr, map)
			map("i", "<CR>", function()
				local entry = ACTION_STATE.get_selected_entry(prompt_bufnr)
				ACTIONS.close(prompt_bufnr)
				if entry then
					on_choose(entry.value)
				end
			end)
			return true
		end,
	}):find()
end

-- time presets in seconds; 1h is the default (spec: time-window picker)
local WINDOWS = {
	{ label = "15m", seconds = 900 },
	{ label = "1h", seconds = 3600 },
	{ label = "6h", seconds = 6 * 3600 },
	{ label = "24h", seconds = 24 * 3600 },
	{ label = "7d", seconds = 7 * 24 * 3600 },
}

function M.choose_window(on_range)
	local items = {}
	for i, w in ipairs(WINDOWS) do
		items[i] = {
			text = w.label .. (w.label == "1h" and "  <default>" or ""),
			value = w,
		}
	end
	M.picker("time range", items, function(w)
		on_range({ label = w.label, from = os.time() - w.seconds, to = os.time() })
	end)
end

local MAX_LINES = 2000

-- opts: { source_name, header, lines, ft?, refetch? }
-- Buffer registry: repeated opens of the same view (an R press, picking the
-- same metric/trace twice) reuse that buffer and refresh it in place.
local REGISTRY = {}

-- line 1 is always "# <header>" (spec-mandated)
function M.show_result(opts)
	local key = tostring(opts.source_name or "result")
	local buf = REGISTRY[key]
	local fresh = not (buf and vim.api.nvim_buf_is_valid(buf) and vim.fn.bufexists(buf) == 1)
	if fresh then
		buf = vim.api.nvim_create_buf(false, true)
		vim.bo[buf].buftype = "nofile"
		vim.bo[buf].bufhidden = "hide"
		vim.bo[buf].swapfile = false
		if opts.ft then
			vim.bo[buf].filetype = opts.ft
		end
		local name = "telemetry://" .. key
		if vim.fn.bufexists(name) == 1 then
			name = name .. "(" .. vim.fn.localtime() .. ")"
		end
		vim.api.nvim_buf_set_name(buf, name)
		vim.api.nvim_buf_set_keymap(buf, "n", "q", "<cmd>bdelete<CR>", { noremap = true, silent = true })
		REGISTRY[key] = buf
	end

	local display = opts.lines or {}
	local truncated = #display > MAX_LINES
	if truncated then
		display = { unpack(display, 1, MAX_LINES) }
	end
	local header = "# " .. (opts.header or "")
	if #display == 0 then
		header = header .. " | no data"
	end
	local body = { header, unpack(display) }
	if truncated then
		body[#body + 1] = "… truncated"
	end
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, body)

	if opts.refetch then
		vim.api.nvim_buf_set_keymap(buf, "n", "R", "", {
			noremap = true,
			silent = true,
			callback = function()
				opts.refetch()
			end,
		})
	else
		pcall(vim.api.nvim_buf_del_keymap, buf, "n", "R")
	end

	-- show: focus an existing window holding the buffer, else open in a split
	local wins = vim.fn.win_findbuf(buf)
	if #wins == 0 then
		vim.cmd("rightbelow split")
		vim.api.nvim_win_set_buf(0, buf)
	else
		vim.api.nvim_set_current_win(wins[1])
	end
	return buf
end

return M
