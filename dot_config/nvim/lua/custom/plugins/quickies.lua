---Because most plugins are hosted on GitHub, you can use the helper
---function to have less repetition in the following sections.
---@param repo string
---@return string
local function gh(repo)
  return 'https://github.com/' .. repo
end

-- This file is for 1-5 five files, anything complex should be neatly sorted
-- into their own file.

vim.pack.add { gh 'Bekaboo/deadcolumn.nvim' }
vim.pack.add { gh 'ypcrts/securemodelines' }
vim.pack.add { gh 'nvim-treesitter/nvim-treesitter-context' }
vim.pack.add { gh 'stevearc/oil.nvim' }
require('oil').setup()

-- If inside a buffer that isn't associated with a path, Oil does nothing if
-- not handled manually.
vim.keymap.set('n', '-', function()
  local path = vim.fn.expand '%'
  if path == '' then
    vim.cmd('Oil' .. vim.fn.getcwd())
  else
    vim.cmd 'Oil'
  end
end, { desc = 'Open parent directory' })

-- Outline; also rebind ]p and [p for paragraph navigation since }{ now go by
-- outline element (a lot more usable in programming context anyways).
vim.pack.add { gh 'stevearc/aerial.nvim' }
require('aerial').setup {
  on_attach = function(bufnr)
    vim.keymap.set({ 'n', 'x' }, '{', '<cmd>AerialPrev<CR>', { buffer = bufnr })
    vim.keymap.set({ 'n', 'x' }, '}', '<cmd>AerialNext<CR>', { buffer = bufnr })
  end,
  layout = {
    max_width = { 40, 0.3 },
  },
}
vim.keymap.set('n', '<leader>a', '<cmd>AerialToggle!<CR>')
vim.keymap.set('n', '[p', '{')
vim.keymap.set('n', ']p', '}')

-- Add preview windows for definitions, type definitions, implementation, ...
vim.pack.add { gh 'rmagatti/goto-preview' }
require('goto-preview').setup {
  default_mappings = true,
  -- width = 120,
  -- height=20,
}
