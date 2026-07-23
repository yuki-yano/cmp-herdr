local M = {}

function M.check()
  vim.health.start('cmp-herdr')

  local ok_cmp = pcall(require, 'cmp')
  if ok_cmp then
    vim.health.ok('nvim-cmp is available')
  else
    vim.health.error('nvim-cmp is not available')
  end

  local options = require('cmp_herdr.config').current_source()
  local command = options.command or vim.env.HERDR_BIN_PATH or 'herdr'
  if vim.fn.executable(command) == 1 then
    vim.health.ok(string.format('Herdr executable found: %s', command))
  else
    vim.health.error(string.format('Herdr executable not found: %s', command))
  end

  if vim.env.HERDR_PANE_ID and vim.env.HERDR_WORKSPACE_ID then
    vim.health.ok('Neovim is running inside a Herdr pane')
  else
    vim.health.warn('HERDR_PANE_ID or HERDR_WORKSPACE_ID is missing; the source stays disabled outside Herdr')
  end
end

return M
