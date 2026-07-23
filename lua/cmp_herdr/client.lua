local process = require('cmp_herdr.process')

local Client = {}
Client.__index = Client

---@class cmp_herdr.PaneOutput
---@field pane table
---@field text string

---@param options cmp_herdr.Config
---@param runner? fun(command: string, args: string[], timeout_ms: integer, callback: function)
---@return table
function Client.new(options, runner)
  return setmetatable({
    options = options,
    runner = runner or process.run,
    command = options.command or vim.env.HERDR_BIN_PATH or 'herdr',
  }, Client)
end

---@param args string[]
---@param callback fun(result: cmp_herdr.ProcessResult)
function Client:run(args, callback)
  self.runner(self.command, args, self.options.timeout_ms, callback)
end

---@param stdout string
---@return table[]|nil
local function decode_panes(stdout)
  local ok, response = pcall(vim.json.decode, stdout)
  if not ok or type(response) ~= 'table' then
    return nil
  end
  if type(response.result) ~= 'table' or type(response.result.panes) ~= 'table' then
    return nil
  end
  return response.result.panes
end

---@param pane table
---@param current_pane table
---@param options cmp_herdr.Config
---@return boolean
local function accepted(pane, current_pane, options)
  if not options.include_current and pane.pane_id == current_pane.pane_id then
    return false
  end
  if options.scope == 'tab' and pane.tab_id ~= current_pane.tab_id then
    return false
  end
  if options.pane_filter then
    local ok, included = pcall(options.pane_filter, pane)
    return ok and included == true
  end
  return true
end

---@param panes table[]
---@param current_pane table
---@param options cmp_herdr.Config
---@return table[]
local function select_panes(panes, current_pane, options)
  local selected = {}
  for _, pane in ipairs(panes) do
    if type(pane) == 'table' and type(pane.pane_id) == 'string' and accepted(pane, current_pane, options) then
      table.insert(selected, pane)
    end
  end

  table.sort(selected, function(a, b)
    local a_same_tab = a.tab_id == current_pane.tab_id
    local b_same_tab = b.tab_id == current_pane.tab_id
    if a_same_tab ~= b_same_tab then
      return a_same_tab
    end
    if a.focused ~= b.focused then
      return a.focused == true
    end
    return a.pane_id < b.pane_id
  end)

  while #selected > options.max_panes do
    table.remove(selected)
  end
  return selected
end

---@param callback fun(outputs: cmp_herdr.PaneOutput[])
function Client:collect(callback)
  self:run({ 'pane', 'current', '--current' }, function(current_result)
    if current_result.code ~= 0 then
      callback({})
      return
    end

    local ok, current_response = pcall(vim.json.decode, current_result.stdout)
    local current_pane = ok
        and type(current_response) == 'table'
        and type(current_response.result) == 'table'
        and current_response.result.pane
      or nil
    if type(current_pane) ~= 'table' or type(current_pane.pane_id) ~= 'string' then
      callback({})
      return
    end

    local list_args = { 'pane', 'list' }
    if self.options.scope ~= 'all' then
      vim.list_extend(list_args, { '--workspace', current_pane.workspace_id })
    end

    self:run(list_args, function(result)
      if result.code ~= 0 then
        callback({})
        return
      end

      local panes = decode_panes(result.stdout)
      if not panes then
        callback({})
        return
      end

      panes = select_panes(panes, current_pane, self.options)
      if #panes == 0 then
        callback({})
        return
      end

      local next_index = 1
      local running = 0
      local completed = 0
      local outputs = {}

      local pump
      pump = function()
        while running < self.options.max_concurrency and next_index <= #panes do
          local index = next_index
          local pane = panes[index]
          next_index = next_index + 1
          running = running + 1

          self:run({
            'pane',
            'read',
            pane.pane_id,
            '--source',
            self.options.read_source,
            '--lines',
            tostring(self.options.lines),
            '--format',
            'text',
          }, function(read_result)
            running = running - 1
            completed = completed + 1
            if read_result.code == 0 and read_result.stdout ~= '' then
              outputs[index] = {
                pane = pane,
                text = read_result.stdout,
              }
            end

            if completed == #panes then
              local ordered = {}
              for output_index = 1, #panes do
                if outputs[output_index] then
                  table.insert(ordered, outputs[output_index])
                end
              end
              callback(ordered)
            else
              pump()
            end
          end)
        end
      end

      pump()
    end)
  end)
end

Client.decode_panes = decode_panes
Client.select_panes = select_panes

return Client
