defmodule LanternUI.MoneyInputTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Form
  alias LanternUI.Money

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "<.input type=\"money\">" do
    test "renders a grouped text input with the hook, numeric keyboard and a $ prefix" do
      html =
        render(fn assigns ->
          ~H"""
          <Form.input type="money" name="amount" value={4_000_000} label="Amount" />
          """
        end)

      assert html =~ ~s(type="text")
      assert html =~ ~s(value="4,000,000")
      assert html =~ ~s(name="amount")
      assert html =~ ~s(phx-hook="LanternMoney")
      assert html =~ ~s(inputmode="numeric")
      assert html =~ ~s(autocomplete="off")
      assert html =~ ~s(data-separator=",")
      assert html =~ ~s(<span class="lui-inner-affix">$</span>)
      refute html =~ ~s(type="hidden")
      refute html =~ "data-raw"
    end

    test "decimals, locale, max digits and currency reach the input" do
      html =
        render(fn assigns ->
          ~H"""
          <Form.input
            type="money"
            id="price"
            name="price"
            value="1234567,5"
            decimals={2}
            separator="."
            decimal_mark=","
            max_digits={9}
            currency="€"
          />
          """
        end)

      assert html =~ ~s(value="1.234.567,5")
      assert html =~ ~s(inputmode="decimal")
      assert html =~ ~s(data-decimals="2")
      assert html =~ ~s(data-decimal-mark=",")
      assert html =~ ~s(data-max-digits="9")
      assert html =~ ~s(<span class="lui-inner-affix">€</span>)
    end

    test "currency={false} drops the prefix; other input types never get one" do
      html =
        render(fn assigns ->
          ~H"""
          <Form.input type="money" name="a" value="" currency={false} />
          <Form.input type="text" name="b" value="" />
          """
        end)

      refute html =~ "lui-inner-affix"
    end

    test "a field re-renders the submitted formatted string, with errors and disabled" do
      form =
        to_form(%{"amount" => "40,000"},
          as: :deal,
          errors: [amount: {"must be less than %{n}", [n: 10]}],
          action: :validate
        )

      html =
        render(
          fn assigns ->
            ~H"""
            <Form.input field={@form[:amount]} type="money" label="Amount" disabled />
            """
          end,
          %{form: form}
        )

      assert html =~ ~s(id="deal_amount")
      assert html =~ ~s(name="deal[amount]")
      assert html =~ ~s(value="40,000")
      assert html =~ ~s(aria-invalid="true")
      assert html =~ "must be less than 10"
      assert html =~ "disabled"
    end

    test "submit=\"raw\" adds a hidden input after the visible one, under the same name" do
      html =
        render(fn assigns ->
          ~H"""
          <Form.input type="money" id="amt" name="amount" value="40,000" submit="raw" />
          """
        end)

      assert html =~ "data-raw"

      assert [_, hidden] =
               Regex.run(~r/<input[^>]*type="hidden"[^>]*>/, html) |> then(&[nil | &1])

      assert hidden =~ ~s(name="amount")
      assert hidden =~ ~s(value="40000")

      {visible_at, _} = :binary.match(html, ~s(phx-hook="LanternMoney"))
      {hidden_at, _} = :binary.match(html, ~s(type="hidden"))
      assert visible_at < hidden_at, "the hidden input must come last so Plug keeps it"

      # The contract the order buys: a repeated name keeps the last value.
      assert Plug.Conn.Query.decode("amount=40%2C000&amount=40000") == %{"amount" => "40000"}
    end

    test "an empty amount posts an empty raw value, so the name is always sent" do
      html =
        render(fn assigns ->
          ~H"""
          <Form.input type="money" name="amount" submit="raw" disabled />
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.attribute(doc, "input[type=hidden]", "value") == [""]
      assert length(Floki.attribute(doc, "input", "disabled")) == 2
    end
  end

  describe "LanternUI.Money" do
    test "format groups integers, floats and strings" do
      assert Money.format(nil) == ""
      assert Money.format("") == ""
      assert Money.format(0) == "0"
      assert Money.format(999) == "999"
      assert Money.format(4000) == "4,000"
      assert Money.format(40_000) == "40,000"
      assert Money.format(400_000) == "400,000"
      assert Money.format(1_234_567) == "1,234,567"
      assert Money.format("$4,000,000.00") == "4,000,000"
      assert Money.format("007") == "7"
      assert Money.format("000") == "0"
      assert Money.format(1234.5, decimals: 2) == "1,234.50"
      assert Money.format("1234.567", decimals: 2) == "1,234.56"
      assert Money.format("1234.", decimals: 2) == "1,234."
      assert Money.format(".5", decimals: 2) == "0.5"
      assert Money.format(1_000_000, separator: " ") == "1 000 000"
      assert Money.format("12345", max_digits: 3) == "123"
    end

    test "parse returns the plain number string Ecto casts" do
      assert Money.parse("40,000") == "40000"
      assert Money.parse("$4,000,000.00") == "4000000"
      assert Money.parse("$4,000,000.50", decimals: 2) == "4000000.50"
      assert Money.parse("1.234,5", separator: ".", decimal_mark: ",", decimals: 2) == "1234.5"
      assert Money.parse("1,234.", decimals: 2) == "1234"
      assert Money.parse("") == nil
      assert Money.parse(nil) == nil
      assert Money.parse("$") == nil
    end

    test "separator and decimal mark must differ" do
      assert_raise ArgumentError, fn -> Money.format("1", separator: ".") end
    end
  end
end
