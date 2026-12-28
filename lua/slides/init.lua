local parser = require("slides.parser")

local api = vim.api
local M = {}

-- Largeur maximale du contenu, pour garder des lignes lisibles sur grand écran.
local MAX_WIDTH = 100
local MARGIN = 4

-- Options globales remplacées pendant la présentation.
local PRESENTATION_OPTIONS = {
  laststatus = 0,
  showtabline = 0,
  cmdheight = 0,
  ruler = false,
  showcmd = false,
}

---@class slides.State
---@field slides string[][]
---@field index integer
---@field filename string
---@field origin { win: integer, view: table, sizes: string, columns: integer, lines: integer }
---@field options table<string, any> réglages à restaurer
---@field bufs table<string, integer>
---@field wins table<string, integer>
---@field augroup integer?

---@type slides.State?
local state = nil

local function notify(message, level)
  vim.notify("slides.nvim : " .. message, level)
end

---@param win integer
---@param options table<string, any>
local function set_win_options(win, options)
  for name, value in pairs(options) do
    api.nvim_set_option_value(name, value, { win = win, scope = "local" })
  end
end

---@param name string
---@param config table
---@param enter boolean
local function open_window(name, config, enter)
  local buf = api.nvim_create_buf(false, true)
  state.bufs[name] = buf
  vim.bo[buf].bufhidden = "wipe"
  local win = api.nvim_open_win(
    buf,
    enter,
    vim.tbl_extend("force", { relative = "editor", style = "minimal", border = "none" }, config)
  )
  state.wins[name] = win
  set_win_options(win, {
    winhighlight = "NormalFloat:Normal",
    winfixbuf = true,
    foldenable = false,
    winblend = 0,
  })
end

