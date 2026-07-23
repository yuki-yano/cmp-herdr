local config = require('cmp_herdr.config')
local Source = require('cmp_herdr.source')

local M = {}

local registered = false
local source

function M.ensure_registered()
  if registered then
    return true
  end

  local ok, cmp = pcall(require, 'cmp')
  if not ok then
    return false
  end

  source = Source.new()
  cmp.register_source('herdr', source)
  registered = true
  return true
end

---@param user_config? cmp_herdr.Config
function M.setup(user_config)
  config.setup(user_config)
  if source then
    source:clear_cache()
  end
  M.ensure_registered()
end

function M.clear_cache()
  if source then
    source:clear_cache()
  end
end

function M.get_config()
  return config.get()
end

return M
