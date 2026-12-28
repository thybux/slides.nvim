local options = require("slides.options")
local parser = require("slides.parser")
local ui = require("slides.ui")

local api = vim.api
local M = {}

local state

local function layout()
  local position = state.index .. "/" .. #state.slides
  ui.layout(state.wins, state.slides[state.index], state.name, position)
end

local function show(index)
  if not state or not state.slides[index] then
    return
  end
  state.index = index
  ui.set_content(state.wins.content, state.slides[index])
  layout()
end

-- un autre autocmd (tabdo wincmd = chez LazyVim) peut rendre le focus à la fenêtre du dessous
local function refocus()
  if state and api.nvim_win_get_config(0).relative == "" then
    api.nvim_set_current_win(state.wins.content)
  end
end

local function open(tabstop)
  local buf = ui.open(state.wins, tabstop)

  for key, action in pairs({ n = M.next, p = M.prev, q = M.stop }) do
    vim.keymap.set("n", key, action, { buffer = buf, nowait = true })
  end

  local group = api.nvim_create_augroup("slides", {})
  api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      layout()
      vim.schedule(refocus)
    end,
  })
  api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(args)
      if vim.tbl_contains(vim.tbl_values(state.wins), tonumber(args.match)) then
        vim.schedule(M.stop)
      end
    end,
  })

  show(1)
end

function M.start()
  if state then
    return
  end

  local slides = parser.parse(api.nvim_buf_get_lines(0, 0, -1, false))
  if #slides == 0 then
    vim.notify("slides.nvim : le buffer est vide", vim.log.levels.WARN)
    return
  end

  local name = vim.fs.basename(api.nvim_buf_get_name(0))
  state = {
    slides = slides,
    name = name ~= "" and name or "[Sans nom]",
    wins = {},
    origin = api.nvim_get_current_win(),
    view = vim.fn.winsaveview(),
    sizes = vim.fn.winrestcmd(),
    screen = { vim.o.columns, vim.o.lines },
  }
  local tabstop = vim.bo.tabstop
  state.options = options.hide()

  local ok, err = pcall(open, tabstop)
  if not ok then
    M.stop()
    vim.notify("slides.nvim : " .. err, vim.log.levels.ERROR)
  end
end

function M.stop()
  if not state then
    return
  end
  local old = state
  state = nil

  api.nvim_create_augroup("slides", {})
  ui.close(old.wins)
  options.restore(old.options)

  if vim.deep_equal(old.screen, { vim.o.columns, vim.o.lines }) then
    vim.cmd(old.sizes)
  end
  if api.nvim_win_is_valid(old.origin) then
    api.nvim_set_current_win(old.origin)
    vim.fn.winrestview(old.view)
  end
end

function M.next()
  show(state and state.index + 1)
end

function M.prev()
  show(state and state.index - 1)
end

return M
