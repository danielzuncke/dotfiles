--[[

=====================================================================
=====================================================================
========                                    .-----.          ========
========         .----------------------.   | === |          ========
========         |.-""""""""""""""""""-.|   |-----|          ========
========         || import std.stdio;  ||   | === |          ========
========         || void main() {      ||   |-----|          ========
========         ||   writeln("NVIM!");||   | === |          ========
========         || }                  ||   |-----|          ========
========         ||:%w !ldc2 -run -    ||   |:::::|          ========
========         |'-..................-'|   |____o|          ========
========         `"")----------------(""`   ___________      ========
========        /::::::::::|  |::::::::::\  \ no mouse \     ========
========       /:::========|  |==hjkl==:::\  \ required \    ========
========      '""""""""""""'  '""""""""""""'  '""""""""""'   ========
========                                                     ========
=====================================================================
=====================================================================

--]]

-- ============================================================
-- SECTION 1: FOUNDATION
-- Core Neovim settings, leaders, options, basic keymaps, basic autocmds
-- ============================================================
do
  vim.loader.enable() -- cache compiled modules

  vim.g.mapleader = ' '
  vim.g.maplocalleader = ' '

  vim.g.have_nerd_font = true

  vim.o.number = true
  vim.o.relativenumber = true
  -- Will be overwritten by scrolloff plugin (if available).
  vim.o.scrolloff = math.floor(vim.api.nvim_win_get_height(0) / 3)

  vim.o.mouse = 'a'
  vim.o.showmode = false

  -- TODO: kickstart nvim is different, maybe I can get a better solution? current one is broken with tmux
  -- vim.schedule(function() vim.o.clipboard = 'unnamedplus' end)
  -- TODO: otherwise generate for OS with chezmoi
  vim.schedule(function()
    vim.g.clipboard = {
      name = 'WslClipboard',
      copy = {
        ['+'] = 'clip.exe',
        ['*'] = 'clip.exe',
      },
      paste = {
        ['+'] = [[powershell.exe -NoLogo -NoProfile -c [Console]::Out.Write($(Get-Clipboard -Raw).tostring().replace("`r", ""))]],
        ['*'] = [[powershell.exe -NoLogo -NoProfile -c [Console]::Out.Write($(Get-Clipboard -Raw).tostring().replace("`r", ""))]],
      },
      cache_enabled = 0,
    }
  end)

  -- vim.o.cursorline = true
  vim.o.colorcolumn = '80'

  vim.o.ignorecase = true
  vim.o.smartcase = true

  vim.o.signcolumn = 'yes'

  vim.o.breakindent = true

  vim.o.splitright = true
  vim.o.splitbelow = true

  vim.o.undofile = true
  vim.o.updatetime = 250

  vim.o.timeoutlen = 300

  -- vim.o.list = true
  vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

  vim.o.inccommand = 'split'

  vim.o.confirm = true

  vim.o.winborder = 'rounded' -- floating windows get a border

  -- [[ Basic Keymaps ]]
  vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

  local function open_above(semicolon)
    return function()
      local row = vim.api.nvim_win_get_cursor(0)[1]
      if row == 1 then
        return (semicolon and '<Esc>A;<Esc>O' or '<Esc>O')
      end
      return (semicolon and '<End>;' or '') .. '<Up><End><CR>'
    end
  end
  vim.keymap.set('i', '<C-j>', '<End><CR>')
  vim.keymap.set('i', '<M-j>', open_above(false), { expr = true })
  vim.keymap.set('i', '<C-o>', '<End>;<CR>')
  vim.keymap.set('i', '<M-o>', open_above(true), { expr = true })

  vim.diagnostic.config {
    update_in_insert = false,
    severity_sort = true,
    float = { border = 'rounded', source = 'if_many' },
    underline = { severity = { min = vim.diagnostic.severity.WARN } },

    virtual_text = true,
    virtual_lines = false,

    jump = {
      on_jump = function(_, bufnr)
        vim.diagnostic.open_float {
          bufnr = bufnr,
          scope = 'cursor',
          focus = false,
        }
      end,
    },
  }

  -- Diagnostic keymaps
  vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

  -- Exiting terminal (insert) mode to normal mode has default shortcut
  -- <C-\><C-n>.
  vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

  -- Keybinds to make split navigation easier.
  vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
  vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
  vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
  vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

  -- [[ Basic Autocommands ]]
  --  See `:help lua-guide-autocommands`

  vim.api.nvim_create_autocmd('TextYankPost', {
    desc = 'Highlight when yanking (copying) text',
    group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
    callback = function()
      vim.hl.on_yank()
    end,
  })

  vim.opt.wildmode = { 'noselect:lastused', 'full' }
  vim.opt.wildoptions = 'pum' -- overwrite once blink.cmp is available
  vim.opt.pumheight = 16
