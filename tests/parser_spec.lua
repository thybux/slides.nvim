local test, eq = ...
local parse = require("slides.parser").parse

local function slides(text)
  return parse(vim.split(text, "\n"))
end

test("document vide ou blanc : aucune slide", function()
  eq({}, parse({}))
  eq({}, parse({ "" }))
  eq({}, parse({ "", "  ", "\t" }))
end)

test("une slide par titre # ou ##", function()
  eq(
    { { "# A", "", "texte" }, { "## B", "- x" }, { "# C" } },
    slides("# A\n\ntexte\n\n## B\n- x\n# C")
  )
end)

test("### et plus ne créent pas de slide", function()
  eq({ { "# A", "### B", "###### C" } }, slides("# A\n### B\n###### C"))
end)

test("texte avant le premier titre : slide à part", function()
  eq({ { "intro" }, { "# A" } }, slides("\nintro\n\n# A"))
end)

test("document sans titre : une seule slide", function()
  eq({ { "a", "", "b" } }, slides("a\n\nb"))
end)

test("un # sans espace n'est pas un titre", function()
  eq({ { "#tag", "##tag" } }, slides("#tag\n##tag"))
end)

test("titres vides, avec tabulation ou légèrement indentés", function()
  eq({ { "#" }, { "##\tB" }, { "   # C" } }, slides("#\n##\tB\n   # C"))
end)

test("un # indenté de 4 espaces est du code", function()
  eq({ { "# A", "", "    # code" } }, slides("# A\n\n    # code"))
end)

test("# ignoré dans un bloc ``` ou ~~~", function()
  eq({ { "# A", "```sh", "# non", "```" }, { "# B" } }, slides("# A\n```sh\n# non\n```\n# B"))
  eq({ { "# A", "~~~ sh", "## non", "~~~" }, { "# B" } }, slides("# A\n~~~ sh\n## non\n~~~\n# B"))
end)

test("la clôture doit avoir le même caractère et une longueur suffisante", function()
  eq(
    { { "````md", "```", "# non", "```", "````" }, { "# B" } },
    slides("````md\n```\n# non\n```\n````\n# B")
  )
  eq({ { "~~~", "```", "# non", "~~~~" }, { "# B" } }, slides("~~~\n```\n# non\n~~~~\n# B"))
end)

test("une clôture suivie de texte ne ferme pas le bloc", function()
  eq({ { "```", "```lua", "# non", "```" }, { "# B" } }, slides("```\n```lua\n# non\n```\n# B"))
end)

test("bloc de code indenté dans une liste", function()
  eq(
    { { "- x", "  ```sh", "  # non", "  ```" }, { "# B" } },
    slides("- x\n  ```sh\n  # non\n  ```\n# B")
  )
end)

test("bloc jamais fermé : court jusqu'à la fin", function()
  eq({ { "# A", "```", "# non" } }, slides("# A\n```\n# non"))
end)

test("```code``` en ligne n'ouvre pas de bloc", function()
  eq({ { "```x```" }, { "# B" } }, slides("```x```\n# B"))
end)
