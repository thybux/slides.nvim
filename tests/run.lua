-- Lance tous les tests : nvim -u NONE -l tests/run.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.runtimepath:prepend(root)
vim.o.swapfile = false

local passed, failed = 0, 0

local function test(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
  end
  io.stdout:write(("%s  %s\n"):format(ok and "ok  " or "FAIL", name))
  if not ok then
    io.stdout:write(err .. "\n")
  end
end

local function eq(expected, actual)
  if not vim.deep_equal(expected, actual) then
    error(("attendu : %s\nobtenu : %s"):format(vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

for _, file in ipairs(vim.fn.sort(vim.fn.glob(root .. "/tests/*_spec.lua", false, true))) do
  io.stdout:write("\n" .. vim.fs.basename(file) .. "\n")
  assert(loadfile(file))(test, eq)
end

io.stdout:write(("\n%d réussis, %d échoués\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