end

-- ============================================================
-- SECTION 2: PLUGIN MANAGER INTRO
-- vim.pack intro, build hooks
-- ============================================================
do
  local function run_build(name, cmd, cwd)
    local result = vim.system(cmd, { cwd = cwd }):wait()
    if result.code ~= 0 then
      local stderr = result.stderr or ''
      local stdout = result.stdout or ''
      local output = stderr ~= '' and stderr or stdout
      if output == '' then
        output = 'No output from build command.'
      end
      vim.notify(('Build failed for %s:\n%s'):format(name, output), vim.log.levels.ERROR)
    end
  end

  -- This autocommand runs after a plugin is installed or updated and
  -- runs the appropriate build command for that plugin if necessary.
  --
  -- See `:help vim.pack-events`
  vim.api.nvim_create_autocmd('PackChanged', {
    callback = function(ev)
      local name = ev.data.spec.name
      local kind = ev.data.kind
      if kind ~= 'install' and kind ~= 'update' then
        return
      end
      if name == 'telescope-fzf-native.nvim' and vim.fn.executable 'make' == 1 then
        run_build(name, { 'make' }, ev.data.path)
        return
      end
      if name == 'LuaSnip' then
        if vim.fn.has 'win32' ~= 1 and vim.fn.executable 'make' == 1 then
          run_build(name, { 'make', 'install_jsregexp' }, ev.data.path)
        end
        return
      end
      if name == 'nvim-treesitter' then
        if not ev.data.active then
          vim.cmd.packadd 'nvim-treesitter'
        end
        vim.cmd 'TSUpdate'
        return
      end
    end,
  })
end

---Because most plugins are hosted on GitHub, you can use the helper
---function to have less repetition in the following sections.
---@param repo string
---@return string
local function gh(repo)
  return 'https://github.com/' .. repo
end

