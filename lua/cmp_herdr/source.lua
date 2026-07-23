local candidates = require('cmp_herdr.candidates')
local Client = require('cmp_herdr.client')
local config = require('cmp_herdr.config')

local Source = {}
Source.__index = Source

local uv = vim.uv or vim.loop

local function now_ms()
  return uv.hrtime() / 1e6
end

local function command(options)
  return options.command or vim.env.HERDR_BIN_PATH or 'herdr'
end

local function cache_key(options)
  return table.concat({
    command(options),
    options.scope,
    tostring(options.include_current),
    options.read_source,
    tostring(options.lines),
    tostring(options.max_panes),
    tostring(options.max_concurrency),
    options.token_pattern,
    tostring(options.min_token_length),
    tostring(options.pane_filter),
    vim.env.HERDR_WORKSPACE_ID or '',
    vim.env.HERDR_TAB_ID or '',
    vim.env.HERDR_PANE_ID or '',
  }, '\0')
end

---@param dependencies? table
---@return table
function Source.new(dependencies)
  dependencies = dependencies or {}
  return setmetatable({
    cache = {},
    inflight = {},
    client_factory = dependencies.client_factory or function(options)
      return Client.new(options)
    end,
    clock = dependencies.clock or now_ms,
  }, Source)
end

function Source:get_debug_name()
  return 'herdr'
end

function Source:is_available()
  local options = config.current_source()
  return vim.env.HERDR_PANE_ID ~= nil
    and vim.env.HERDR_PANE_ID ~= ''
    and vim.env.HERDR_WORKSPACE_ID ~= nil
    and vim.env.HERDR_WORKSPACE_ID ~= ''
    and vim.fn.executable(command(options)) == 1
end

function Source:get_keyword_pattern()
  return config.current_source().keyword_pattern
end

function Source:get_trigger_characters()
  return config.current_source().trigger_characters
end

---@param params table
---@param callback fun(response: table)
function Source:complete(params, callback)
  local options = config.resolve(params.option)
  local cursor_before_line = params.context and params.context.cursor_before_line or ''
  local offset = params.offset or (#cursor_before_line + 1)
  local query = cursor_before_line:sub(offset)
  local key = cache_key(options)
  local cached = self.cache[key]

  local function respond(catalog)
    callback({
      isIncomplete = false,
      items = candidates.complete(catalog, query, options),
    })
  end

  if options.cache_ttl_ms > 0 and cached and self.clock() - cached.created_at <= options.cache_ttl_ms then
    respond(cached.catalog)
    return
  end

  if self.inflight[key] then
    table.insert(self.inflight[key], respond)
    return
  end

  self.inflight[key] = { respond }
  self.client_factory(options):collect(function(outputs)
    local catalog = candidates.build(outputs, options)
    self.cache[key] = {
      created_at = self.clock(),
      catalog = catalog,
    }

    local callbacks = self.inflight[key] or {}
    self.inflight[key] = nil
    for _, pending_callback in ipairs(callbacks) do
      pending_callback(catalog)
    end
  end)
end

function Source:clear_cache()
  self.cache = {}
end

return Source
