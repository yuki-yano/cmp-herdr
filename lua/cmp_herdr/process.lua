local M = {}

local uv = vim.uv or vim.loop

---@class cmp_herdr.ProcessResult
---@field code integer
---@field signal integer
---@field stdout string
---@field stderr string
---@field timed_out? boolean

---@param command string
---@param args string[]
---@param timeout_ms integer
---@param callback fun(result: cmp_herdr.ProcessResult)
function M.run(command, args, timeout_ms, callback)
  local completed = false
  local timer = assert(uv.new_timer())
  local process

  local function finish(result)
    if completed then
      return
    end
    completed = true

    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
    callback(result)
  end

  local command_args = { command }
  vim.list_extend(command_args, args)

  local ok, process_or_error = pcall(vim.system, command_args, { text = true }, function(result)
    vim.schedule(function()
      finish({
        code = result.code,
        signal = result.signal,
        stdout = result.stdout or '',
        stderr = result.stderr or '',
      })
    end)
  end)
  if not ok then
    vim.schedule(function()
      finish({
        code = 127,
        signal = 0,
        stdout = '',
        stderr = tostring(process_or_error),
      })
    end)
    return
  end
  process = process_or_error

  timer:start(timeout_ms, 0, function()
    vim.schedule(function()
      if completed then
        return
      end
      pcall(process.kill, process, 15)
      finish({
        code = 124,
        signal = 15,
        stdout = '',
        stderr = string.format('herdr command timed out after %dms', timeout_ms),
        timed_out = true,
      })
    end)
  end)
end

return M
