local helpers = require('tests.helpers')
local process = require('cmp_herdr.process')

local eq = helpers.eq
local new_set = MiniTest.new_set

local T = new_set()

T['captures stdout without invoking a shell'] = function()
  local result
  process.run('printf', { '%s', 'hello' }, 1000, function(value)
    result = value
  end)

  eq(
    vim.wait(2000, function()
      return result ~= nil
    end),
    true
  )
  eq(result.code, 0)
  eq(result.stdout, 'hello')
end

T['returns a timeout result and terminates a slow process'] = function()
  local result
  process.run('sleep', { '1' }, 10, function(value)
    result = value
  end)

  eq(
    vim.wait(2000, function()
      return result ~= nil
    end),
    true
  )
  eq(result.code, 124)
  eq(result.timed_out, true)
  helpers.expect.match(result.stderr, 'timed out')
end

T['reports a missing executable asynchronously'] = function()
  local result
  process.run('/cmp-herdr/does-not-exist', {}, 1000, function(value)
    result = value
  end)

  eq(
    vim.wait(2000, function()
      return result ~= nil
    end),
    true
  )
  eq(result.code, 127)
end

return T
