if vim.g.loaded_slides then
  return
end
vim.g.loaded_slides = true

vim.api.nvim_create_user_command("SlidesStart", function()
  require("slides").start()
end, { desc = "Présenter le buffer Markdown courant sous forme de slides" })
