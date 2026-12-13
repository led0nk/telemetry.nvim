-- implemented in task 7
return {
  metadata = function()
    return { type = "tempo", description = "Search traces and inspect span trees" }
  end,
  open = function(ctx)
    require("telemetry.ui").error("tempo provider not implemented yet")
    return ctx
  end,
}