-- ============================================================
-- SECTION 3: UI / CORE UX PLUGINS
-- guess-indent, gitsigns, which-key, colorscheme, todo-comments, mini modules
-- ============================================================
do
  -- [[ Installing and Configuring Plugins ]]
  vim.pack.add { gh 'NMAC427/guess-indent.nvim' }
  require('guess-indent').setup {}

  if vim.g.have_nerd_font then
    vim.pack.add { gh 'nvim-tree/nvim-web-devicons' }
  end

  vim.pack.add { gh 'lewis6991/gitsigns.nvim' }
  require('gitsigns').setup {
    signs = {
      add = { text = '+' }, ---@diagnostic disable-line: missing-fields
      change = { text = '~' }, ---@diagnostic disable-line: missing-fields
      delete = { text = '_' }, ---@diagnostic disable-line: missing-fields
      topdelete = { text = '‾' }, ---@diagnostic disable-line: missing-fields
      changedelete = { text = '~' }, ---@diagnostic disable-line: missing-fields
    },
  }

  -- Useful plugin to show you pending keybinds.
  vim.pack.add { gh 'folke/which-key.nvim' }
  require('which-key').setup {
    -- Delay between pressing a key and opening which-key (milliseconds)
    delay = 0,
    icons = { mappings = vim.g.have_nerd_font },
    -- Document existing key chains
    spec = {
      { '<leader>s', group = '[S]earch', mode = { 'n', 'v' } },
      { '<leader>t', group = '[T]oggle' },
      { '<leader>h', group = 'Git [H]unk', mode = { 'n', 'v' } }, -- Enable gitsigns recommended keymaps first
      { 'gr', group = 'LSP Actions', mode = { 'n' } },
    },
  }

  -- [[ Colorscheme ]]
  --
  -- If you want to see what colorschemes are already installed, you can use `:Telescope colorscheme`.
  vim.pack.add { gh 'folke/tokyonight.nvim' }
  ---@diagnostic disable-next-line: missing-fields
  require('tokyonight').setup {
    styles = {
      comments = { italic = false },
      keywords = { italic = false },
    },
  }
  vim.cmd.colorscheme 'tokyonight-night'

  -- TODO, BUG, ... highlights and setting keymap:
  -- ]t [t :  next / prev TODO
  -- ]x [x :  next / prev TODO-like (TODO, FIXME, WARNING, any recognized)
  vim.pack.add { gh 'folke/todo-comments.nvim' }
  require('todo-comments').setup { signs = false }
  local todo = require 'todo-comments'
  vim.keymap.set('n', ']t', function()
    todo.jump_next { keywords = { 'TODO' } }
  end, { desc = 'Next TODO' })
  vim.keymap.set('n', '[t', function()
    todo.jump_prev { keywords = { 'TODO' } }
  end, { desc = 'Previous TODO' })
  vim.keymap.set('n', ']x', function()
    todo.jump_next {}
  end, { desc = 'Next TODO-like' })
  vim.keymap.set('n', '[x', function()
    todo.jump_prev {}
  end, { desc = 'Previous TODO-like' })

  -- [[ mini.nvim ]]
  vim.pack.add { gh 'nvim-mini/mini.nvim' }

  require('mini.surround').setup {
    custom_surroundings = {
      c = {
        input = require('mini.surround').gen_spec.input.treesitter {
          outer = '@comment.outer',
          inner = '@comment.inner',
        },
        output = { left = '/+', right = '+/' },
      },
    },
  }
  require('mini.trailspace').setup()

  require('mini.ai').setup {
    -- Note: Avoid conflicts with the built-in incremental selection mappings
    -- on Neovim>=0.12 (see `:help treesitter-incremental-selection`).
    mappings = {
      around_next = 'aa',
      inside_next = 'ii',
    },
    n_lines = 500,
    custom_textobjects = {
      c = require('mini.ai').gen_spec.treesitter {
        a = '@comment.outer',
        i = '@comment.inner',
      },
    },
  }

  local statusline = require 'mini.statusline'
  statusline.setup { use_icons = vim.g.have_nerd_font }
  --- @diagnostic disable-next-line: duplicate-set-field
  statusline.section_location = function(args)
    if MiniStatusline.is_truncated(args.trunc_width) then
      return '%l|%2v'
    end
    return '%L│%2v|%-2{virtcol("$") - 1}'
  end
end

-- ============================================================
-- SECTION 4: SEARCH & NAVIGATION
-- Telescope setup, keymaps, LSP picker mappings
-- ============================================================
do
  ---@type (string|vim.pack.Spec)[]
  local telescope_plugins = {
    gh 'nvim-lua/plenary.nvim',
    gh 'nvim-telescope/telescope.nvim',
    gh 'nvim-telescope/telescope-ui-select.nvim',
  }
  if vim.fn.executable 'make' == 1 then
    table.insert(telescope_plugins, gh 'nvim-telescope/telescope-fzf-native.nvim')
  end

  vim.pack.add(telescope_plugins)
  require('telescope').setup {
    extensions = {
      ['ui-select'] = { require('telescope.themes').get_dropdown() },
    },
  }

  pcall(require('telescope').load_extension, 'fzf')
  pcall(require('telescope').load_extension, 'ui-select')

  local builtin = require 'telescope.builtin'
  -- First the single line ones.
  vim.keymap.set('n', '<leader>sh', builtin.help_tags, { desc = '[S]earch [H]elp' })
  vim.keymap.set('n', '<leader>sk', builtin.keymaps, { desc = '[S]earch [K]eymaps' })
  vim.keymap.set('n', '<leader>ss', builtin.builtin, { desc = '[S]earch [S]elect Telescope' })
  vim.keymap.set({ 'n', 'v' }, '<leader>sw', builtin.grep_string, { desc = '[S]earch current [W]ord' })
  vim.keymap.set('n', '<leader>sg', builtin.live_grep, { desc = '[S]earch by [G]rep' })
  vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' })
  vim.keymap.set('n', '<leader>sr', builtin.resume, { desc = '[S]earch [R]esume' })
  vim.keymap.set('n', '<leader>s.', builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
  vim.keymap.set('n', '<leader>sc', builtin.commands, { desc = '[S]earch [C]ommands' })
  vim.keymap.set('n', '<leader><leader>', builtin.buffers, { desc = '[ ] Find existing buffers' })
  vim.keymap.set('n', '<leader>sm', builtin.marks, { desc = '[S]earch [M]arks' })
  vim.keymap.set('n', '<leader>st', ':TodoTelescope<CR>', { desc = "[S]earch [T]odo's" })

  vim.keymap.set('n', '<leader>sf', function()
    builtin.find_files { hidden = true, file_ignore_patterns = { '^.git/' } }
  end, { desc = '[S]earch [F]iles' })
  vim.keymap.set('n', '<leader>sF', function()
    builtin.find_files { no_ignore = true, hidden = true }
  end, { desc = '[S]earch [F]iles (no ignore)' })

  -- Override default behavior and theme when searching
  vim.keymap.set('n', '<leader>/', builtin.current_buffer_fuzzy_find, { desc = '[/] Search current buffer' })
  -- Only helpful when working from a base dir with too many children (ex. ~)
  -- or when including open files that are outside of the current dir (and not
  -- fallback to searching all recent files).
  vim.keymap.set('n', '<leader>s/', function()
    require('telescope.builtin').grep_string {
      grep_open_files = true,
      search = '',
      only_sort_text = true,
      prompt_title = 'Fuzzy Find inside All Open Files',
    }
  end, { desc = '[S]earch [/] open files fuzzily' })

  -- Shortcut for searching Neovim configuration files
  vim.keymap.set('n', '<leader>sn', function()
    builtin.find_files { cwd = vim.fn.stdpath 'config' }
  end, { desc = '[S]earch [N]eovim files' })

  -- Add Telescope-based LSP pickers when an LSP attaches to a buffer.
  -- If you later switch picker plugins, this is where to update these mappings.
  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('telescope-lsp-attach', { clear = true }),
    callback = function(event)
      local buf = event.buf

      -- Find references for the word under your cursor.
      vim.keymap.set('n', 'grr', builtin.lsp_references, { buffer = buf, desc = '[G]oto [R]eferences' })

      -- Jump to the implementation of the word under your cursor.
      -- Useful when your language has ways of declaring types without an actual implementation.
      vim.keymap.set('n', 'gri', builtin.lsp_implementations, { buffer = buf, desc = '[G]oto [I]mplementation' })

      -- Jump to the definition of the word under your cursor.
      -- This is where a variable was first declared, or where a function is defined, etc.
      -- To jump back, press <C-t>.
      vim.keymap.set('n', 'grd', builtin.lsp_definitions, { buffer = buf, desc = '[G]oto [D]efinition' })
      -- new tab with go to definition split view
      vim.keymap.set('n', 'grsd', function()
        vim.cmd 'tab split' -- duplicate current buffer in new tab
        vim.cmd 'vsplit' -- create right-hand window
        builtin.lsp_definitions()
      end, {
        buffer = buf,
        desc = '[G]oto Definition in New Tab [S]plit',
      })
      -- Fuzzy find all the symbols in your current document.
      -- Symbols are things like variables, functions, types, etc.
      vim.keymap.set('n', 'gO', builtin.lsp_document_symbols, { buffer = buf, desc = 'Open Document Symbols' })

      -- Fuzzy find all the symbols in your current workspace.
      -- Similar to document symbols, except searches over your entire project.
      vim.keymap.set('n', 'gW', builtin.lsp_dynamic_workspace_symbols, { buffer = buf, desc = 'Open Workspace Symbols' })

      -- Jump to the type of the word under your cursor.
      -- Useful when you're not sure what type a variable is and you want to see
      -- the definition of its *type*, not where it was *defined*.
      vim.keymap.set('n', 'grt', builtin.lsp_type_definitions, { buffer = buf, desc = '[G]oto [T]ype Definition' })
    end,
  })
