local provider = require("telemetry.providers.loki")

local NS = 1000000000

describe("loki render_loki_result", function()
  it("renders streams as ts-prefixed lines, newest first", function()
    local lines = provider.render_loki_result({
      data = {
        resultType = "streams",
        result = {
          {
            stream = { service_name = "a" },
            values = {
              { tostring(100 * NS), "old line" },
              { tostring(200 * NS), "new line" },
            },
          },
        },
      },
    })
    assert.are.equal("1970-01-01 00:03:20  new line", lines[1])
    assert.are.equal("1970-01-01 00:01:40  old line", lines[2])
  end)

  it("merges streams into one sorted list", function()
    local lines = provider.render_loki_result({
      data = {
        resultType = "streams",
        result = {
          { stream = { a = "1" }, values = { { tostring(100 * NS), "first" } } },
          { stream = { b = "1" }, values = { { tostring(300 * NS), "second" } } },
        },
      },
    })
    assert.are.equal(2, #lines)
    assert.truthy(lines[1]:find("second$"))
  end)

  it("returns empty for empty/missing results", function()
    assert.are.same({}, provider.render_loki_result({ data = { resultType = "streams", result = {} } }))
    assert.are.same({}, provider.render_loki_result({}))
  end)

  it("selectors quote the value", function()
    assert.are.equal('{service_name="benthos-umh"}', provider.selector("service_name", "benthos-umh"))
  end)

  it("exposes the metadata contract", function()
    assert.are.equal("loki", provider.metadata().type)
  end)
end)