local function render_footer()
  local width = vim.o.columns
  local right = ("%d/%d "):format(state.index, #state.slides)
  local left = " " .. state.filename
  local gap = width - api.nvim_strwidth(left) - api.nvim_strwidth(right)
  if gap < 1 then
    -- Terminal trop étroit : le numéro de slide passe avant le nom.
    left, gap = "", math.max(0, width - #right)
  end
  api.nvim_buf_set_lines(state.bufs.footer, 0, -1, false, { left .. (" "):rep(gap) .. right })
end

---Dimensionne et centre les fenêtres selon la taille du terminal.
local function layout()
  local columns, lines = vim.o.columns, vim.o.lines
  local wins = state.wins

  api.nvim_win_set_config(wins.background, {
    relative = "editor",
    row = 0,
    col = 0,
    width = columns,
    height = lines,
  })
  api.nvim_win_set_config(wins.footer, {
    relative = "editor",
    row = lines - 1,
    col = 0,
    width = columns,
    height = 1,
  })

  -- strdisplaywidth() dépend du 'tabstop' du buffer affiché.
  local longest = api.nvim_win_call(wins.content, function()
    local max = 1
    for _, line in ipairs(state.slides[state.index]) do
      max = math.max(max, vim.fn.strdisplaywidth(line))
    end
    return max
  end)
  local width = math.max(1, math.min(longest, MAX_WIDTH, columns - 2 * MARGIN))
  local available = math.max(1, lines - 3)

  -- La hauteur dépend du retour à la ligne, donc de la largeur : on la fixe d'abord.
  api.nvim_win_set_width(wins.content, width)
  local text_height = api.nvim_win_text_height(wins.content, {}).all
  local height = math.max(1, math.min(text_height, available))
  api.nvim_win_set_config(wins.content, {
    relative = "editor",
    row = math.max(0, math.floor((lines - 1 - height) / 2)),
    col = math.max(0, math.floor((columns - width) / 2)),
    width = width,
    height = height,
  })
  if text_height <= available then
    api.nvim_win_call(wins.content, function()
      vim.fn.winrestview({ topline = 1, skipcol = 0 })
    end)
  end

  render_footer()
end

---@param index integer
local function show(index)
  state.index = math.max(1, math.min(index, #state.slides))
  local buf = state.bufs.content
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, state.slides[state.index])
  vim.bo[buf].modifiable = false
  api.nvim_win_set_cursor(state.wins.content, { 1, 0 })
  layout()
end

local function open()
  local columns, lines = vim.o.columns, vim.o.lines
  local tabstop = vim.bo.tabstop

  open_window("background", {
    row = 0,
    col = 0,
    width = columns,
    height = lines,
    focusable = false,
    zindex = 60,
  }, false)
  open_window("footer", {
    row = lines - 1,
    col = 0,
    width = columns,
    height = 1,
    focusable = false,
    zindex = 61,
  }, false)
  set_win_options(state.wins.footer, { winhighlight = "NormalFloat:Comment", wrap = false })
  open_window("content", { row = 0, col = 0, width = 1, height = 1, zindex = 62 }, true)
  set_win_options(state.wins.content, {
    wrap = true,
    linebreak = true,
    breakindent = true,
    conceallevel = 2,
    concealcursor = "nc",
    scrolloff = 0,
  })

  local buf = state.bufs.content
  vim.bo[buf].tabstop = tabstop
  -- On n'active que Treesitter, sans 'filetype', pour ne pas déclencher
  -- les plugins et serveurs LSP Markdown de l'utilisateur sur les slides.
  if not pcall(vim.treesitter.start, buf, "markdown") then
    vim.bo[buf].syntax = "markdown"
  end

  for key, action in pairs({ n = M.next, p = M.prev, q = M.stop }) do
    vim.keymap.set("n", key, action, { buffer = buf, nowait = true, silent = true })
  end

  state.augroup = api.nvim_create_augroup("slides.nvim", { clear = true })
  api.nvim_create_autocmd("VimResized", { group = state.augroup, callback = layout })
  -- Couvre :q, <C-w>c, etc. : fermer une fenêtre termine la présentation.
  api.nvim_create_autocmd("WinClosed", {
    group = state.augroup,
    callback = function(args)
      if state and vim.tbl_contains(vim.tbl_values(state.wins), tonumber(args.match)) then
        vim.schedule(M.stop)
      end
    end,
  })

  show(1)
end

---Démarre la présentation du buffer courant.
function M.start()
  if state then
    notify("une présentation est déjà en cours", vim.log.levels.WARN)
    return
  end

  local slides = parser.parse(api.nvim_buf_get_lines(0, 0, -1, false))
  if #slides == 0 then
    notify("le buffer est vide", vim.log.levels.WARN)
    return
  end

  local filename = vim.fn.fnamemodify(api.nvim_buf_get_name(0), ":t")
  state = {
    slides = slides,
    index = 1,
    filename = filename ~= "" and filename or "[Sans nom]",
    origin = {
      win = api.nvim_get_current_win(),
      view = vim.fn.winsaveview(),
      sizes = vim.fn.winrestcmd(),
      columns = vim.o.columns,
      lines = vim.o.lines,
    },
    options = {},
    bufs = {},
    wins = {},
  }
  for name, value in pairs(PRESENTATION_OPTIONS) do
    state.options[name] = vim.o[name]
    vim.o[name] = value
  end

  local ok, err = pcall(open)
  if not ok then
    -- Ne jamais laisser l'éditeur avec les réglages de présentation.
    M.stop()
    notify(tostring(err), vim.log.levels.ERROR)
  end
end

---Quitte la présentation et restaure les réglages.
function M.stop()
  if not state then
    return
  end
  local previous = state
  state = nil

  if previous.augroup then
    api.nvim_del_augroup_by_id(previous.augroup)
  end
  for _, win in pairs(previous.wins) do
    if api.nvim_win_is_valid(win) then
      api.nvim_win_close(win, true)
    end
  end
  for name, value in pairs(previous.options) do
    vim.o[name] = value
  end

  local origin = previous.origin
  if origin.columns == vim.o.columns and origin.lines == vim.o.lines then
    vim.cmd(origin.sizes)
  end
  if api.nvim_win_is_valid(origin.win) then
    api.nvim_set_current_win(origin.win)
    vim.fn.winrestview(origin.view)
  end
end

function M.next()
  if state and state.index < #state.slides then
    show(state.index + 1)
  end
end

function M.prev()
  if state and state.index > 1 then
    show(state.index - 1)
  end
end

return M