end

-- ============================================================
-- SECTION 5: LSP
-- LSP keymaps, server configuration, Mason tools installations
-- ============================================================
do
  -- [[ LSP Configuration ]]
  vim.pack.add { gh 'j-hui/fidget.nvim' } -- lsp status updates in the corner
  require('fidget').setup {}

  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
    callback = function(event)
      -- helper func
      local map = function(keys, func, desc, mode)
        mode = mode or 'n'
        vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
      end
      -- Rename the variable under your cursor.
      map('grn', vim.lsp.buf.rename, '[R]e[n]ame')
      -- Code actions (get suggestions list from LSP -> fix imports, ...)
      map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })
      -- Different from grd Goto [D]efinition: decl is in .h in C.
      map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

      -- Highlight references of same word after a while (and clear it).
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if client and client:supports_method('textDocument/documentHighlight', event.buf) then
        local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
        vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
          buffer = event.buf,
          group = highlight_augroup,
          callback = vim.lsp.buf.document_highlight,
        })
        vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
          buffer = event.buf,
          group = highlight_augroup,
          callback = vim.lsp.buf.clear_references,
        })
        vim.api.nvim_create_autocmd('LspDetach', {
          group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
          callback = function(event2)
            vim.lsp.buf.clear_references()
            vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
          end,
        })
      end

      -- Toggle inlay hints (shift code so start turned off and easy toggle).
      if client and client:supports_method('textDocument/inlayHint', event.buf) then
        map('<leader>th', function()
          vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf })
        end, '[T]oggle Inlay [H]ints')
      end
    end,
  })

  -- Enable the following language servers (list gets auto installed)
  local servers = {
    clangd = {
      cmd = { 'clangd', '--function-arg-placeholders=0' },
    },
    serve_d = {
      cmd = { 'serve-d' },
      filetypes = { 'd', 'di', 'sdl' },
      -- When compilers installed with dlang's install.sh: the ldc and dmd dirs
      -- have none of the default root_markers, so it's not indexed once the
      -- stdlib source files are entered => stdlib is not navigatable with lsp
      -- help.
      -- Add root_markers for ldc2 dir (import) and dmd dir (phobos).
      root_markers = { 'dub.json', 'dub.sdl', '.git', 'import', 'phobos' },
      on_init = function(client)
        client.server_capabilities.documentFormattingProvider = false
        client.server_capabilities.documentRangeFormattingProvider = false
      end,
    },
    gopls = {},

    -- Special Lua Config, as recommended by neovim help docs
    lua_ls = {
      on_init = function(client)
        client.server_capabilities.documentFormattingProvider = false -- Disable formatting (formatting is done by stylua)

        if client.workspace_folders then
          local path = client.workspace_folders[1].name
          if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then
            return
          end
        end

        client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
          runtime = {
            version = 'LuaJIT',
            path = { 'lua/?.lua', 'lua/?/init.lua' },
          },
          workspace = {
            checkThirdParty = false,
            -- Note: this is a lot slower and will cause issues when working on your own configuration.
            --  See https://github.com/neovim/nvim-lspconfig/issues/3189
            library = vim.tbl_extend('force', vim.api.nvim_get_runtime_file('', true), {
              '${3rd}/luv/library',
              '${3rd}/busted/library',
            }),
          },
        })
      end,
      ---@type lspconfig.settings.lua_ls
      settings = {
        Lua = {
          format = { enable = false }, -- Disable formatting (formatting is done by stylua)
        },
      },
    },
  }

  vim.pack.add {
    gh 'neovim/nvim-lspconfig',
    gh 'mason-org/mason.nvim',
    gh 'mason-org/mason-lspconfig.nvim',
    gh 'WhoIsSethDaniel/mason-tool-installer.nvim',
  }

  -- auto install LSP's
  require('mason').setup {}
  local ensure_installed = {} -- = vim.tbl_keys(servers or {})
  for name, server in pairs(servers) do
    if server.cmd then
      if vim.fn.executable(server.cmd[1]) == 0 then
        table.insert(ensure_installed, name)
      end
    else
      table.insert(ensure_installed, name)
    end
  end
  -- Here: can only add by name, if require vim.lsp.config, they need to go
  -- into the 'servers' table.
  vim.list_extend(ensure_installed, {
    'stylua',
  })

  require('mason-tool-installer').setup { ensure_installed = ensure_installed }

  for name, server in pairs(servers) do
    vim.lsp.config(name, server)
    vim.lsp.enable(name)
  end
