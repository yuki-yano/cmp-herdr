local Helpers = {}

Helpers.eq = MiniTest.expect.equality

Helpers.expect = vim.deepcopy(MiniTest.expect)
Helpers.expect.match = MiniTest.new_expectation('string matching', function(subject, pattern)
  return type(subject) == 'string' and subject:find(pattern) ~= nil
end, function(subject, pattern)
  return string.format('Pattern: %s\nObserved string: %s', vim.inspect(pattern), vim.inspect(subject))
end)

function Helpers.labels(items)
  return vim.tbl_map(function(item)
    return item.label
  end, items)
end

function Helpers.find_item(items, label)
  for _, item in ipairs(items) do
    if item.label == label then
      return item
    end
  end
end

function Helpers.result(code, stdout, stderr)
  return {
    code = code,
    signal = 0,
    stdout = stdout or '',
    stderr = stderr or '',
  }
end

return Helpers
