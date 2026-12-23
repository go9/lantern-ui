# LanternUI.Agent

A port of [Beautiful UI](https://github.com/slev12397/beautiful-ui) at `d89776f`. Shape, spacing, type and motion come from there, colors from Lantern's tokens.

## Add a component

`loading_state` is the small example, `thinking` the full one. For `task_rows`:

1. `lib/lantern_ui/agent/task_rows.ex`, a module `LanternUI.Agent.TaskRows`, and its line in `lib/lantern_ui/agent.ex`. The server owns data and state; no attribute replays a demo. A function name must be new in all of Lantern.
2. `assets/agent/task_rows.css`, imported in `index.css` with `layer(components)`. Classes start with `lui-agent-task-rows`. `lui-agent-rail` and `lui-agent-bubble` belong to Lantern's main CSS.
3. A hook only if CSS cannot do it: `export const LanternAgentTaskRows` in `task_rows.js`, and a line in `index.js`, which loads it when a page first shows one.
4. Tests in `test/lantern_ui/agent/`, `aria_conformance_test.exs`, `generated_id_test.exs` and `test/js/`; a scenario in `rubric/measure.exs`.
5. In lantern-demo: `examples/agent/task_rows.ex` (`script` plays it, with a Replay button) and a preview in `examples/previews.ex`. The sidebar has the page already.
6. `npm run build` and `mix lantern.llms`, then `rubric/grade.sh task_rows http://localhost:4001`. When `priv/static` conflicts in a merge, build it again.

## What is there

| Need | Use |
|---|---|
| Something is going on | `<.shimmer>` |
| A name or a value in a sentence | `<.entity_chip>`, `<.pill>` |
| A status on its own | `<.pill dot>` |
| A clock | `Parts.timer`; `Parts.clock/2` when it has stopped |
| How long it takes, then how long it took | `<.relative_time format="elapsed">`; `Parts.elapsed` where the original shows a clock (`1:05`) |
| Fold open, or glide to a new height | `Parts.reveal`, with `Parts.toggle/1` on its button |
| Text that types itself | `Parts.stream_text` |
| Highlight that glides between rows | `Parts.glide`; `moveMark` in a hook with its own keys |
| Two to four choices in a pill | `Parts.segments` |
| Progress ring | `<.progress shape="ring" size="sm" class="lui-agent-ring">` |
| A card | class `lui-agent-card` |
| A pill button | `<.button size="sm" class="lui-agent-btn">`: primary is `solid`, secondary `outline`, ghost `surface`, quiet `ghost` |
| An icon button | `<.button size="icon-sm" variant="ghost">` |
| A menu, popover or tooltip | Lantern's own. `class="lui-agent-menu"` on a `dropdown` or `select` lets the highlight glide. |
| Copy a text | `Parts.copy`. It copies `data-lui-copy` of the element if there is one. |
| A button whose width glides when its text changes | hook `LanternAgentWidth` on an element around it, or `glideWidth` in a hook of your own |
| A timer in a hook | `every(ms, fn)`: rests while the tab is hidden; compute from the clock, stop it in `destroyed()` |

## Tokens

| Original | Here |
|---|---|
| `ink`, `ink-2` | `--lantern-fg`, `--lantern-fg-muted` |
| `ink-3` | `--lantern-fg-subtle` for text (the same as muted in the preset), `--lui-agent-mark` for icons |
| `page`, `canvas`, `surface`, `field` | `--lantern-surface`, `-chrome`, `-surface-raised`, `-surface-sunken` |
| `inset`, `hover`, `hover-2` | `--lui-agent-inset`, `--lantern-surface-hover`, `--lui-agent-hover-strong` |
| `line`, `line-strong` | `--lantern-border`, `--lantern-border-strong` |
| `accent`, `green`, `orange`, `red` | `--lantern-accent`, `-success`, `-warning`, `-danger` for text; `--lui-agent-…` for dots and bars |
| `tooltip-*` | `--lui-agent-dark`, `-dark-fg`, `-dark-muted` |
| `shadow-*` | `--lui-agent-shadow-hairline`, `-button`, `-card`, `-raised`, `-overlay`, `-field` |

Radii, padding, type sizes, curves and shared keyframes are in `base.css`, with the one rule for reduced motion.

## Easy to miss

- A patch must not restart anything. Give ids with `Shared.put_id`, let the hook compare before it starts over, and protect what it writes with `JS.ignore_attributes`.
- Words of the component itself go through `Shared.translate`, and an attribute for one is `nil` by default. A hook gets its words in a `data-` attribute. `translate_test.exs` finds the ones you forgot.
- `role="status"` says a new state once. Streamed words, clocks and steps stay outside it, and it does not work inside a button.
- The original's grey and colored text fails 4.5:1. Use the text tokens, and measure hover and pressed too: `fg-subtle` is too weak on `--lui-agent-hover-strong`, and `danger` on a hovered row in dark.
