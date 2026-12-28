local M = {}

local hidden = {
  laststatus = 0,
  showtabline = 0,
  cmdheight = 0,
  ruler = false,
  showcmd = false,
}

function M.hide()
  local saved = {}
  for name, value in pairs(hidden) do
    saved[name] = vim.o[name]
    vim.o[name] = value
  end
  return saved
end

function M.restore(saved)
  for name, value in pairs(saved) do
    vim.o[name] = value
  end
end

return M
