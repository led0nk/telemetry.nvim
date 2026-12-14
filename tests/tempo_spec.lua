local provider = require("telemetry.providers.tempo")

local function trace_fixture()
	return {
		batches = {
			{
				resourceSpans = {
					{
						resource = { attributes = { { key = "service.name", value = { stringValue = "checkout" } } } },
						scopeSpans = {
							{
								spans = {
									{
										name = "HTTP GET /order",
										spanId = "a",
										parentSpanId = "",
										startTimeUnixNano = "100",
										durationNanos = "50000000",
										status = { code = 1 },
										attributes = { { key = "http.status_code", value = { intValue = "500" } } },
									},
									{
										name = "db query",
										spanId = "b",
										parentSpanId = "a",
										startTimeUnixNano = "150",
										durationNanos = "1000000",
									},
									{
										name = "ERROR span",
										spanId = "c",
										parentSpanId = "a",
										startTimeUnixNano = "120",
										durationNanos = "1000",
										status = { code = 2 },
									},
								},
							},
						},
					},
					{
						resource = { attributes = { { key = "service.name", value = { stringValue = "payment" } } } },
						scopeSpans = {
							{
								spans = {
									{
										name = "charge",
										spanId = "d",
										parentSpanId = "zzz",
										startTimeUnixNano = "500",
										durationNanos = "2000",
									},
									{
										name = "other root",
										spanId = "e",
										parentSpanId = "",
										startTimeUnixNano = "80",
										durationNanos = "10",
									},
								},
							},
						},
					},
				},
			},
		},
	}
end

describe("tempo render_span_tree", function()
	it("sorts roots and children chronologically, indent by parent, [E] on errors", function()
		local lines = provider.render_span_tree(trace_fixture())
		assert.are.equal(5, #lines)
		assert.are.equal("└ other root (payment) 0µs", lines[1])
		assert.are.equal("└ HTTP GET /order (checkout) 50.00ms", lines[2])
		assert.are.equal("  └ [E] ERROR span (checkout) 1µs", lines[3])
		assert.are.equal("  └ db query (checkout) 1.00ms", lines[4])
		-- orphan parentSpanID "zzz" becomes its own root, after earlier roots
		assert.are.equal("└ charge (payment) 2µs", lines[5])
	end)

	it("maps each tree line to its span for <CR>", function()
		local _, spans = provider.render_span_tree(trace_fixture())
		assert.are.equal(5, #spans)
		assert.are.equal("other root", spans[1].name)
		assert.are.equal("charge", spans[#spans].name)
	end)

	it("returns empty for empty traces", function()
		local lines = provider.render_span_tree({})
		assert.are.same({}, lines)
	end)

	it("exposes the metadata contract", function()
		assert.are.equal("tempo", provider.metadata().type)
	end)
end)
