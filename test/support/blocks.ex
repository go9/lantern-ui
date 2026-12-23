defmodule LanternUI.Blocks do
  @moduledoc false
  use Phoenix.Component
  # `app_shell/1` is this module's own embedded template below, so drop the
  # Layout import and call it fully qualified inside that template. Hosts with
  # plain `use LanternUI` write `<.app_shell>` (see docs/recipes.md).
  use LanternUI, except: [app_shell: 1]

  @names ~w(
    app_shell
    dashboard
    index
    detail
    settings
    form
    login
    destructive
  )a

  embed_templates("blocks/*")

  def names, do: @names

  def fixture_assigns do
    %{
      shell_crumbs: [%{label: "Acme", navigate: "/"}],
      detail_crumbs: [%{label: "Tickets", navigate: "/tickets"}],
      form_crumbs: [%{label: "Tickets", navigate: "/tickets"}],
      panel_open: true,
      ticket: %{
        title: "Visible progress ring",
        identifier: "#241",
        body: "Extract the ring from flicker so 7/19 stays visible on the hub.",
        status: "in_progress",
        priority: "high",
        tag: "ui",
        completed: 7,
        scope: 19
      },
      tickets: [
        %{
          id: 241,
          title: "Visible progress ring",
          identifier: "#241",
          parent: "Dense primitives",
          href: "/tickets/241",
          status: "in_progress",
          tag: "ui",
          date: "Sep 3",
          selected: false
        },
        %{
          id: 240,
          title: "Extract eight primitives",
          identifier: "#240",
          parent: nil,
          href: "/tickets/240",
          status: "todo",
          tag: "hex",
          date: "Sep 2",
          selected: false
        },
        %{
          id: 239,
          title: "Hub dashboard grouping",
          identifier: "#239",
          parent: nil,
          href: "/tickets/239",
          status: "done",
          tag: "ui",
          date: "Aug 28",
          selected: false
        }
      ],
      meta: %{params: %{}, current_page: 2, total_pages: 3, page_size: 10, total_count: 24},
      stats: [
        %{label: "Open tickets", value: "128", subtitle: "+12 this week"},
        %{label: "In progress", value: "34", subtitle: "8 owners"},
        %{label: "Merged today", value: "19", subtitle: "across 4 repos"},
        %{label: "P95 review lag", value: "3.2h", subtitle: "-0.4h vs last week"}
      ],
      series: [
        %{
          label: "Merged",
          points:
            for {count, day} <-
                  Enum.with_index([4, 7, 5, 9, 12, 8, 11, 14, 10, 13, 16, 12, 15, 19]) do
              %{x: Date.add(~D[2026-09-20], day), y: count}
            end
        }
      ],
      activity: [
        %{
          identifier: "#241",
          title: "Visible progress ring",
          href: "/tickets/241",
          status: "in_progress",
          date: "2h ago"
        },
        %{
          identifier: "#240",
          title: "Extract eight primitives",
          href: "/tickets/240",
          status: "todo",
          date: "5h ago"
        },
        %{
          identifier: "#239",
          title: "Hub dashboard grouping",
          href: "/tickets/239",
          status: "done",
          date: "1d ago"
        }
      ]
    }
  end
end
