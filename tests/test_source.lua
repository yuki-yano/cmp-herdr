local Source = require('cmp_herdr.source')
local helpers = require('tests.helpers')

local eq = helpers.eq
local new_set = MiniTest.new_set

local function pane_outputs()
  return {
    {
      pane = { pane_id = 'w1:p2', label = 'shell' },
      text = 'alpha alphabet src/main.lua',
    },
  }
end

local function request(query)
  return {
    offset = 1,
    option = {
      cache_ttl_ms = 1000,
    },
    context = {
      cursor_before_line = query,
    },
  }
end

local T = new_set({
  hooks = {
    pre_case = function()
      vim.env.HERDR_PANE_ID = 'w1:p1'
      vim.env.HERDR_WORKSPACE_ID = 'w1'
      vim.env.HERDR_TAB_ID = 'w1:t1'
    end,
  },
})

T['returns cmp items and reuses the catalog until cache expiry'] = function()
  local clock = 100
  local collect_count = 0
  local source = Source.new({
    clock = function()
      return clock
    end,
    client_factory = function()
      return {
        collect = function(_, callback)
          collect_count = collect_count + 1
          callback(pane_outputs())
        end,
      }
    end,
  })

  local first
  source:complete(request('alp'), function(response)
    first = response
  end)
  eq(first.isIncomplete, false)
  eq(helpers.find_item(first.items, 'alpha') ~= nil, true)

  local second
  source:complete(request('src'), function(response)
    second = response
  end)
  eq(helpers.find_item(second.items, 'src/main.lua') ~= nil, true)
  eq(collect_count, 1)

  clock = 1101
  source:complete(request('alp'), function() end)
  eq(collect_count, 2)
end

T['coalesces concurrent requests for the same pane snapshot'] = function()
  local finish_collect
  local collect_count = 0
  local source = Source.new({
    clock = function()
      return 100
    end,
    client_factory = function()
      return {
        collect = function(_, callback)
          collect_count = collect_count + 1
          finish_collect = callback
        end,
      }
    end,
  })

  local first
  local second
  source:complete(request('alp'), function(response)
    first = response
  end)
  source:complete(request('src'), function(response)
    second = response
  end)

  eq(collect_count, 1)
  eq(first, nil)
  eq(second, nil)

  finish_collect(pane_outputs())
  eq(helpers.find_item(first.items, 'alpha') ~= nil, true)
  eq(helpers.find_item(second.items, 'src/main.lua') ~= nil, true)
end

T['cache_ttl_ms zero disables cache reuse'] = function()
  local collect_count = 0
  local source = Source.new({
    client_factory = function()
      return {
        collect = function(_, callback)
          collect_count = collect_count + 1
          callback(pane_outputs())
        end,
      }
    end,
  })
  local params = request('alp')
  params.option.cache_ttl_ms = 0

  source:complete(params, function() end)
  source:complete(params, function() end)
  eq(collect_count, 2)
end

return T
