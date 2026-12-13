local parser = require("telemetry.providers.exposition.parser")

local function names(parsed)
	local t = {}
	for i, m in ipairs(parsed) do
		t[i] = m.name
	end
	return table.concat(t, ",")
end

describe("exposition parser", function()
	it("parses plain gauge samples with and without labels", function()
		local m = parser.parse('cpu_total 12.5\nup{job="n"} 1\n')
		assert.are.equal("cpu_total,up", names(m))
		assert.are.equal("12.5", m[1].samples[1].value)
		assert.are.same({ job = "n" }, m[2].samples[1].labels)
	end)

	it("attaches HELP and TYPE from the preceding comment lines", function()
		local input = "# HELP node_uptime_seconds uptime\n# TYPE node_uptime_seconds gauge\nnode_uptime_seconds 412\n"
		local m = parser.parse(input)
		assert.are.equal("gauge", m[1].type)
		assert.are.equal("uptime", m[1].help)
	end)

	it("parses label values containing closing braces", function()
		-- review finding: first-match `}` swallowed the sample
		local m = parser.parse('a{x="}"} 7\nname{k="v"} 12.5\n')
		assert.are.equal(2, #m)
		assert.are.equal("}", m[1].samples[1].labels.x)
		assert.are.equal("7", m[1].samples[1].value)
		assert.are.equal("12.5", m[2].samples[1].value)
	end)

	it("handles escaped quotes, newlines and backslashes in label values", function()
		local m = parser.parse('msg{content="say \\"hi\\" \\\\ \\n"} 1\n')
		assert.are.equal('say "hi" \\ ' .. "\n", m[1].samples[1].labels.content)
	end)

	it("tolerates malformed input: missing HELP markers, blank lines, CRLF, junk", function()
		local m = parser.parse("\r\njunk line\r\n# not help\r\nweird{broken 3\nok_metric 7\r\n")
		assert.are.equal("ok_metric", m[1].name)
		assert.are.equal("7", m[1].samples[1].value)
	end)

	it("keeps last HELP/TYPE when a family is declared twice", function()
		local input = "# TYPE x gauge\n# TYPE x counter\nx 1\n"
		local m = parser.parse(input)
		assert.are.equal("counter", m[1].type)
	end)

	it("returns nothing for empty input", function()
		assert.are.same({}, parser.parse(""))
	end)
end)
