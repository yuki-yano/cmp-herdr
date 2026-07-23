local M = {}

---@class cmp_herdr.Candidate
---@field word string
---@field count integer
---@field last_seen integer
---@field panes table<string, boolean>

local function lowercase(value)
  return vim.fn.tolower(value)
end

---@param text string
---@param pattern string
---@return fun(): string|nil
local function matches(text, pattern)
  local regex = vim.regex(pattern)
  local offset = 0

  return function()
    while offset < #text do
      local start_index, end_index = regex:match_str(text:sub(offset + 1))
      if not start_index then
        return nil
      end

      local word = text:sub(offset + start_index + 1, offset + end_index)
      offset = offset + end_index
      if end_index > start_index and word ~= '' then
        return word
      end
      offset = offset + 1
    end
    return nil
  end
end

local function clean(word)
  return word:gsub('^[=:]+', ''):gsub('[%.:%-+=]+$', '')
end

local function pane_name(pane)
  return pane.display_agent
    or pane.agent
    or pane.label
    or pane.title
    or pane.terminal_title_stripped
    or pane.pane_id
    or 'pane'
end

---@param outputs cmp_herdr.PaneOutput[]
---@param options cmp_herdr.Config
---@return table<string, cmp_herdr.Candidate>
function M.build(outputs, options)
  local catalog = {}
  local sequence = 0

  local function add(raw_word, pane)
    local word = clean(raw_word)
    if word == '' or vim.fn.strchars(word) < options.min_token_length or word:match('^%d+$') then
      return
    end

    sequence = sequence + 1
    local key = lowercase(word)
    local candidate = catalog[key]
    if not candidate then
      candidate = {
        word = word,
        count = 0,
        last_seen = 0,
        panes = {},
      }
      catalog[key] = candidate
    elseif candidate.word:lower() == candidate.word and word:lower() ~= word then
      candidate.word = word
    end

    candidate.count = candidate.count + 1
    candidate.last_seen = sequence
    candidate.panes[pane_name(pane)] = true
  end

  for _, output in ipairs(outputs) do
    for token in matches(output.text, options.token_pattern) do
      add(token, output.pane)

      if token:find('[./:@~%%+%?#=&-]') then
        for part in matches(token, [[\k\+]]) do
          add(part, output.pane)
        end
      end
    end
  end

  return catalog
end

local function source_detail(candidate)
  local names = vim.tbl_keys(candidate.panes)
  table.sort(names)

  if #names > 3 then
    local extra = #names - 3
    names = { names[1], names[2], names[3], string.format('+%d', extra) }
  end
  return 'Herdr · ' .. table.concat(names, ', ')
end

---@param catalog table<string, cmp_herdr.Candidate>
---@param query string
---@param options cmp_herdr.Config
---@return table[]
function M.complete(catalog, query, options)
  local query_lower = lowercase(query)
  local ranked = {}

  for key, candidate in pairs(catalog) do
    if key ~= query_lower and (query_lower == '' or key:find(query_lower, 1, true)) then
      local prefix = query_lower ~= '' and key:sub(1, #query_lower) == query_lower
      table.insert(ranked, {
        candidate = candidate,
        prefix = prefix,
      })
    end
  end

  table.sort(ranked, function(a, b)
    if a.prefix ~= b.prefix then
      return a.prefix
    end
    if a.candidate.count ~= b.candidate.count then
      return a.candidate.count > b.candidate.count
    end
    if a.candidate.last_seen ~= b.candidate.last_seen then
      return a.candidate.last_seen > b.candidate.last_seen
    end
    return lowercase(a.candidate.word) < lowercase(b.candidate.word)
  end)

  local items = {}
  for index, entry in ipairs(ranked) do
    if index > options.max_items then
      break
    end
    local word = entry.candidate.word
    table.insert(items, {
      label = word,
      insertText = word,
      filterText = word,
      sortText = string.format('%06d', index),
      menu = options.label,
      detail = source_detail(entry.candidate),
      labelDetails = {
        detail = options.label,
      },
    })
  end
  return items
end

M.matches = matches
M.clean = clean

return M
