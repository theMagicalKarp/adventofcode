# adventofcode

Solutions live in `<year>/<day>/` (e.g. `2026/01/`), each solving both parts.
Puzzle inputs (`input*.txt`) are gitignored, per the
[AoC FAQ](https://adventofcode.com/about#faq_copying).

Uses mise [monorepo tasks](https://mise.jdx.dev/tasks/monorepo.html):

- `<year>/mise.toml` pins that year's language (`[tools]`)
- `<year>/<day>/mise.toml` defines that day's `run` and `test` tasks

## Usage

```sh
mise run //2026/01:run            # from the repo root
mise run '//2026/...:test'        # every day's tests in 2026

mise tasks --all                  # list everything
```
