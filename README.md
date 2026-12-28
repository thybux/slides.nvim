# slides.nvim

Présente un fichier Markdown sous forme de slides, directement dans Neovim. Sans dépendance.

## Prérequis

- Neovim ≥ 0.10 (testé avec 0.12)
- Pour colorer les blocs de code, le parser Treesitter du langage concerné. Neovim fournit
  déjà ceux du Markdown, de Lua, de C et de Vimscript.

## Installation

Avec [lazy.nvim](https://github.com/folke/lazy.nvim) :

```lua
{
  "thybux/slides.nvim",
  cmd = "SlidesStart",
}
```

Depuis une copie locale :

```lua
{
  dir = "~/chemin/vers/slides.nvim",
  cmd = "SlidesStart",
}
```

Aucun appel à `setup()` n'est nécessaire.

## Utilisation

Ouvrir un fichier Markdown, puis lancer `:SlidesStart`.

| Touche | Action             |
| ------ | ------------------ |
| `n`    | Slide suivante     |
| `p`    | Slide précédente   |
| `q`    | Quitter            |

Une slide plus haute que l'écran défile avec les touches habituelles (`j`, `k`, `<C-d>`…).

## Découpage

- Chaque titre `#` ou `##` commence une slide ; `###` et au-delà restent dans la slide courante.
- Les `#` situés dans un bloc de code sont ignorés.
- Le texte placé avant le premier titre forme sa propre slide.
- Les titres soulignés (`===`, `---`) ne sont pas reconnus.

Les slides sont figées au lancement : relancer `:SlidesStart` après une modification.

## Tests

```sh
nvim -u NONE -l tests/run.lua
```

## Licence

[MIT](LICENSE)
