local repo = debug.getinfo(1, "S").source:match("@?(.*)/tests/minimal_init.lua")
vim.opt.rtp:prepend(repo)
vim.opt.rtp:prepend("/var/home/jk/.local/share/nvim/lazy/telescope.nvim")
vim.opt.rtp:prepend("/var/home/jk/.local/share/nvim/lazy/plenary.nvim")
vim.cmd("runtime! plugin/plenary.vim")
-- load telescope before plenary's test env replaces require paths
require("telescope")