end

-- ============================================================
-- SECTION 6: FORMATTING
-- conform.nvim setup and keymap
-- ============================================================
do
  -- [[ Formatting ]]
  vim.pack.add { gh 'stevearc/conform.nvim' }
  require('conform').setup {
    notify_on_error = false,
    format_on_save = function(bufnr)
      local enabled_filetypes = { -- ft for autoformat on save
        lua = true,
        go = true,
      }
      if enabled_filetypes[vim.bo[bufnr].filetype] then
        return { timeout_ms = 500 }
      else
        return nil
      end
    end,
    default_format_opts = {
      -- External formatter if configured below, else LSP (disable LSP with 'false')
      lsp_format = 'fallback',
    },
    formatters_by_ft = {
      lua = { 'stylua' },
      d = { 'pleach' },
    },
    formatters = {
      stylua = {
        prepend_args = {
          '--no-editorconfig',
          '--indent-type',
          'Spaces',
          '--indent-width',
          '2',
          '--quote-style',
          'AutoPreferSingle',
        },
      },
      pleach = {
        command = 'pleach',
        args = { '--stdin-filename', '$FILENAME' },
        stdin = true,
        range_args = function(_, ctx)
          return { '--stdin-filename', '$FILENAME', '--lines', ctx.range.start[1] .. ':' .. ctx.range['end'][1] }
        end,
      },
    },
  }

  vim.keymap.set({ 'n' }, '<leader>f', function()
    require('conform').format { async = true }
  end, { desc = '[F]ormat buffer' })
  vim.keymap.set('v', '<leader>f', function()
    require('conform').format { async = true }
    vim.api.nvim_input '<Esc>' -- leave visual mode, as after a yank
  end, { desc = '[F]ormat selection' })
