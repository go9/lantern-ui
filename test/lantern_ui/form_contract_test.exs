defmodule LanternUI.FormContractTest do
  # Every form control takes `field={@form[:x]}` and treats errors as Phoenix does.
  # Not async: one test sets the app's translator.
  use ExUnit.Case, async: false

  use Phoenix.Component
  use LanternUI
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  @controls ~w(input textarea select autocomplete checkbox switch radio slider color_input
               date_picker date_time_picker time_picker date_range_picker)a

  defp control(%{name: :input} = assigns), do: ~H|<.input field={@form[:x]} />|
  defp control(%{name: :textarea} = assigns), do: ~H|<.textarea field={@form[:x]} />|
  defp control(%{name: :select} = assigns), do: ~H|<.select field={@form[:x]} options={["a"]} />|

  defp control(%{name: :autocomplete} = assigns),
    do: ~H|<.autocomplete field={@form[:x]} options={["a"]} />|

  defp control(%{name: :checkbox} = assigns), do: ~H|<.checkbox field={@form[:x]} />|
  defp control(%{name: :switch} = assigns), do: ~H|<.switch field={@form[:x]} />|

  defp control(%{name: :radio} = assigns),
    do: ~H|<.radio field={@form[:x]}><:radio value="a" label="A" /></.radio>|

  defp control(%{name: :slider} = assigns), do: ~H|<.slider field={@form[:x]} />|
  defp control(%{name: :color_input} = assigns), do: ~H|<.color_input field={@form[:x]} />|
  defp control(%{name: :date_picker} = assigns), do: ~H|<.date_picker field={@form[:x]} />|

  defp control(%{name: :date_time_picker} = assigns),
    do: ~H|<.date_time_picker field={@form[:x]} />|

  defp control(%{name: :time_picker} = assigns), do: ~H|<.time_picker field={@form[:x]} />|

  defp control(%{name: :date_range_picker} = assigns),
    do: ~H|<.date_range_picker start_field={@form[:x]} end_field={@form[:y]} />|

  defp render(name, params) do
    error = {"is wrong %{count}", [count: 2]}
    form = to_form(params, as: :f, errors: [x: error, y: error], action: :validate)
    %{__changed__: nil, name: name, form: form} |> control() |> rendered_to_string()
  end

  @used %{"x" => "", "y" => ""}
  # What LiveView sends for a field nobody has touched yet.
  @unused %{"x" => "", "y" => "", "_unused_x" => "", "_unused_y" => ""}

  def translate({message, _opts}), do: "translated " <> message

  for name <- @controls do
    test "#{name}: a failing field shows its error only once it was used" do
      for params <- [%{}, @unused] do
        html = render(unquote(name), params)
        refute html =~ "is wrong"
        refute html =~ ~s(aria-invalid)
      end

      assert render(unquote(name), @used) =~ "is wrong 2"
    end

    test "#{name}: the app's translator writes the message" do
      Application.put_env(:lantern_ui, :translate_error, {__MODULE__, :translate})
      on_exit(fn -> Application.delete_env(:lantern_ui, :translate_error) end)

      assert render(unquote(name), @used) =~ "translated is wrong %{count}"
    end
  end

  test "inputs_for gives nested controls their ids, names and values" do
    assigns = %{
      __changed__: nil,
      form: to_form(%{"address" => %{"city" => "Lima", "primary" => "true"}}, as: :user)
    }

    html =
      rendered_to_string(~H"""
      <.form for={@form}>
        <.inputs_for :let={address} field={@form[:address]}>
          <.input field={address[:city]} label="City" />
          <.input field={address[:primary]} type="checkbox" label="Primary" />
        </.inputs_for>
      </.form>
      """)

    doc = Floki.parse_fragment!(html)

    assert Floki.attribute(doc, "label", "for") == ["user_address_0_city"]

    assert Floki.attribute(doc, "#user_address_0_city", "name") == ["user[address][city]"]
    assert Floki.attribute(doc, "#user_address_0_city", "value") == ["Lima"]
    assert Floki.attribute(doc, "#user_address_0_primary", "checked") != []
  end
end
