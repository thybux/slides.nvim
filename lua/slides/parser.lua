local M = {}

---@class slides.Fence
---@field char string caractère de la clôture (` ou ~)
---@field len integer longueur de la clôture ouvrante

---@param line string
---@return slides.Fence?
local function opening_fence(line)
  -- Au-delà de 3 espaces, ce n'est plus une clôture (règle CommonMark).
  local ticks, info = line:match("^ ? ? ?(```+)(.*)$")
  if ticks then
    -- « ```x``` » est du code en ligne, pas l'ouverture d'un bloc.
    return not info:find("`", 1, true) and { char = "`", len = #ticks } or nil
  end
  local tildes = line:match("^ ? ? ?(~~~+)")
  return tildes and { char = "~", len = #tildes } or nil
end

---@param line string
---@param fence slides.Fence
---@return boolean
local function closes_fence(line, fence)
  local marker = line:match("^ ? ? ?([`~]+)%s*$")
  return marker ~= nil and #marker >= fence.len and marker == fence.char:rep(#marker)
end

---@param line string
---@return boolean
local function is_slide_title(line)
  local hashes, rest = line:match("^ ? ? ?(#+)(.*)$")
  return hashes ~= nil and #hashes <= 2 and (rest == "" or rest:find("^%s") ~= nil)
end

---Retire les lignes vides au début et à la fin.
---@param lines string[]
---@return string[]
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

---Découpe un document Markdown en slides, une par titre # ou ##.
---Le texte placé avant le premier titre forme sa propre slide.
---@param lines string[]
---@return string[][]
function M.parse(lines)
  local slides = {}
  local current = {}
  local fence = nil

  local function flush()
    local slide = trim(current)
    if #slide > 0 then
      slides[#slides + 1] = slide
    end
    current = {}
  end

  for _, line in ipairs(lines) do
    if fence then
      if closes_fence(line, fence) then
        fence = nil
      end
    else
      fence = opening_fence(line)
      if not fence and is_slide_title(line) then
        flush()
      end
    end
    current[#current + 1] = line
  end
  flush()

  return slides
end

return M
