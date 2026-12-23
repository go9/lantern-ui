# The rubric, as commands

Each script prints one line per item, with the evidence and `yes` or `no`. Items that are not
here are judged by reading. Run `mix deps.get && npm ci` first, and set `CHROME_PATH` to a
Chromium browser if it is not `/usr/bin/google-chrome`.

One component, under a minute, against the demo site at the URL you give:

    rubric/grade.sh button http://localhost:4071

The name is the file in `lib/lantern_ui/components/`. `rubric/demo.sh <folder>` serves the demo
with this copy of the library on port 4071. Without a URL the public demo is used.

| Prints | Script |
|---|---|
| Q1, Q2, Q3, Q5, Q12 | `check.exs`, from the source |
| Q10, Q11 | `measure.exs`, bytes in the page and per change |
| G1 to G4, Q9 | `facts.exs`, which also breaks the component on purpose and runs its tests |
| G4 (axe), Q6, Q7, Q8 | `shots.mjs`, in a browser at 390 px, light and dark |
| Q4 | `mix test test/lantern_ui/doc_examples_test.exs` |

The whole project. CI runs all of these:

| Item | Command |
|---|---|
| GA1, A1, A2, A3 | `node rubric/install.mjs` follows the README in a new Phoenix app. It also measures how much JavaScript that adds (A4) |
| GA2, A12 | `mix test test/lantern_ui/package_test.exs` |
| GA3 | the `test` job in `.github/workflows/ci.yml` |
| A4 | `rubric/size.sh` |
| A5 | `node rubric/axe_all.mjs http://localhost:4071` |
| A6 | `node test/qa/patch.mjs`, see `test/qa/README.md` |
| A10 | `MIX_ENV=test mix run rubric/bench.exs` |

What fails today is listed in `test/known_failures/`. Fix something and delete its line. CI
refuses new lines.
