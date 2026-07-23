# cmp-herdr

An [nvim-cmp](https://github.com/hrsh7th/nvim-cmp) source that completes words, symbols, paths, and URLs
from other [Herdr](https://herdr.dev/) panes.

`cmp-herdr` is designed around Herdr's workspace model instead of treating it as a tmux-compatible screen
scraper. It resolves the calling pane through Herdr, reads nearby pane output with the official CLI, and ranks
deduplicated candidates by prefix match, frequency, and recency.

## Features

- Reads other panes from the current Herdr workspace by default
- Optional current-tab or all-workspace scope
- Uses `recent-unwrapped` output so soft-wrapped paths and URLs stay intact
- Preserves structured candidates such as `src/main.lua`, `https://herdr.dev/docs`, and `foo::bar`
- Also extracts identifier components from structured candidates
- Shows the pane labels or agent names that supplied each candidate
- Limits pane reads and runs them concurrently
- Reuses short-lived pane snapshots while the completion menu is refined
- Coalesces concurrent completion requests for the same snapshot
- Tolerates individual panes disappearing during collection
- Never invokes a shell; pane IDs are passed as process arguments

## Requirements

- Neovim 0.10 or later
- [nvim-cmp](https://github.com/hrsh7th/nvim-cmp)
- Herdr 0.7.5 or later
- Neovim running inside a Herdr pane

Older Herdr CLI formats are not supported.

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  'yuki-yano/cmp-herdr',
  dependencies = {
    'hrsh7th/nvim-cmp',
  },
}
```

Add the source to `nvim-cmp`:

```lua
local cmp = require('cmp')

cmp.setup({
  sources = cmp.config.sources({
    { name = 'herdr' },
    { name = 'buffer' },
  }),
})
```

The source registers itself. Calling `setup()` is only necessary when changing defaults.

## Configuration

```lua
require('cmp_herdr').setup({
  -- Herdr executable. nil uses HERDR_BIN_PATH, then "herdr".
  command = nil,

  -- "workspace", "tab", or "all".
  scope = 'workspace',

  -- The Neovim pane is excluded because buffer completion already covers it.
  include_current = false,

  -- Herdr pane-read source.
  read_source = 'recent-unwrapped',
  lines = 200,

  -- Bound the work performed for one snapshot.
  max_panes = 12,
  max_concurrency = 4,
  max_items = 200,
  timeout_ms = 1500,

  -- Reuse extracted candidates while the user types.
  -- Set to 0 to disable caching.
  cache_ttl_ms = 1000,

  min_token_length = 3,
  token_pattern = [[\%(\k\|[./:@~%+?#=&-]\)\+]],
  keyword_pattern = [[\%(\k\|[./:@~%+?#=&-]\)\+]],
  trigger_characters = { '.', '/', ':', '@', '~', '-', '?' },
  label = '[herdr]',

  -- Optional final pane selector. Returning false excludes the pane.
  pane_filter = function(pane)
    return pane.agent_status ~= 'working'
  end,
})
```

Options can instead be placed on a specific source. Source-local options override `setup()` options:

```lua
require('cmp').setup({
  sources = {
    {
      name = 'herdr',
      keyword_length = 3,
      option = {
        scope = 'tab',
        lines = 120,
      },
    },
  },
})
```

### Scope

- `workspace` reads other panes in the current Herdr workspace.
- `tab` reads other panes in the current tab.
- `all` reads panes across every workspace in the running Herdr session.

The plugin runs `herdr pane current --current` before listing panes. This is intentional: Herdr keeps the
launch-time environment variables after a pane move, while `--current` resolves the pane's live workspace and tab.

### Ranking

Candidates containing the current input are returned. Prefix matches come first, followed by occurrence count and
the most recent occurrence in the captured output. nvim-cmp still applies its configured comparators afterward.

### Cache

The cache stores an extracted pane snapshot, not the filtered completion list. Typing another character therefore
does not spawn another group of Herdr processes during the TTL. Call `require('cmp_herdr').clear_cache()` when an
immediate refresh is needed.

## Troubleshooting

Run:

```vim
:checkhealth cmp-herdr
```

The source deliberately stays unavailable outside Herdr. Inside a Herdr pane, ensure `HERDR_PANE_ID` is present and
that `herdr pane current --current` succeeds.

## Development

Install pinned test dependencies:

```sh
make deps
```

Run the headless Neovim test suite:

```sh
make test
```

Format or check Lua files:

```sh
make format
make format-check
```

## License

MIT. See [LICENSE](./LICENSE).
