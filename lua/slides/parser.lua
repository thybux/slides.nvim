local M = {}

local function opening_fence(line)
  local ticks, info = line:match("^ ? ? ?(```+)(.*)$")
  if ticks then
    -- ```x``` sur une seule ligne, c'est du code inline
    if info:find("`", 1, true) then
      return nil
    end
    return ticks
  end
  return line:match("^ ? ? ?(~~~+)")
end

local function closes(line, fence)
  local marker = line:match("^ ? ? ?([`~]+)%s*$")
  return marker and vim.startswith(marker, fence) and marker == fence:sub(1, 1):rep(#marker)
end

local function is_title(line)
  local hashes, rest = line:match("^ ? ? ?(#+)(.*)$")
  return hashes and #hashes <= 2 and (rest == "" or rest:find("^%s"))
end

local function trim(lines)
  local first, last = 1, #lines
  while first <= last and not lines[first]:find("%S") do
    first = first + 1
  end
  while last >= first and not lines[last]:find("%S") do
    last = last - 1
  end
  return vim.list_slice(lines, first, last)
end

function M.parse(lines)
  local slides, current = {}, {}
  local fence

  local function flush()
    local slide = trim(current)
    if #slide > 0 then
      table.insert(slides, slide)
    end
    current = {}
  end

  for _, line in ipairs(lines) do
    if fence then
      if closes(line, fence) then
        fence = nil
      end
    else
      fence = opening_fence(line)
      if not fence and is_title(line) then
        flush()
      end
    end
    table.insert(current, line)
  end
  flush()

  return slides
end

return M
