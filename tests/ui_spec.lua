local test, eq = ...
local api = vim.api
local slides = require("slides")

vim.cmd("runtime plugin/slides.lua")

local OPTIONS = { "laststatus", "showtabline", "cmdheight", "ruler", "showcmd", "number" }

local function snapshot()
  local values = {}
  for _, name in ipairs(OPTIONS) do
    values[name] = vim.o[name]
  end
  return values
end

local function press(keys)
  api.nvim_feedkeys(vim.keycode(keys), "xt", false)
end

local function resize(columns, lines)
  vim.o.columns, vim.o.lines = columns, lines
  api.nvim_exec_autocmds("VimResized", {})
end

local function floats()
  return vim.tbl_filter(function(win)
    return api.nvim_win_get_config(win).relative ~= ""
  end, api.nvim_list_wins())
end

local function footer()
  for _, win in ipairs(floats()) do
    local config = api.nvim_win_get_config(win)
    if config.zindex == 61 then
      return api.nvim_buf_get_lines(api.nvim_win_get_buf(win), 0, 1, false)[1], config
    end
  end
end

local function content()
  return api.nvim_buf_get_lines(0, 0, -1, false)
end

-- Ouvre un document, lance la présentation, exécute fn puis nettoie.
local function present(lines, fn)
  resize(80, 24)
  vim.cmd("enew!")
  vim.cmd("silent file /tmp/demo.md")
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.o.laststatus, vim.o.showtabline, vim.o.cmdheight, vim.o.number = 3, 2, 2, true
  local before, buf, win = snapshot(), api.nvim_get_current_buf(), api.nvim_get_current_win()
  vim.cmd("SlidesStart")
  local ok, err = xpcall(fn, debug.traceback)
  slides.stop()
  assert(ok, err)
  eq(before, snapshot())
  eq({}, floats())
  eq(buf, api.nvim_get_current_buf())
  eq(win, api.nvim_get_current_win())
  vim.cmd("bwipeout!")
end

local DECK = { "# A", "", "```lua", "local x = 1", "```", "", "## B", "# C" }

test("navigation n / p, bornée aux extrémités", function()
  present(DECK, function()
    eq("# A", content()[1])
    press("p")
    eq("# A", content()[1])
    press("n")
    eq({ "## B" }, content())
    press("nnn")
    eq({ "# C" }, content())
    press("p")
    eq({ "## B" }, content())
  end)
end)

test("footer : nom du fichier et numéro de slide", function()
  present(DECK, function()
    press("n")
    local text, config = footer()
    assert(text:find("^ demo%.md%s+2/3 $"), text)
    eq(80, api.nvim_strwidth(text))
    eq(23, config.row)
  end)
end)

test("interface masquée pendant la présentation", function()
  present(DECK, function()
    eq({ 0, 0, 0 }, { vim.o.laststatus, vim.o.showtabline, vim.o.cmdheight })
    for _, win in ipairs(floats()) do
      eq(false, vim.wo[win].number)
    end
  end)
end)

test("q quitte et restaure", function()
  present(DECK, function()
    press("q")
    eq({}, floats())
  end)
end)

test(":q restaure aussi les réglages", function()
  present(DECK, function()
    vim.cmd("quit")
    vim.wait(200, function()
      return #floats() == 0
    end)
    eq({}, floats())
    eq(3, vim.o.laststatus)
  end)
end)

test("contenu centré, y compris après redimensionnement", function()
  present({ "# " .. ("x"):rep(18) }, function()
    local config = api.nvim_win_get_config(0)
    eq({ 20, 1, 30, 11 }, { config.width, config.height, config.col, config.row })
    resize(60, 16)
    config = api.nvim_win_get_config(0)
    eq({ 20, 1, 20, 7 }, { config.width, config.height, config.col, config.row })
    local text, footer_config = footer()
    eq(60, api.nvim_strwidth(text))
    eq(15, footer_config.row)
  end)
end)

test("le focus reste sur la slide si un autre autocmd le déplace au resize", function()
  -- LazyVim fait exactement ça
  local id = api.nvim_create_autocmd("VimResized", { command = "tabdo wincmd =" })
  present(DECK, function()
    local win = api.nvim_get_current_win()
    resize(60, 16)
    vim.wait(200, function()
      return api.nvim_get_current_win() == win
    end)
    eq(win, api.nvim_get_current_win())
    press("n")
    eq({ "## B" }, content())
  end)
  api.nvim_del_autocmd(id)
end)

test("slide trop longue : défile sans recouvrir le footer", function()
  local lines = { "# Long" }
  for i = 1, 100 do
    lines[#lines + 1] = "- " .. i
  end
  present(lines, function()
    local config = api.nvim_win_get_config(0)
    assert(config.row + config.height <= 23)
    press("G")
    eq(101, api.nvim_win_get_cursor(0)[1])
  end)
end)

test("terminal minuscule : pas d'erreur", function()
  present(DECK, function()
    resize(12, 3)
    press("n")
    eq({ "## B" }, content())
    -- Neovim ne peut pas restaurer cmdheight=2 dans 3 lignes.
    resize(80, 24)
  end)
end)

test("les lignes ``` sont masquées sans dépendre des requêtes Treesitter", function()
  present(DECK, function()
    local ns = api.nvim_create_namespace("slides")
    local rows = vim.tbl_map(function(mark)
      return mark[2]
    end, api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
    eq({ 2, 4 }, rows)
    eq(3, api.nvim_win_get_config(0).height)
    press("n")
    eq({}, api.nvim_buf_get_extmarks(0, ns, 0, -1, {}))
  end)
end)

test("Treesitter colore le Markdown et le code", function()
  present(DECK, function()
    local parser = vim.treesitter.get_parser(0)
    parser:parse(true)
    eq("markdown", parser:lang())
    assert(parser:children().lua, "injection lua absente")
    assert(vim.treesitter.highlighter.active[api.nvim_get_current_buf()])
  end)
end)

test("buffer vide : rien ne s'ouvre", function()
  vim.cmd("enew!")
  local notify = vim.notify
  local message
  vim.notify = function(msg)
    message = msg
  end
  slides.start()
  vim.notify = notify
  eq({}, floats())
  assert(message:find("vide"))
end)
