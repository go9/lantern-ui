Application.put_env(:lantern_ui, LanternUI.TestEndpoint,
  secret_key_base: String.duplicate("a", 64),
  live_view: [signing_salt: "lantern-ui-test"],
  # Uploads need one.
  pubsub_server: LanternUI.TestPubSub
)

{:ok, _} =
  Supervisor.start_link([{Phoenix.PubSub, name: LanternUI.TestPubSub}], strategy: :one_for_one)

{:ok, _} = LanternUI.TestEndpoint.start_link()
ExUnit.start()