end

-- ============================================================
-- SECTION 7: AUTOCOMPLETE & SNIPPETS
-- blink.cmp and luasnip setup
-- ============================================================
do
  -- [[ Snippet Engine ]]
  vim.pack.add { { src = gh 'L3MON4D3/LuaSnip', version = vim.version.range '2.*' } }
  require('luasnip').setup {}
  -- rafamadriz/friendly-snippets contains a ton, I don't want that many but
  -- can use for lookups of how to write them.

  -- [[ Autocomplete Engine ]]
  vim.pack.add { { src = gh 'saghen/blink.cmp', version = vim.version.range '1.*' } }
  require('blink.cmp').setup {
    keymap = {
      -- Snippets forward, backward and select (=> jump to next $1 $2 ...) is
      -- probably deactivated by this atm (supposed to for now).
      -- Also: have not found where scroll_documentation_up/down is used.
      preset = 'none',
      ['<C-space>'] = { 'show', 'show_documentation', 'hide_documentation' },
      ['<C-e>'] = { 'hide', 'fallback' },
      ['<C-y>'] = { 'select_and_accept', 'fallback' },

      ['<C-n>'] = { 'select_next', 'fallback_to_mappings' },
      ['<C-p>'] = { 'select_prev', 'fallback_to_mappings' },

      ['<C-k>'] = { 'show_signature', 'hide_signature', 'fallback' },
    },
    appearance = {
      nerd_font_variant = 'mono',
    },
    completion = {
      documentation = { auto_show = false, auto_show_delay_ms = 500 },
    },
    sources = {
      default = { 'lsp', 'path', 'snippets' },
    },
    fuzzy = { implementation = 'rust' },
    signature = { enabled = true },

    -- TODO: add my own snippets (or wherever, ... want my snippets)
    snippets = { preset = 'luasnip' },
  }

  -- Have cmdline suggestions use blink.cmp automatically.
  vim.api.nvim_create_autocmd('CmdlineChanged', {
    pattern = [=[[:/\?]]=],
    callback = function()
      require('blink.cmp').show()
    end,
  })
  local search_group = vim.api.nvim_create_augroup('SearchCmdlinePum', { clear = true })
  vim.api.nvim_create_autocmd('CmdlineEnter', {
    group = search_group,
    pattern = [=[[/\?]]=],
    callback = function()
      vim.opt.pumheight = 8
    end,
  })
  vim.api.nvim_create_autocmd('CmdlineLeave', {
    group = search_group,
    pattern = [=[[/\?]]=],
    callback = function()
      vim.opt.pumheight = vim.go.pumheight
    end,
  })
end

