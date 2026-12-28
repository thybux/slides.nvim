local api = vim.api
local M = {}

local MAX_WIDTH = 100
local MARGIN = 4

local ns = api.nvim_create_namespace("slides")

local function setlocal(win, options)
  for name, value in pairs(options) do
    api.nvim_set_option_value(name, value, { win = win, scope = "local" })
  end
end

local function place(win, row, col, width, height)
  api.nvim_win_set_config(win, {
    relative = "editor",
    row = math.max(0, row),
    col = math.max(0, col),
    width = width,
    height = height,
  })
end

local function float(zindex, enter)
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  local win = api.nvim_open_win(buf, enter, {
    relative = "editor",
    row = 0,
    col = 0,
    width = 1,
    height = 1,
    style = "minimal",
    border = "none",
    focusable = enter,
    zindex = zindex,
  })
  setlocal(win, {
    winhighlight = "NormalFloat:Normal",
    winfixbuf = true,
    foldenable = false,
    winblend = 0,
  })
  return win
end

local function content_width(win, lines)
  return api.nvim_win_call(win, function()
    local width = 1
    for _, line in ipairs(lines) do
      width = math.max(width, vim.fn.strdisplaywidth(line))
    end
    return math.max(1, math.min(width, MAX_WIDTH, vim.o.columns - 2 * MARGIN))
  end)
end

local function footer_line(name, position)
  local left, right = " " .. name, position .. " "
  local gap = vim.o.columns - api.nvim_strwidth(left) - #right
  if gap < 1 then
    left, gap = "", math.max(0, vim.o.columns - #right)
  end
  return left .. (" "):rep(gap) .. right
end

-- wins est rempli au fur et à mesure, pour pouvoir tout fermer si ça plante au milieu
function M.open(wins, tabstop)
  wins.background = float(60, false)
  wins.footer = float(61, false)
  setlocal(wins.footer, { winhighlight = "NormalFloat:Comment", wrap = false })

  wins.content = float(62, true)
  setlocal(wins.content, {
    wrap = true,
    linebreak = true,
    breakindent = true,
    conceallevel = 2,
    concealcursor = "nc",
    scrolloff = 0,
  })

  -- pas de filetype=markdown, sinon les LSP et plugins markdown s'attachent aux slides
  local buf = api.nvim_win_get_buf(wins.content)
  vim.bo[buf].tabstop = tabstop
  if not pcall(vim.treesitter.start, buf, "markdown") then
    vim.bo[buf].syntax = "markdown"
  end
  return buf
end

function M.close(wins)
  for _, win in pairs(wins) do
    if api.nvim_win_is_valid(win) then
      api.nvim_win_close(win, true)
    end
  end
end

-- Neovim masque déjà les ``` tout seul, mais render-markdown.nvim désactive ça partout
local function hide_fences(buf)
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
  if not ok or not parser or vim.fn.has("nvim-0.11") == 0 then
    return
  end
  local query = vim.treesitter.query.parse("markdown", "(fenced_code_block_delimiter) @fence")
  for _, node in query:iter_captures(parser:parse()[1]:root(), buf) do
    api.nvim_buf_set_extmark(buf, ns, node:start(), 0, { conceal_lines = "" })
  end
end

function M.set_content(win, lines)
  local buf = api.nvim_win_get_buf(win)
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  hide_fences(buf)
  api.nvim_win_set_cursor(win, { 1, 0 })
end

function M.layout(wins, slide, name, position)
  local columns, lines = vim.o.columns, vim.o.lines
  place(wins.background, 0, 0, columns, lines)
  place(wins.footer, lines - 1, 0, columns, 1)

  -- la largeur d'abord : la hauteur dépend du wrap
  local width = content_width(wins.content, slide)
  api.nvim_win_set_width(wins.content, width)
  local needed = api.nvim_win_text_height(wins.content, {}).all
  local height = math.max(1, math.min(needed, lines - 3))
  local row = math.floor((lines - 1 - height) / 2)
  local col = math.floor((columns - width) / 2)
  place(wins.content, row, col, width, height)

  if needed <= height then
    api.nvim_win_call(wins.content, function()
      vim.fn.winrestview({ topline = 1, skipcol = 0 })
    end)
  end

  local footer = api.nvim_win_get_buf(wins.footer)
  api.nvim_buf_set_lines(footer, 0, -1, false, { footer_line(name, position) })
end

return M
