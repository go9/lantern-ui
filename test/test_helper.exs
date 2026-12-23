Application.put_env(:lantern_ui, LanternUI.TestEndpoint,
  secret_key_base: String.duplicate("a", 64),
  live_view: [signing_salt: "lantern-ui-test"]
)

{:ok, _} = LanternUI.TestEndpoint.start_link()
ExUnit.start()
