defmodule LanternUI.Components.ResultList do
  @moduledoc """
  `result_list/1` is what is known about one thing, one line each: how it went, what it is, and
  who says so. For rows that open or lead somewhere use `list_rows`, and for facts without a
  result `description_list`.
  """
  use Phoenix.Component

  import LanternUI.Components.StatusGlyph

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  The results. What is in the slot stands at the end of the line: a count, or where it comes from.

      <.result_list label="What is known">
        <:result title="Checks" status="done">3 passed</:result>
        <:result title="Tests" status="failed">1 of 214 failed</:result>
        <:result title="Review" status="skipped">none asked for</:result>
        <:result title="Opens in 200 ms" status="done" claimed>the author says</:result>
      </.result_list>

  A filled mark is what somebody checked. With `claimed` it is only said: the mark is open and
  dashed, never green, and a screen reader hears "said" before it.
  """
  attr(:label, :string, required: true, doc: "What the results are about, for screen readers.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :result, required: true, doc: "One line. Its content goes at the end." do
    attr(:title, :string, required: true, doc: "What was looked at.")

    attr(:status, :string,
      values: ~w(done failed skipped working waiting todo),
      doc: "How it went. `todo` without it."
    )

    attr(:claimed, :boolean, doc: "Nobody checked it: somebody only says so.")
  end

  def result_list(assigns) do
    ~H"""
    <ul class={Class.merge(["lui-results", @class])} aria-label={@label} {@rest}>
      <li :for={result <- @result} data-status={result[:status]}>
        <.status_glyph
          status={result[:status] || "todo"}
          claimed={!!result[:claimed]}
          label={mark(result[:status], result[:claimed])}
        />
        <span>{result.title}</span>
        <span :if={result.inner_block}>{render_slot(result)}</span>
      </li>
    </ul>
    """
  end

  defp mark(status, true), do: Shared.translate("said: %{status}", status: mark(status, false))
  defp mark("done", _), do: Shared.translate("done")
  defp mark("failed", _), do: Shared.translate("failed")
  defp mark("skipped", _), do: Shared.translate("skipped")
  defp mark("working", _), do: Shared.translate("working")
  defp mark("waiting", _), do: Shared.translate("waiting")
  defp mark(_, _), do: Shared.translate("not started")
end
