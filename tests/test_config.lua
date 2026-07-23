local config = require('cmp_herdr.config')
local helpers = require('tests.helpers')

local eq = helpers.eq
local new_set = MiniTest.new_set

local T = new_set()

T['merges nested defaults without mutating them'] = function()
  local first = config.resolve({ scope = 'all', trigger_characters = { '/' } })
  local second = config.resolve()

  eq(first.scope, 'all')
  eq(first.trigger_characters, { '/' })
  eq(second.scope, 'workspace')
  eq(#second.trigger_characters > 1, true)
end

T['rejects invalid source options'] = function()
  local ok, message = pcall(config.resolve, { scope = 'session' })
  eq(ok, false)
  helpers.expect.match(message, 'scope')

  ok, message = pcall(config.resolve, { max_items = 0 })
  eq(ok, false)
  helpers.expect.match(message, 'max_items')
end

return T
