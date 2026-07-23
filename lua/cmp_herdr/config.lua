---@alias cmp_herdr.Scope '"workspace"'|'"tab"'|'"all"'
---@alias cmp_herdr.ReadSource '"visible"'|'"recent"'|'"recent-unwrapped"'|'"detection"'

---@class cmp_herdr.Config
---@field command? string
---@field scope? cmp_herdr.Scope
---@field include_current? boolean
---@field read_source? cmp_herdr.ReadSource
---@field lines? integer
---@field max_panes? integer
---@field max_concurrency? integer
---@field max_items? integer
---@field timeout_ms? integer
---@field cache_ttl_ms? integer
---@field min_token_length? integer
---@field token_pattern? string
---@field keyword_pattern? string
---@field trigger_characters? string[]
---@field label? string
---@field pane_filter? fun(pane: table): boolean

local M = {}

local defaults = {
  command = nil,
  scope = 'workspace',
  include_current = false,
  read_source = 'recent-unwrapped',
  lines = 200,
  max_panes = 12,
  max_concurrency = 4,
  max_items = 200,
  timeout_ms = 1500,
  cache_ttl_ms = 1000,
  min_token_length = 3,
  token_pattern = [[\%(\k\|[./:@~%+?#=&-]\)\+]],
  keyword_pattern = [[\%(\k\|[./:@~%+?#=&-]\)\+]],
  trigger_characters = { '.', '/', ':', '@', '~', '-', '?' },
  label = '[herdr]',
  pane_filter = nil,
}

local config = vim.deepcopy(defaults)

local function positive_integer(name, value, allow_zero)
  local minimum = allow_zero and 0 or 1
  if type(value) ~= 'number' or value % 1 ~= 0 or value < minimum then
    error(string.format('cmp-herdr: %s must be an integer >= %d', name, minimum))
  end
end

---@param value cmp_herdr.Config
local function validate(value)
  if not vim.tbl_contains({ 'workspace', 'tab', 'all' }, value.scope) then
    error("cmp-herdr: scope must be 'workspace', 'tab', or 'all'")
  end
  if not vim.tbl_contains({ 'visible', 'recent', 'recent-unwrapped', 'detection' }, value.read_source) then
    error('cmp-herdr: invalid read_source')
  end

  positive_integer('lines', value.lines)
  positive_integer('max_panes', value.max_panes)
  positive_integer('max_concurrency', value.max_concurrency)
  positive_integer('max_items', value.max_items)
  positive_integer('timeout_ms', value.timeout_ms)
  positive_integer('cache_ttl_ms', value.cache_ttl_ms, true)
  positive_integer('min_token_length', value.min_token_length)

  if value.command ~= nil and (type(value.command) ~= 'string' or value.command == '') then
    error('cmp-herdr: command must be a non-empty string')
  end
  if type(value.token_pattern) ~= 'string' or value.token_pattern == '' then
    error('cmp-herdr: token_pattern must be a non-empty Vim regular expression')
  end
  if type(value.keyword_pattern) ~= 'string' or value.keyword_pattern == '' then
    error('cmp-herdr: keyword_pattern must be a non-empty Vim regular expression')
  end
  if type(value.trigger_characters) ~= 'table' then
    error('cmp-herdr: trigger_characters must be a list')
  end
  if value.pane_filter ~= nil and type(value.pane_filter) ~= 'function' then
    error('cmp-herdr: pane_filter must be a function')
  end

  vim.regex(value.token_pattern)
  vim.regex(value.keyword_pattern)
end

---@param options? cmp_herdr.Config
---@return cmp_herdr.Config
function M.resolve(options)
  local resolved = vim.tbl_deep_extend('force', vim.deepcopy(config), options or {})
  validate(resolved)
  return resolved
end

---@param user_config? cmp_herdr.Config
function M.setup(user_config)
  config = vim.tbl_deep_extend('force', vim.deepcopy(defaults), user_config or {})
  validate(config)
end

---@return cmp_herdr.Config
function M.get()
  return M.resolve()
end

---@return cmp_herdr.Config
function M.current_source()
  local ok, cmp_config = pcall(require, 'cmp.config')
  if not ok then
    return M.get()
  end

  local source_config = cmp_config.get_source_config('herdr') or {}
  return M.resolve(source_config.option)
end

---@return cmp_herdr.Config
function M.defaults()
  return vim.deepcopy(defaults)
end

return M
