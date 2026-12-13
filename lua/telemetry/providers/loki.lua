-- implemented in task 6
return {
  metadata = function()
    return { type = "loki", description = "Browse and read Loki log streams" }
  end,
  open = function(ctx)
    require("telemetry.ui").error("loki provider not implemented yet")
    return ctx
  end,
}
