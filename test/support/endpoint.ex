defmodule LanternUI.TestEndpoint do
  @moduledoc false
  # For `live_isolated/2`: started once in test_helper.exs.
  use Phoenix.Endpoint, otp_app: :lantern_ui
  socket("/live", Phoenix.LiveView.Socket)
end
