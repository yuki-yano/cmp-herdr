local candidates = require('cmp_herdr.candidates')
local config = require('cmp_herdr.config')
local helpers = require('tests.helpers')

local eq = helpers.eq
local new_set = MiniTest.new_set

local T = new_set()

T['extracts structured tokens and ranks prefix, frequency, then recency'] = function()
  local options = config.resolve({
    max_items = 20,
    min_token_length = 3,
  })
  local catalog = candidates.build({
    {
      pane = { pane_id = 'w1:p2', label = 'shell' },
      text = 'alpha src/main.rs https://herdr.dev/docs/cli-reference.\nalpha beta',
    },
    {
      pane = { pane_id = 'w1:p3', display_agent = 'reviewer' },
      text = 'alphabet alpha src/main.rs',
    },
  }, options)

  local alpha_items = candidates.complete(catalog, 'alp', options)
  eq(alpha_items[1].label, 'alpha')
  eq(alpha_items[2].label, 'alphabet')

  local path = helpers.find_item(candidates.complete(catalog, 'src', options), 'src/main.rs')
  eq(path ~= nil, true)
  eq(path.detail, 'Herdr · reviewer, shell')

  local url = helpers.find_item(candidates.complete(catalog, 'herdr', options), 'https://herdr.dev/docs/cli-reference')
  eq(url ~= nil, true)
end

T['excludes exact input, pure numbers, short tokens, and honors max_items'] = function()
  local options = config.resolve({
    max_items = 2,
    min_token_length = 3,
  })
  local catalog = candidates.build({
    {
      pane = { pane_id = 'w1:p2' },
      text = 'alpha alphabet alpine 12345 an',
    },
  }, options)

  local items = candidates.complete(catalog, 'alpha', options)
  eq(helpers.labels(items), { 'alphabet' })
  eq(catalog['12345'], nil)
  eq(catalog.an, nil)

  local limited = candidates.complete(catalog, 'al', options)
  eq(#limited, 2)
end

T['uses newest spelling while matching case-insensitively'] = function()
  local options = config.resolve()
  local catalog = candidates.build({
    {
      pane = { pane_id = 'w1:p2' },
      text = 'foobar FooBar',
    },
  }, options)

  local items = candidates.complete(catalog, 'foo', options)
  eq(items[1].label, 'FooBar')
  eq(items[1].filterText, 'FooBar')
end

return T
