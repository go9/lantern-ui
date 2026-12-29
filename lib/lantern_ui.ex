defmodule LanternUI do
  @moduledoc """
  Components for whole Phoenix LiveView apps: forms, tables, overlays, charts and page layout, and
  in `LanternUI.Agent` the parts of an AI agent.

  They are rendered on the server, with plain CSS and small hooks that load when a page needs them.
  No React, and no Tailwind needed. The README has the install steps.

  ## Usage

  Import the whole component set:

      use LanternUI

  or a subset:

      use LanternUI, only: [:charts]
      use LanternUI, except: [:charts]     # drop a module, or `except: [icon: 1]` a function

  Then call components directly in HEEx: `<.button>`, `<.date_time_picker>`,
  `<.time_series_chart .../>`.

  ## Theming

  Components take every color, size and font from `--lantern-*` CSS variables, light and dark. In an
  app with Tailwind these follow its theme. `data-lantern-density="compact"` on an element makes
  what is inside smaller. See the page on theming.

  ## Other languages

  The words that Lantern writes itself, such as "Close" and the names of the months, are English.
  For another language, name the Gettext module of your app in `config/config.exs`:

      config :lantern_ui, gettext: MyAppWeb.Gettext

  Lantern then shows them in the language of the page, from the domain `lantern_ui`, and the
  errors of a form field from the domain `errors`, where Phoenix has them. All its words are in one
  file. Copy it, make the files of your languages, and translate those:

      cp deps/lantern_ui/priv/gettext/lantern_ui.pot priv/gettext/
      mix gettext.merge priv/gettext --locale de

  Do both again after an update of Lantern, to get the new words.

  An attribute such as `save_label` of `settings_form` replaces one of them in one place.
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
    checkbox: LanternUI.Components.Checkbox,
    field_rows: LanternUI.Components.FieldRows,
    selection_bar: LanternUI.Components.SelectionBar,
    modal: LanternUI.Components.Modal,
    command: LanternUI.Components.Command,
    alert_dialog: LanternUI.Components.AlertDialog,
    dropdown: LanternUI.Components.Dropdown,
    menu: LanternUI.Components.Menu,
    breadcrumb: LanternUI.Components.Breadcrumb,
    empty_state: LanternUI.Components.EmptyState,
    card: LanternUI.Components.Card,
    media_tile: LanternUI.Components.MediaTile,
    post_card: LanternUI.Components.PostCard,
    carousel: LanternUI.Components.Carousel,
    cover: LanternUI.Components.Cover,
    gallery: LanternUI.Components.Gallery,
    picture_wall: LanternUI.Components.PictureWall,
    rise: LanternUI.Components.Rise,
    tilt: LanternUI.Components.Tilt,
    thumbnail: LanternUI.Components.Thumbnail,
    description_list: LanternUI.Components.DescriptionList,
    layout: LanternUI.Components.Layout,
    chat_list: LanternUI.Components.ChatList,
    top_shell: LanternUI.Components.TopShell,
    action_bar: LanternUI.Components.ActionBar,
    badge: LanternUI.Components.Badge,
    host_badge: LanternUI.Components.HostBadge,
    table: LanternUI.Components.Table,
    tabs: LanternUI.Components.Tabs,
    prose: LanternUI.Components.Prose,
    secret_dialog: LanternUI.Components.SecretDialog,
    inline_form: LanternUI.Components.InlineForm,
    select: LanternUI.Components.Select,
    page: LanternUI.Components.Page,
    pagination: LanternUI.Components.Pagination,
    data_table: LanternUI.Components.DataTable,
    stat: LanternUI.Components.Stat,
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
    sheet: LanternUI.Components.Sheet,
    navlist: LanternUI.Components.Navlist,
    toc: LanternUI.Components.Toc,
    settings: LanternUI.Components.Settings,
    loading: LanternUI.Components.Loading,
    list_row: LanternUI.Components.ListRow,
    status_glyph: LanternUI.Components.StatusGlyph,
    sortable: LanternUI.Components.Sortable,
    board: LanternUI.Components.Board,
    side_panel: LanternUI.Components.SidePanel,
    split_pane: LanternUI.Components.SplitPane,
    progress: LanternUI.Components.Progress,
    diff_viewer: LanternUI.Components.DiffViewer,
    meter: LanternUI.Components.Meter,
    price_cell: LanternUI.Components.PriceCell,
    accordion: LanternUI.Components.Accordion,
    skeleton: LanternUI.Components.Skeleton,
    avatar: LanternUI.Components.Avatar,
    message: LanternUI.Components.Message,
    message_scroller: LanternUI.Components.MessageScroller,
    message_scroller_item: LanternUI.Components.MessageScroller,
    kbd: LanternUI.Components.Kbd,
    info_tip: LanternUI.Components.InfoTip,
    browser_storage: LanternUI.Components.BrowserStorage,
    status_dot: LanternUI.Components.StatusDot,
    flow_canvas: LanternUI.Components.FlowCanvas,
    tree: LanternUI.Components.Tree,
    relative_time: LanternUI.Components.RelativeTime,
    diagram: LanternUI.Components.Diagram,
    collapsible: LanternUI.Components.Collapsible,
    copy_button: LanternUI.Components.CopyButton,
    shortcut: LanternUI.Components.Shortcut,
    env_input: LanternUI.Components.EnvInput,
    tags_input: LanternUI.Components.TagsInput,
    activity_feed: LanternUI.Components.ActivityFeed,
    steps: LanternUI.Components.Steps,
    result_list: LanternUI.Components.ResultList,
    gantt: LanternUI.Components.Gantt,
    time_strip: LanternUI.Components.TimeStrip,
    file_upload: LanternUI.Components.FileUpload,
    file_preview: LanternUI.Components.FilePreview,
    filter_bar: LanternUI.Components.FilterBar,
    toggle_group: LanternUI.Components.ToggleGroup
  }

  @doc false
  def __components__, do: @components

  # Every public component, with those of the optional parts.
  @doc false
  def __all__, do: Map.merge(@components, LanternUI.Agent.__components__())

  @doc """
  Opens a `modal`, `alert_dialog`, `sheet`, `popover`, `command`, `select` or `editable` by id, in
  the browser or from the server.

      <.button phx-click={LanternUI.open("confirm")}>Open</.button>
      {:noreply, LanternUI.open(socket, "confirm")}

  """
  def open(id) when is_binary(id), do: open(%Phoenix.LiveView.JS{}, id)

  def open(%Phoenix.LiveView.Socket{} = socket, id),
    do: Phoenix.LiveView.push_event(socket, "lantern:dialog:open", %{id: id})

  def open(%Phoenix.LiveView.JS{} = js, id),
    do: Phoenix.LiveView.JS.dispatch(js, "lantern:dialog:open", to: "##{id}")

  @doc """
  Closes what `open` opens, in the browser or from the server.
  """
  def close(id) when is_binary(id), do: close(%Phoenix.LiveView.JS{}, id)

  def close(%Phoenix.LiveView.Socket{} = socket, id),
    do: Phoenix.LiveView.push_event(socket, "lantern:dialog:close", %{id: id})

  def close(%Phoenix.LiveView.JS{} = js, id),
    do: Phoenix.LiveView.JS.dispatch(js, "lantern:dialog:close", to: "##{id}")

  @doc "The earlier name of `open/1`."
  defdelegate open_dialog(id), to: __MODULE__, as: :open
  @doc "The earlier name of `open/2`."
  defdelegate open_dialog(socket_or_js, id), to: __MODULE__, as: :open
  @doc "The earlier name of `close/1`."
  defdelegate close_dialog(id), to: __MODULE__, as: :close
  @doc "The earlier name of `close/2`."
  defdelegate close_dialog(socket_or_js, id), to: __MODULE__, as: :close

  @doc """
  Shows a secret one time, in the `secret_dialog` or the `inline_secret` with this id.

      {:noreply, LanternUI.show_secret(socket, "new-key", secret)}

  Keep the secret out of the assigns. The component has to be on the page, also when this event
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
  Keeps a value in the browser, for the `browser_storage` on the page with this key. `nil` forgets it.

      {:noreply, LanternUI.store(socket, "news:7", ["a1", "b2"])}

  The value is anything that turns into JSON.
  """
  def store(%Phoenix.LiveView.Socket{} = socket, key, value) when is_binary(key),
    do: Phoenix.LiveView.push_event(socket, "lantern:store", %{key: key, value: value})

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
