local Client = require('cmp_herdr.client')
local config = require('cmp_herdr.config')
local helpers = require('tests.helpers')

local eq = helpers.eq
local new_set = MiniTest.new_set

local function encode(value)
  return vim.json.encode(value)
end

local function current_response()
  return encode({
    id = 'cli:pane:current',
    result = {
      pane = {
        pane_id = 'actual:p1',
        workspace_id = 'actual',
        tab_id = 'actual:t1',
      },
    },
  })
end

local function list_response()
  return encode({
    id = 'cli:pane:list',
    result = {
      panes = {
        { pane_id = 'actual:p1', workspace_id = 'actual', tab_id = 'actual:t1' },
        { pane_id = 'actual:p2', workspace_id = 'actual', tab_id = 'actual:t1', label = 'shell' },
        { pane_id = 'actual:p3', workspace_id = 'actual', tab_id = 'actual:t2', label = 'agent' },
      },
    },
  })
end

local T = new_set()

T['collect'] = new_set({
  hooks = {
    pre_case = function()
      vim.env.HERDR_PANE_ID = 'stale:p1'
      vim.env.HERDR_WORKSPACE_ID = 'stale'
      vim.env.HERDR_TAB_ID = 'stale:t1'
    end,
  },
})

T['collect']['resolves the current pane, excludes it, and keeps successful reads'] = function()
  local calls = {}
  local runner = function(command, args, timeout_ms, callback)
    table.insert(calls, {
      command = command,
      args = vim.deepcopy(args),
      timeout_ms = timeout_ms,
    })

    local key = table.concat(args, ' ')
    if key == 'pane current --current' then
      callback(helpers.result(0, current_response()))
    elseif key == 'pane list --workspace actual' then
      callback(helpers.result(0, list_response()))
    elseif key:find('actual:p2', 1, true) then
      callback(helpers.result(0, 'successful output'))
    else
      callback(helpers.result(1, '', 'pane disappeared'))
    end
  end

  local result
  Client.new(config.resolve({ command = '/usr/bin/herdr', max_concurrency = 2 }), runner):collect(function(outputs)
    result = outputs
  end)

  eq(#result, 1)
  eq(result[1].pane.pane_id, 'actual:p2')
  eq(result[1].text, 'successful output')
  eq(calls[1].args, { 'pane', 'current', '--current' })
  eq(calls[2].args, { 'pane', 'list', '--workspace', 'actual' })
  eq(calls[3].args, {
    'pane',
    'read',
    'actual:p2',
    '--source',
    'recent-unwrapped',
    '--lines',
    '200',
    '--format',
    'text',
  })
end

T['collect']['tab scope filters other tabs and all scope omits workspace argument'] = function()
  local function run_scope(scope)
    local calls = {}
    local runner = function(_, args, _, callback)
      table.insert(calls, table.concat(args, ' '))
      local key = calls[#calls]
      if key == 'pane current --current' then
        callback(helpers.result(0, current_response()))
      elseif vim.startswith(key, 'pane list') then
        callback(helpers.result(0, list_response()))
      else
        callback(helpers.result(0, key))
      end
    end

    local outputs
    Client.new(config.resolve({ scope = scope }), runner):collect(function(value)
      outputs = value
    end)
    return calls, outputs
  end

  local tab_calls, tab_outputs = run_scope('tab')
  eq(tab_calls[2], 'pane list --workspace actual')
  eq(#tab_outputs, 1)
  eq(tab_outputs[1].pane.pane_id, 'actual:p2')

  local all_calls, all_outputs = run_scope('all')
  eq(all_calls[2], 'pane list')
  eq(#all_outputs, 2)
end

T['collect']['returns no candidates for malformed or failed control responses'] = function()
  local result
  Client.new(config.resolve(), function(_, args, _, callback)
    if args[2] == 'current' then
      callback(helpers.result(0, '{}'))
    else
      error('list must not run')
    end
  end):collect(function(outputs)
    result = outputs
  end)
  eq(result, {})
end

return T
