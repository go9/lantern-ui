---
name: lantern-page
description: Build or change a page of a Phoenix LiveView app that uses LanternUI (lantern_ui). Use before you write any page, screen, list, table, form, settings page, dashboard, dialog or menu with it, also for a small change to one.
license: MIT
metadata:
  source: https://github.com/go9/lantern-ui
---

# A page with Lantern

## 1. Look first

1. Run `mix lantern.inventory` and read `COMPONENTS.md`: the parts of this app, then those of Lantern.
2. Read [references/pages.md](references/pages.md): which kind of page this is, what to start from, and what to use for what.
3. Open the best page of that kind in this app. It is the example; a new page looks like its sister.
4. No `app_shell` in `Layouts.app`, or the first page with Lantern: do [references/setup.md](references/setup.md) once.

Say in one line which kind of page it is, what you start from, and what is missing.

## 2. Start from a page that works

`mix lantern.gen.page list Orders`, or `detail`, `settings`, `dashboard`: a page with its states and a test. Keep its structure; replace the sample data, the columns and the words, also in the test.

For each part, take the first that fits:

1. a component of this app
2. a component of Lantern: `mix lantern.inventory button card` prints its attributes and slots
3. your own, in `components/` with `attr`, `slot` and `@doc`, never inline in a page. Say why.

## 3. Rules

**One answer each**

- The title of a page is in its header, once: `title` of `page_shell`. Nothing in the body repeats it.
- A list is flat: status is a column and a filter, never a heading above rows. Only rows that the reader pinned get a band, with `group` of `data_table`.
- Tabs switch between views of one thing, and the address holds the open tab. Different things are different pages. What fits on one page has no tabs.

**Look**

- One solid button in each form and each dialog: the one that saves or does it. A page with three `settings_form`s has three, each off until its form changes. Outside a form at most one, for example in an empty state. All others are outline or ghost.
- Page actions go in `actions` of `page_shell`. They are outline, also the main one.
- No card inside a card. Sections of a page are `page_section`, without a box.
- Only tokens: no hex, no palette class such as `gray-500`, no `text-[13px]`. More in [references/look.md](references/look.md).
- Green, orange and red mean something is good, needs attention or is wrong.
- `mix lantern.inventory icon` prints the names of the icons. An icon without a word needs a `label`.

**LiveView**

- Search, filters, sort, page, tab and period live in the address: `patch`, and load in `handle_params`.
- Slow data loads with `assign_async`; the page and its title are there at once.
- Every page has four states: loading, empty, nothing matches, failed with a way to retry.
- Every form has an `id` and a `phx-change`, so LiveView gives back what was typed after a lost connection.
- Opening, closing and copying happen in the browser: `LanternUI.open/1`, `JS`, never a server event that flips an assign.
- `handle_event` checks permission again. A page calls the context; it holds no business rule.

More, with code, in [references/liveview.md](references/liveview.md). A page that is slow, jumps, or shows much data: [references/speed.md](references/speed.md).

## 4. Take away, then look

1. Remove every number, label, title and sentence that says something twice, and every control nobody asked for.
2. Run `mix format`, `mix lantern.lint` and the tests. Run `mix lantern.inventory` if you made a component.
3. Take pictures at 1440 and 390 wide, light and dark, of the page and of its empty state. Look at them beside the example. Fix what is worse.
4. Report: the example, your own parts and why, what you removed, the pictures.
