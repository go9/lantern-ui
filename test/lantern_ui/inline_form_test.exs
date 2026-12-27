defmodule LanternUI.InlineFormTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  use LanternUI
  import Phoenix.LiveViewTest

  alias LanternUI.ARIAConformance

  @endpoint LanternUI.TestEndpoint

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text() |> String.trim()

  test "a form with fields, named by its title, whose other button sends no form" do
    assigns = %{}

    html =
      ~H"""
      <.inline_form
        id="f"
        title="New branch"
        description="A copy."
        on_submit="go"
        on_cancel="no"
        phx-target="3"
      >
        <.input id="n" name="name" value="" label="Name" />
      </.inline_form>
      """

    doc = parse(html)
    assert Floki.attribute(doc, "form", "phx-submit") == ["go"]
    assert Floki.attribute(doc, "form", "aria-labelledby") == ["f-title"]
    assert Floki.attribute(doc, "form", "aria-describedby") == ["f-description"]
    assert Floki.attribute(doc, "form", "data-fields") != []
    assert text(doc, "#f-title") == "New branch"
    assert text(doc, "[data-part=submit]") == "Save"
    assert Floki.attribute(doc, "[data-part=submit]", "disabled") == []
    assert Floki.attribute(doc, "[data-part=cancel]", "type") == ["button"]
    assert Floki.attribute(doc, "[data-part=cancel]", "phx-click") == ["no"]
    assert Floki.attribute(doc, "[data-part=cancel]", "phx-target") == ["3"]
    assert ARIAConformance.audit(rendered_to_string(html), []) == []
  end

  test "without a title and a description there is no empty line, and with one of them there is" do
    for {title, description, lines} <- [{nil, nil, 0}, {"New", nil, 1}, {nil, "A copy.", 1}] do
      assigns = %{title: title, description: description}

      doc =
        parse(~H"""
        <.inline_form id="f" title={@title} description={@description} on_submit="go" on_cancel="no" />
        """)

      assert length(Floki.find(doc, ".lui-inline-form-text")) == lines
    end
  end

  test "a question has no fields, and its error is said at once" do
    assigns = %{}

    doc =
      parse(~H"""
      <.inline_form
        id="f"
        title="Archive?"
        error="It is in use"
        color="danger"
        on_submit="go"
        on_cancel="no"
      />
      """)

    assert Floki.attribute(doc, "form", "data-fields") == []
    assert Floki.attribute(doc, "[data-part=submit]", "data-color") == ["danger"]
    assert text(doc, "[role=alert]") == "It is in use"
  end

  test "a name to type locks the button, and its error is at the field" do
    assigns = %{}

    doc =
      parse(~H"""
      <.inline_form
        id="f"
        title="Delete?"
        confirm="Website"
        error="Wrong name"
        on_submit="go"
        on_cancel="no"
      />
      """)

    assert Floki.attribute(doc, "form", "data-answer") == ["Website"]
    assert Floki.attribute(doc, "[data-part=submit]", "disabled") != []
    assert Floki.attribute(doc, "#f-confirm", "name") == ["confirm"]
    assert Floki.attribute(doc, "#f-confirm", "aria-invalid") == ["true"]
    assert text(doc, "label") == "Type “Website” to confirm"
    assert Floki.find(doc, "[role=alert]") == []
  end

  test "every optional attr accepts nil" do
    assigns = %{}

    assert rendered_to_string(~H"""
           <.inline_form
             id="f"
             title={nil}
             description={nil}
             confirm={nil}
             error={nil}
             submit_label={nil}
             cancel_label={nil}
             color={nil}
             class={nil}
             on_submit="go"
             on_cancel="no"
           />
           """) =~ "Cancel"
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, open: false, got: nil)}

    def handle_event("ask", _params, socket),
      do: {:noreply, assign(socket, open: true)}

    def handle_event("cancel", _params, socket), do: {:noreply, assign(socket, open: false)}

    def handle_event("delete", params, socket),
      do: {:noreply, assign(socket, open: false, got: params["confirm"])}

    def handle_event("create", _params, socket),
      do: {:noreply, LanternUI.show_secret(socket, "key", "s3cret")}

    def render(assigns) do
      ~H"""
      <button id="ask" phx-click="ask">Delete</button>
      <button id="create" phx-click="create">New key</button>
      <p id="got">{@got}</p>
      <.inline_form
        :if={@open}
        id="f"
        title="Delete?"
        confirm="Website"
        on_submit="delete"
        on_cancel="cancel"
      />
      <.inline_secret id="key" title="Copy your key" on_close="saved">Only once.</.inline_secret>
      """
    end
  end

  test "it opens, sends what was typed, and goes" do
    {:ok, view, _html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    refute has_element?(view, "#f")
    view |> element("#ask") |> render_click()
    view |> element("#f [data-part=cancel]") |> render_click()
    refute has_element?(view, "#f")
    view |> element("#ask") |> render_click()
    view |> element("#f") |> render_submit(%{"confirm" => "Website"})
    assert has_element?(view, "#got", "Website")
    refute has_element?(view, "#f")
  end

  test "a secret in the page is hidden, and never in the markup" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    doc = Floki.parse_document!(html)
    assert Floki.attribute(doc, "#key", "hidden") != []
    assert Floki.attribute(doc, "#key", "aria-labelledby") == ["key-title"]
    assert doc |> Floki.find("#key-title") |> Floki.text() == "Copy your key"
    assert Floki.attribute(doc, "#key-value", "phx-update") == ["ignore"]
    assert doc |> Floki.attribute("#key > button", "phx-click") |> hd() =~ "saved"

    refute view |> element("#create") |> render_click() =~ "s3cret"
    assert_push_event(view, "lantern:secret", %{id: "key", value: "s3cret"})
  end
end
