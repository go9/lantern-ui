defmodule LanternUI.TestGettext do
  @moduledoc """
  The Gettext module of an app. In English, its default, it puts brackets around each text that
  went through it, and fails for one that is not in `priv/gettext/lantern_ui.pot`.
  """
  use Gettext.Backend, otp_app: :lantern_ui, priv: "test/support/gettext"

  # Without this, a build that is already there keeps the old list.
  @external_resource LanternUI.Words.path()
  @ids Enum.map(LanternUI.Words.all(), fn {text, _files} -> LanternUI.Words.id(text) end)

  def use(locale \\ "en") do
    Application.put_env(:lantern_ui, :gettext, __MODULE__)
    ExUnit.Callbacks.on_exit(fn -> Application.delete_env(:lantern_ui, :gettext) end)
    Gettext.put_locale(__MODULE__, locale)
  end

  def handle_missing_translation("en", domain, context, id, values) do
    check!(domain, id)
    mark(super("en", domain, context, id, values))
  end

  def handle_missing_translation(locale, domain, context, id, values),
    do: super(locale, domain, context, id, values)

  def handle_missing_plural_translation("en", domain, context, one, many, n, values) do
    check!(domain, one)
    mark(super("en", domain, context, one, many, n, values))
  end

  def handle_missing_plural_translation(locale, domain, context, one, many, n, values),
    do: super(locale, domain, context, one, many, n, values)

  defp mark({:default, text}), do: {:default, "[" <> text <> "]"}

  defp check!("lantern_ui", id) when id not in @ids,
    do: raise("#{inspect(id)} is not in #{LanternUI.Words.path()}: see LanternUI.Words")

  defp check!(_domain, _id), do: :ok
end
