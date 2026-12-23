# Rules for the AGENTS.md of an app

`mix lantern.install_skills` puts the part between the markers in the `AGENTS.md` of an app.

<!-- lantern-ui:rules:start -->

## Pages are built with Lantern

**Before you write or change a page, read `.agents/skills/lantern-page/SKILL.md`.** Lantern (`lantern_ui`) is a set of Phoenix LiveView components. No React and no other UI library.

These rules win over what Phoenix wrote in this file about Tailwind, design and `core_components.ex`: here `button`, `input` and `icon` are Lantern's, and nobody writes components by hand for "a unique design".

- Look first: `mix lantern.inventory` writes `COMPONENTS.md`, with the parts of this app and those of Lantern. `mix lantern.inventory button` prints one in full.
- Start a page with `mix lantern.gen.page list Orders`, or `detail`, `settings` or `dashboard`.
- The title of a page is in its header, once: `title` of `page_shell`. Nothing in the body repeats it.
- A list is flat: status is a column and a filter, never a heading above rows. Only rows that the reader pinned get a band, with `group` of `data_table`.
- Tabs switch between views of one thing, and the address holds the open tab. Different things are different pages. What fits on one page has no tabs.
- No `<button>`, `<input>`, `<select>` or `<table>` of your own, no hex, no palette class such as `gray-500`, no `text-[13px]`.
- Done means: `mix lantern.lint` finds nothing, and you looked at the page at 1440 and 390 wide, light and dark.

<!-- lantern-ui:rules:end -->
