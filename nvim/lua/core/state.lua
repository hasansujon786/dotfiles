local transparency = true

---@class state
---@field lsp state.Lsp
---@field completion state.Completion
local M = {}

M.theme = {
  transparency = transparency,
}

M.treesitter = {
  auto_conceal_html_class = true,
  enabled_context = true,

  parsers_by_ft = {
    markdown = { 'markdown' },
    markdown_inline = {},

    php = { 'php' },
    blade = { 'blade' },
    swift = { 'swift' },

    html = { 'html' },
    css = { 'css' },
    json = { 'json' },
    html_tags = {},
    c = { 'c' },
    cpp = { 'cpp' },

    ecma = {},
    vue = { 'vue' },
    astro = { 'astro' },
    javascript = { 'javascript' },
    typescript = { 'typescript' },
    tsx = { 'typescriptreact' },
    jsx = { 'javascriptreact' },

    dart = { 'dart' },

    go = { 'go' },
    gomod = { 'gomod' },

    gitcommit = { 'gitcommit' },
    bash = { 'sh', 'bash', 'zsh' },
    powershell = { 'ps1', 'psm1', 'psd1' },

    lua = { 'lua' },
    vim = { 'vim' },
    vimdoc = { 'help' },
    regex = {},
  },
}

M.completion = {
  module = 'blink',
}

M.picker = {
  exclude = {
    -- dotfiles
    'gui/sublime_text/',
    'nvim/tmp/archive',
    '4_archive/',
    -- projects
    -- 'android/',
    -- 'ios/',
    -- 'vendor/',
    'pubspec.lock',
  },
}

M.lsp = {
  ---lspconfig_name = {'mason_package_name'}
  essential_servers = {
    -- Frontend
    html = { 'html-lsp' },
    cssls = { 'css-lsp' },
    css_variables = { 'css-variables-language-server' },
    jsonls = { 'json-lsp' },
    eslint = { 'eslint-lsp' },
    vtsls = { 'vtsls' },
    -- ts_ls = { 'typescript-language-server' },

    -- Frameworks
    astro = { 'astro-language-server' },
    volar = { 'vue-language-server' }, -- vuels = { 'vetur-vls' },
    tailwindcss = { 'tailwindcss-language-server' },
    cssmodules_ls = { 'cssmodules-language-server' },

    -- Lsps
    bashls = { 'bash-language-server' },
    lua_ls = { 'lua-language-server' },
    vimls = { 'vim-language-server' },
    clangd = { 'clangd' },

    -- Backend
    phpantom_lsp = { 'phpantom_lsp' },
    -- laravel_lsp = { 'laravel_lsp' },
    -- intelephense = { 'intelephense' },
    -- phpactor = { 'phpactor' },
    gopls = { 'gopls' },
  },
  extra_tools = {
    'shfmt',
    'shellcheck',
    'stylua',
    'prettierd',
    'dart-debug-adapter',
    'js-debug-adapter',
    'harper-ls',
    'blade-formatter',
    'pint',
    -- 'pretty-php'
  },
  use_builtin_lsp_formatter = {},
  default_opts = {
    flags = { debounce_text_changes = 500 },
    -- capabilities = {},
  },
  linters_by_ft = {
    sh = { 'shellcheck' },
  },
  formatters_by_ft = {
    {
      filetype = {
        'javascript',
        'javascriptreact',
        'typescript',
        'typescriptreact',
        'vue',
        'css',
        'scss',
        'less',
        'html',
        'json',
        'jsonc',
        'yaml',
        'markdown',
        'markdown.mdx',
        'graphql',
        'handlebars',
      },
      formatter = {
        'biome',
        'prettierd',
        'prettier',
        stop_after_first = true,
      },
    },
    {
      filetype = 'lua',
      formatter = { 'stylua' },
    },
    {
      filetype = { 'bash', 'sh' },
      formatter = { 'shfmt' },
    },
    {
      filetype = { 'org', 'text' },
      formatter = { 'trim_whitespace' },
    },
    {
      filetype = { 'blade' },
      formatter = { 'blade-formatter' },
    },
    {
      filetype = { 'php' },
      formatter = {
        'pint', -- 'pretty-php',
      },
    },
    -- {
    --   filetype = '_', -- "_" filetypes that don't have other formatters configured.
    --   formatter = { 'trim_whitespace' },
    -- },
  },
  diagnosgic = {
    sign = {
      use_dim_bg = false,
    },
  },
}

M.ui = {
  sidebar = {
    explorer_plugin = 'neotree', -- 'snacks',
    width = 30,
    positions = {
      explorer = 'left',
    },
  },
  icons = {
    org = {
      headlines = { '◎', '◯', '■', '□', '◆', '◇', '♥', '⏾' },
    },
  },
  border = {
    style = 'rounded',
    highlight = 'DiagnosticHint',
  },
  session_autoload = false,
  fold = {
    persists = false,
  },
  neominimap = {
    width = 90,
    height = 15,
  },
  hover = {
    -- winhighlight = 'Normal:Normal,FloatBorder:FloatBorder,CursorLine:Visual,Search:None',
    winhighlight = 'Normal:NormalFloatFlat,FloatBorder:FloatBorderFlat,CursorLine:CursorLineFocus,Search:None',
    border = { '🭽', '▔', '🭾', '▕', '🭿', '▁', '🭼', '▏' },
  },
  edgy = {
    open_flutter_log_on_right = true,
  },
  neotree = {
    source_selector_style = 'minimal', -- default | minimal
  },
}

M.project = {
  repoes_path = os.getenv('REPOES') or vim.fn.expand('~/'),
  todo = {
    keyfaces = { 'TODO', 'DONE', 'INFO', 'FIXME', 'BUG', 'FIXIT', 'ISSUE', 'OPTIM', 'OPTIMIZE' },
    exclude = {
      'nvim/lua/config/lsp/servers/dartls/bloc.lua',
      'android/',
      'ios/',
      'vendor/',
      'linux/',
      'macos/',
      'web/',
      'windows/',
    },
  },
}

M.dev = {
  enabled = false,
  path = M.project.repoes_path .. '/lua',
}

return M
