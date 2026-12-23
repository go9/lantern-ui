defmodule LanternUI do
  @moduledoc """
  LanternUI — a dev-tool-native, open-source component system for Phoenix LiveView.

  Server-rendered HEEx/SVG components with thin JS hooks and no React or JS UI
  libraries. Built for embeddable developer tools.

  ## Usage

  Import the whole component set:

      use LanternUI

  or a subset:

      use LanternUI, only: [:charts]
      use LanternUI, except: [:charts]     # drop a module, or `except: [icon: 1]` a function

  Then call components directly in HEEx: `<.button>`, `<.date_time_picker>`,
  `<.time_series_chart .../>`.

  ## Theming

  Components read every value from `--lantern-*` CSS variables, each chained to a
  host token then a hard fallback, so they match a host design system
  automatically and still render standalone via the optional theme + tokens in
  `priv/static/lantern_ui.css` (light/dark + a `data-lantern-density="compact"`
  dev-tool mode). See the README for installation and JS hook setup.

  ## Other languages

  The words that Lantern writes itself, such as "Close" and the names of the months, are English.
  Name a function that gets such a text and returns it in the language of the page:

      config :lantern_ui, :translate, {MyAppWeb.CoreComponents, :translate_ui}

      def translate_ui(text), do: Gettext.gettext(MyAppWeb.Gettext, text)

  `mix gettext.extract` cannot see these texts, so add them yourself: those that
  `LanternUI.Components.DatePicker` lists, and the ones this prints:

      grep -rhoE 'translate\("[^"]+"' deps/lantern_ui/lib | sort -u

  A text that is an attribute, such as `save_label` of `settings_form`, you pass to the component.
  """

  # Registry of importable component groups → module. Grows as components land
  # (Phase 1: :button, :icon, :calendar, :date_picker, …). Keys are what
  # `use LanternUI, only:/except:` filters on.
  @components %{
    charts: LanternUI.Charts,
    button: LanternUI.Components.Button,
    icon: LanternUI.Components.Icon,
    form: LanternUI.Components.Form,
    popover: LanternUI.Components.Popover,
    calendar: LanternUI.Components.Calendar,
    datetime_field: LanternUI.Components.DatetimeField,
    date_picker: LanternUI.Components.DatePicker,
    date_range_popover: LanternUI.Components.DateRangePopover,
    checkbox: LanternUI.Components.Checkbox,
    modal: LanternUI.Components.Modal,
    command: LanternUI.Components.Command,
    alert_dialog: LanternUI.Components.AlertDialog,
    dropdown: LanternUI.Components.Dropdown,
    menu: LanternUI.Components.Menu,
    breadcrumb: LanternUI.Components.Breadcrumb,
    empty_state: LanternUI.Components.EmptyState,
    card: LanternUI.Components.Card,
    media_tile: LanternUI.Components.MediaTile,
    thumbnail: LanternUI.Components.Thumbnail,
    description_list: LanternUI.Components.DescriptionList,
    layout: LanternUI.Components.Layout,
    top_shell: LanternUI.Components.TopShell,
    action_bar: LanternUI.Components.ActionBar,
    badge: LanternUI.Components.Badge,
    provenance_badge: LanternUI.Components.ProvenanceBadge,
    cite_chip: LanternUI.Components.CiteChip,
    host_badge: LanternUI.Components.HostBadge,
    table: LanternUI.Components.Table,
    matrix_table: LanternUI.Components.MatrixTable,
    tabs: LanternUI.Components.Tabs,
    prose: LanternUI.Components.Prose,
    secret_dialog: LanternUI.Components.SecretDialog,
    select: LanternUI.Components.Select,
    pagination: LanternUI.Components.Pagination,
    data_table: LanternUI.Components.DataTable,
    stat: LanternUI.Components.Stat,
    funnel_line: LanternUI.Components.FunnelLine,
    switch: LanternUI.Components.Switch,
    slider: LanternUI.Components.Slider,
    radio: LanternUI.Components.Radio,
    textarea: LanternUI.Components.Textarea,
    editable: LanternUI.Components.Editable,
    color_input: LanternUI.Components.ColorInput,
    alert: LanternUI.Components.Alert,
    autocomplete: LanternUI.Components.Autocomplete,
    separator: LanternUI.Components.Separator,
    tooltip: LanternUI.Components.Tooltip,
    toast: LanternUI.Components.Toast,
    theme: LanternUI.Components.Theme,
    timeline: LanternUI.Components.Timeline,
    waterfall: LanternUI.Components.Waterfall,
    log_view: LanternUI.Components.LogView,
    resource_list: LanternUI.Components.ResourceList,
    sheet: LanternUI.Components.Sheet,
    navlist: LanternUI.Components.Navlist,
    settings: LanternUI.Components.Settings,
    page: LanternUI.Components.Page,
    loading: LanternUI.Components.Loading,
    list_row: LanternUI.Components.ListRow,
    inspector: LanternUI.Components.Inspector,
    icon_button: LanternUI.Components.IconButton,
    segmented: LanternUI.Components.Segmented,
    state_glyph: LanternUI.Components.StateGlyph,
    sortable: LanternUI.Components.Sortable,
    progress_ring: LanternUI.Components.ProgressRing,
    side_panel: LanternUI.Components.SidePanel,
    cockpit_dock: LanternUI.Components.CockpitDock,
    split_pane: LanternUI.Components.SplitPane,
    progress: LanternUI.Components.Progress,
    stage_strip: LanternUI.Components.StageStrip,
    diff_viewer: LanternUI.Components.DiffViewer,
    meter: LanternUI.Components.Meter,
    price_cell: LanternUI.Components.PriceGrid,
    price_cell_group: LanternUI.Components.PriceGrid,
    price_grid: LanternUI.Components.PriceGrid,
    accordion: LanternUI.Components.Accordion,
    skeleton: LanternUI.Components.Skeleton,
    scroll_area: LanternUI.Components.ScrollArea,
    avatar: LanternUI.Components.Avatar,
    message: LanternUI.Components.Message,
    message_scroller: LanternUI.Components.MessageScroller,
    message_scroller_item: LanternUI.Components.MessageScroller,
    kbd: LanternUI.Components.Kbd,
    info_tip: LanternUI.Components.InfoTip,
    status_dot: LanternUI.Components.StatusDot,
    flow_canvas: LanternUI.Components.FlowCanvas,
    topology_svg: LanternUI.Components.TopologySvg,
    tree: LanternUI.Components.Tree,
    status_trail: LanternUI.Components.StatusTrail,
    step_glyph: LanternUI.Components.StepGlyph,
    evidence_badge: LanternUI.Components.EvidenceBadge,
    decision_row: LanternUI.Components.DecisionRow,
    passage: LanternUI.Components.Passage,
    agent_rail: LanternUI.Components.AgentRail,
    relative_time: LanternUI.Components.RelativeTime,
    collapsible: LanternUI.Components.Collapsible,
    copy_button: LanternUI.Components.CopyButton,
    shortcut: LanternUI.Components.Shortcut,
    tags_input: LanternUI.Components.TagsInput,
    activity_feed: LanternUI.Components.ActivityFeed,
    steps: LanternUI.Components.Steps,
    gantt: LanternUI.Components.Gantt,
    file_upload: LanternUI.Components.FileUpload,
    filter_bar: LanternUI.Components.FilterBar,
    toggle_group: LanternUI.Components.ToggleGroup
  }

  @doc false
  def __components__, do: @components

  # Every public component, with those of the optional parts.
  @doc false
  def __all__, do: Map.merge(@components, LanternUI.Agent.__components__())

  @doc """
  Opens a `modal`, `alert_dialog`, `sheet`, `popover`, `select` or `editable` by id, in the browser or from the server.

      <.button phx-click={LanternUI.open_dialog("confirm")}>Open</.button>
      {:noreply, LanternUI.open_dialog(socket, "confirm")}

  """
  def open_dialog(id) when is_binary(id), do: open_dialog(%Phoenix.LiveView.JS{}, id)

  def open_dialog(%Phoenix.LiveView.Socket{} = socket, id),
    do: Phoenix.LiveView.push_event(socket, "lantern:dialog:open", %{id: id})

  def open_dialog(%Phoenix.LiveView.JS{} = js, id),
    do: Phoenix.LiveView.JS.dispatch(js, "lantern:dialog:open", to: "##{id}")

  @doc """
  Closes what `open_dialog` opens, in the browser or from the server.
  """
  def close_dialog(id) when is_binary(id), do: close_dialog(%Phoenix.LiveView.JS{}, id)

  def close_dialog(%Phoenix.LiveView.Socket{} = socket, id),
    do: Phoenix.LiveView.push_event(socket, "lantern:dialog:close", %{id: id})

  def close_dialog(%Phoenix.LiveView.JS{} = js, id),
    do: Phoenix.LiveView.JS.dispatch(js, "lantern:dialog:close", to: "##{id}")

  @doc """
  Shows a secret one time, in the `secret_dialog` with this id.

      {:noreply, LanternUI.show_secret(socket, "new-key", secret)}

  Keep the secret out of the assigns. The dialog has to be on the page, also when this event
  puts it there.
  """
  def show_secret(%Phoenix.LiveView.Socket{} = socket, id, value) when is_binary(value),
    do: Phoenix.LiveView.push_event(socket, "lantern:secret", %{id: id, value: value})

  @doc """
  Empties a field by its id, also while people are in it, and forgets its `draft`.

      {:noreply, socket |> assign(comments: comments) |> LanternUI.clear_field("reply")}

  Without it a field that has the focus keeps its text, because LiveView does not touch it.
  """
  def clear_field(%Phoenix.LiveView.Socket{} = socket, id) when is_binary(id),
    do: Phoenix.LiveView.push_event(socket, "lantern:clear-field", %{id: id})

  @doc """
  Puts a field back to what the page says, by its id. For a `switch` or a `select` that acts at
  once, when the server refuses the change or people cancel it:

      {:error, message} -> {:noreply, socket |> LanternUI.reset_field("public") |> LanternUI.send_toast(:error, message)}

  Without it the choice stays as it is, because nothing changed on the page.
  """
  def reset_field(%Phoenix.LiveView.Socket{} = socket, id) when is_binary(id),
    do: Phoenix.LiveView.push_event(socket, "lantern:reset-field", %{id: id})

  @doc """
  Push a toast notification to a `LanternUI.Components.Toast.toast_group/1`.

  Options include `:title`, `:duration` (milliseconds; `0` is sticky), and
  `:action` as `%{label: "Undo", event: "undo_event"}`. Clicking the action
  pushes the named event to the LiveView and dismisses the toast.
  """
  def send_toast(%Phoenix.LiveView.Socket{} = socket, kind, message, opts \\ []) do
    duration =
      case Keyword.get(opts, :duration) do
        value when is_integer(value) and value >= 0 -> value
        _ -> 4000
      end

    Phoenix.LiveView.push_event(socket, "lantern:toast", %{
      kind: to_string(kind),
      message: message,
      title: opts[:title],
      duration: duration,
      action: opts[:action]
    })
  end

  @doc "Apply persisted runtime theme overrides (see LanternUI.Components.Theme)."
  def set_theme(%Phoenix.LiveView.Socket{} = socket, %{} = config) do
    Phoenix.LiveView.push_event(socket, "lantern:set-theme", config)
  end

  @doc "Clear persisted runtime theme overrides."
  def reset_theme(%Phoenix.LiveView.Socket{} = socket) do
    Phoenix.LiveView.push_event(socket, "lantern:set-theme", %{reset: true})
  end

  defmacro __using__(opts), do: __imports__(@components, opts)

  @doc false
  def __imports__(registry, opts) do
    only = List.wrap(Keyword.get(opts, :only, []))
    except = List.wrap(Keyword.get(opts, :except, []))

    # `only:`/`except:` accept BOTH component-key atoms (e.g. `:charts`) and
    # `function: arity` pairs (e.g. `[icon: 1]`). Atoms filter
    # whole component modules; function pairs filter individual imports — so a
    # host can drop just one colliding function (`use LanternUI, except: [icon: 1]`).
    {only_keys, only_funs} = Enum.split_with(only, &is_atom/1)
    {except_keys, except_funs} = Enum.split_with(except, &is_atom/1)

    for {_key, module} <- filter_components(registry, only_keys, except_keys) do
      components = LanternUI.__component_imports__(module)
      mod_only = Enum.filter(only_funs, &(&1 in components))
      mod_except = Enum.filter(except_funs, &(&1 in components))

      cond do
        only_funs != [] and mod_only == [] ->
          # host asked to import specific functions, none live in this module
          nil

        only_funs != [] ->
          quote do: import(unquote(module), only: unquote(mod_only))

        mod_except != [] ->
          quote do: import(unquote(module), except: unquote(mod_except))

        true ->
          quote do: import(unquote(module), only: unquote(components))
      end
    end
  end

  @doc false
  def __component_imports__(module) do
    module.__components__()
    |> Enum.filter(fn {_name, metadata} -> metadata.kind == :def end)
    |> Enum.map(fn {name, _metadata} -> {name, 1} end)
    |> Enum.filter(&(&1 in module.__info__(:functions)))
    |> Enum.sort()
  end

  @doc false
  def __filter_components__(only_keys, except_keys),
    do: filter_components(@components, only_keys, except_keys)

  defp filter_components(registry, only_keys, except_keys) do
    registry
    |> Enum.filter(fn {key, _module} ->
      cond do
        only_keys != [] -> key in only_keys
        except_keys != [] -> key not in except_keys
        true -> true
      end
    end)
  end
end