-- ============================================================
-- SECTION 8: TREESITTER
-- Parser installation, syntax highlighting, folds, indentation
-- ============================================================
do
  -- [[ Configure Treesitter ]]
  vim.pack.add { { src = gh 'nvim-treesitter/nvim-treesitter' } }
  local parsers = {
    'bash',
    'c',
    'd',
    'diff',
    'git_config',
    'git_rebase',
    'gitcommit',
    'gitignore',
    'go',
    'gomod',
    'gosum',
    'gotmpl',
    'html',
    'lua',
    'luadoc',
    'markdown',
    'markdown_inline',
    'query',
    'vim',
    'vimdoc',
  }
  require('nvim-treesitter').install(parsers)

  -- grammar helper
  vim.pack.add { { src = gh 'romus204/tree-sitter-manager.nvim' } }
  require('tree-sitter-manager').setup {}

  ---@param buf integer
  ---@param language string
  local function treesitter_try_attach(buf, language)
    -- Check if a parser exists and load it
    if not vim.treesitter.language.add(language) then
      return
    end
    -- Enable syntax highlighting and other treesitter features
    vim.treesitter.start(buf, language)

    -- treesitter based indentation: if available and not disabled below
    local disabled = {
      bash = true,
      d = true,
    }
    if not disabled[language] then
      local has_indent_query = vim.treesitter.query.get(language, 'indents') ~= nil
      if has_indent_query then
        vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end
    end
  end

  local available_parsers = require('nvim-treesitter').get_available()
  vim.api.nvim_create_autocmd('FileType', {
    callback = function(args)
      local buf, filetype = args.buf, args.match

      local language = vim.treesitter.language.get_lang(filetype)
      if not language then
        return
      end

      local installed_parsers = require('nvim-treesitter').get_installed 'parsers'

      if vim.tbl_contains(installed_parsers, language) then
        treesitter_try_attach(buf, language)
      elseif vim.tbl_contains(available_parsers, language) then
        require('nvim-treesitter').install(language):await(function()
          treesitter_try_attach(buf, language)
        end)
      else
        treesitter_try_attach(buf, language)
      end
    end,
  })
end

-- ============================================================
-- SECTION 9: OPTIONAL EXAMPLES / NEXT STEPS
-- kickstart.plugins.* examples
-- ============================================================
do
  require 'kickstart.plugins.autopairs'
  require 'kickstart.plugins.gitsigns' -- adds gitsigns recommended keymaps

  -- TODO: test and keep or remove
  --
  -- require 'kickstart.plugins.debug'
  --
  -- -- potentially complex setup (every language linting), currently done with
  -- -- scripts (have one for build and run anyways, lint step is first)
  -- require 'kickstart.plugins.lint'

  -- Add custom plugins here: lua/custom/plugins/
  -- This keeps the kickstart nvim file easy to port (some small adjustments so
  -- don't 'git pull'.
  require 'custom.plugins'

  -- Set up tree sitter folding.  Has to be at the bottom or everything is
  -- closed on startup.
  vim.wo.foldmethod = 'expr'
  vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
  vim.opt.foldlevelstart = 99

  -- Additional filetypes to be recognized.
  vim.filetype.add {
    extension = {
      di = 'd',
    },
    pattern = {
      ['.*[dD]ockerfile.*'] = 'dockerfile',
    },
  }

  -- Autocmd to set cwd to dir if nvim was called like this: nvim path/to/dir
  vim.api.nvim_create_autocmd('VimEnter', {
    desc = 'Set nvim cwd to dir that was given as arg.',
    callback = function()
      local args = vim.fn.argv()
      if #args == 1 and vim.fn.isdirectory(args[1]) == 1 then
        vim.cmd('cd ' .. vim.fn.fnameescape(args[1]))
      end
    end,
  })

  -- User command to reload config
  vim.api.nvim_create_user_command('ReloadConfig', function()
    for name, _ in pairs(package.loaded) do
      if name:match '^config' then
        package.loaded = nil
      end
    end
    dofile(vim.env.MYVIMRC)
    print 'Config reloaded'
  end, {})

  -- Indentation and Tabs
  -- indent in different modes; note: currently no good way to insert mid-line tab
  vim.keymap.set('n', '<Tab>', '>>', { desc = 'Indent line' })
  vim.keymap.set('i', '<Tab>', '<C-t>', { desc = 'Indent line' })
  vim.keymap.set('v', '<Tab>', '>gv', { desc = 'Indent selection' })
  -- de-indent in different modes
  vim.keymap.set('n', '<S-Tab>', '<<', { desc = 'Unindent line' })
  vim.keymap.set('i', '<S-Tab>', '<C-d>', { desc = 'Unindent line' })
  vim.keymap.set('v', '<S-Tab>', '<gv', { desc = 'Unindent selection' })
  -- new tab and close
  vim.keymap.set({ 'n', 'i', 'v' }, '<C-t>', '<cmd>tabnew<CR>', { desc = 'Open new tab' })
  vim.keymap.set({ 'n', 'i' }, '<M-w>', '<cmd>tabclose<CR>', { desc = 'Close current tab' })
  -- new tab same buffer
  vim.keymap.set({ 'n', 'i', 'v' }, '<M-t>', '<cmd>tab split<CR>', { desc = 'Open current buffer in new tab' })
end
