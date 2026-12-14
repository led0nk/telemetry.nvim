-- Prometheus exposition-format parser.
-- shortcut: suffix-less modeling — histogram/summary sub-metrics (_bucket,
-- _sum, _count…) come out as separate metric entries and family meta
-- (HELP/TYPE) only attaches when the sample name exactly matches. Upgrade
-- when a dev endpoint's metric browsing actually suffers from it.
local M = {}

local function unescape_char(c)
	if c == "n" then
		return "\n"
	end
	return c
end

-- label pairs: k="v" with \\, \", \n escapes inside v
local function parse_labels(lbody)
	local labels = {}
	local pos = 1
	while pos <= #lbody do
		local s, e, key = lbody:find('([%a_][%w_]*)%s*=%s*"', pos)
		if not s then
			break
		end
		local buf, i = {}, e + 1
		while true do
			local c = lbody:sub(i, i)
			if c == "" or c == '"' then
				break
			end
			if c == "\\" then
				buf[#buf + 1] = unescape_char(lbody:sub(i + 1, i + 1))
				i = i + 2
			else
				buf[#buf + 1] = c
				i = i + 1
			end
		end
		labels[key] = table.concat(buf)
		pos = i + 1
	end
	return labels
end

-- quote-aware scan of a `{…}` label block: returns the body without braces,
-- the remainder after the block, and whether a balanced block was found
local function scan_label_block(rest)
	local in_quote = false
	local i = 2
	while i <= #rest do
		local c = rest:sub(i, i)
		if in_quote then
			if c == "\\" then
				i = i + 1
			elseif c == '"' then
				in_quote = false
			end
		elseif c == '"' then
			in_quote = true
		elseif c == "}" then
			return rest:sub(2, i - 1), rest:sub(i + 1), true
		end
		i = i + 1
	end
	return nil, rest, false
end

--- parse(text) -> { { name, help?, type?, samples = { { labels = table, value = string } } } }
--- in first-appearance order; unparseable lines are skipped silently.
function M.parse(text)
	local metrics, by_name = {}, {}
	local help, types = {}, {}

	local function ensure(name)
		local m = by_name[name]
		if not m then
			m = { name = name, samples = {} }
			by_name[name] = m
			metrics[#metrics + 1] = m
		end
		return m
	end

	for line in (text .. "\n"):gmatch("[^\n]*") do
		line = line:match("^%s*(.-)%s*$")
		if line ~= "" then
			local t_name, t_type = line:match("^#%s*TYPE%s+(%S+)%s+(%S+)%s*$")
			if t_name then
				types[t_name] = t_type
			else
				local h_name, h_doc = line:match("^#%s*HELP%s+(%S+)%s*(.*)$")
				if h_name then
					help[h_name] = h_doc
				else
					local name, rest = line:match("^([^{%s]+)%s*(.*)$")
					local labels = {}

					if rest and rest:sub(1, 1) == "{" then
						local lbody, after, closed = scan_label_block(rest)
						if closed and lbody then
							labels = parse_labels(lbody)
							rest = after:match("^%s*(.*)$") or ""
						else
							rest = ""
						end
					end

					local value = rest:match("^(%S+)")
					local numeric = value
						and (
							value:match("^[-+]?[%d%.]*[eE][-+]?%d+$") ~= nil
							or value == "NaN"
							or value == "+Inf"
							or value == "-Inf"
							or value:match("^[-+]?[%d%.]+$") ~= nil
						)
					if name ~= "" and value and numeric then
						local m = ensure(name)
						m.samples[#m.samples + 1] = { labels = labels, value = value }
					end
				end
			end
		end
	end

	for _, m in ipairs(metrics) do
		m.help = help[m.name]
		m.type = types[m.name]
	end
	return metrics
end

return M
