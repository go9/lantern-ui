# Speed

What made one large LiveView app quick, with what each rule gained there. Times are from a click to the page on screen, medians on one busy laptop with that app's data; "live" means its production server. Your numbers will differ, the order will not: fewer queries first, then less HTML, then what comes later.

| Page of that app | Complete, before | After |
|---|---|---|
| overview with numbers | 693 ms | 98 ms |
| long list with tabs | 1,745 ms | 159 ms |
| one record | 693 ms | 259 ms |
| dashboard with a chart | 1,058 ms | 601 ms |

Overview and dashboard show their frame 16 to 40 ms later than before, because quick data now comes with it.

## 1. One `live_session` for the app

**When:** pages with the same sign-in and the same frame.

`navigate` inside one `live_session` keeps the connection, the menu and its scroll position. Between two sessions, or with `href`, the browser loads everything again.

```elixir
live_session :app, on_mount: MyAppWeb.Guard do
  live "/orders", OrdersLive
  live "/settings", SettingsLive
end
```

The `on_mount` runs again at each move, so permission is still checked. Keep it to a few queries, because every click waits for it. There: 19 before, 4 after.

## 2. A tab filters what is there

**When:** the page already holds all rows, up to a few hundred short ones. Longer lists filter in the database.

Read in `mount/3`, filter in `handle_params/3`. Read again after a change, not at each click.

```elixir
def mount(_params, _session, socket), do: {:ok, assign(socket, :all, Skills.list())}

def handle_params(params, _uri, socket) do
  {:noreply, assign(socket, :rows, Enum.filter(socket.assigns.all, &in_tab?(&1, params["tab"])))}
end
```

Tab: 206 to 14 ms, 236 to 4 queries. Live: 870 to about 55 ms. The price: a tab does not show what somebody else changed since the page opened.

## 3. One more row is not one more query

**When:** always. `preload`, a join, or one query with `where: x.id in ^ids`. Do not select long texts that the page does not show.

Keep it so with a test:

```elixir
defp queries(fun) do
  me = self()
  ref = make_ref()
  :telemetry.attach(ref, [:my_app, :repo, :query], fn _, _, _, _ -> send(me, ref) end, nil)
  fun.()
  :telemetry.detach(ref)
  count(ref, 0)
end

defp count(ref, n) do
  receive do
    ^ref -> count(ref, n + 1)
  after
    0 -> n
  end
end
```

Count with 1 row and with 10 rows, and compare. Run this test with `async: false`, because it counts the queries of every process.

A page with about 90 entries: 783 to 54 queries.

## 4. Draw a large closed part when it opens

**When:** a closed panel, menu or tab with hundreds of elements. A small one stays in the page and opens in the browser.

```heex
<.button phx-click="show_all">Show all {@count}</.button>
<.list_row :for={r <- if(@all?, do: @all, else: [])} title={r.name} />
```

The same page: 12,173 to 1,489 elements. With rule 3, 1,159 to about 55 ms. The price: opening the largest part takes about 0.4 s.

## 5. Slow data comes after the page, quick data with it

**When:** a read takes longer than about 50 ms. A quicker one belongs in the first answer: grey bars that flash for 30 ms are worse than none.

Each slow part has its own `assign_async` and its own skeleton, so one slow part does not hold the others, and one that fails says so in its place.

```heex
<.async_result :let={spend} assign={@spend}>
  <:loading><.skeleton class="h-24" /></:loading>
  <:failed>Could not load the spend.</:failed>
  <.stat_card label="Spend" value={spend} />
</.async_result>
```

`skeleton` holds its place at once and is seen after 150 ms (from 0.13), so you need no timer.

## 6. No page waits for another service

**When:** prices, exchange rates, a status, a model list: anything over HTTP. Read it when the app starts and refresh it in a process of its own. The page takes what is there and says so when nothing is.

The first page after a deploy: 3,159 to 88 ms. A page with numbers: 1,932 to 14 ms. Both had waited for a price list of 17 MB.

## 7. Everybody shares an answer that is equal for all

**When:** numbers in the menu, totals, anything that open pages read again on a timer. A short-lived cache such as Cachex runs one read for each key, and the others wait for it.

```elixir
Cachex.fetch(:shared, {:open_orders, org.id}, fn ->
  {:commit, Orders.count_open(org.id), expire: :timer.seconds(30)}
end)
```

- What depends on the person goes in the key.
- Never cache what a person may do. Ask the database each time.
- Put a time limit on the read. One that hangs would hold everybody.
- Do not call the cache inside a read that the cache runs: two of them can wait for each other.

Ten open tabs of the overview had sent 103,481 queries a minute. After it, 100 open tabs send 1.24 times what one tab sends. Totals over a million rows took 4.8 to 6.5 s for each open page, every 30 s; now it is one read in two minutes.

## 8. Nothing moves when data arrives

**When:** every part that comes later.

- The title, the buttons and the columns are there from the start.
- A skeleton has the height of what replaces it, with as many rows when you know the count.
- A part that may turn out empty does not hold a place and then fold. Decide with the page if it shows, or put it last.
- Where a short tab follows a long one, `scrollbar-gutter: stable` on the element that scrolls keeps the page from moving sideways.

With 40 ms of network and each late read 300 ms slower, 12 of 57 pages moved, by up to 609 px. After it, none did.

## 9. Measure like this

1. Slow it down first: `liveSocket.enableLatencySim(80)` in the browser's console, and a real amount of data. On an empty database everything is quick.
2. Compare the old and the new code on the same machine, in turns, and take the median of several rounds.
3. Write down two times: the first picture and the complete page. A change can make one better and the other worse.
4. Count queries and elements as well. They do not depend on how busy the machine is.

## What we left out

- **Compressing the socket:** less to send, 110 to 16 KB for a page, but about 290 KB more memory for each open connection. It can also leak a secret that shares a page with text from strangers.
- **Opening a link when the mouse goes down:** 50 to 80 ms sooner, but such a link cannot be dragged, and sliding off it still opens the page. If you do it, only in the side menu.
