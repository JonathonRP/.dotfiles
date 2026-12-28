-- LazyVim add-on: editing behavior only, with no colorscheme or theme settings.
local home = vim.env.HOME or vim.env.USERPROFILE or vim.uv.os_homedir() or ""
local omnisharp = home ~= "" and (home .. "/.local/share/nvim-vim-port/omnisharp/OmniSharp") or ""
if omnisharp == "" or vim.fn.executable(omnisharp) ~= 1 then
  omnisharp = vim.fn.exepath("OmniSharp")
end
if omnisharp == "" then
  omnisharp = vim.fn.exepath("omnisharp")
end

local function editing_options()
  vim.opt.expandtab = true
  vim.opt.tabstop = 2
  vim.opt.shiftwidth = 2
  vim.opt.softtabstop = -1
  vim.opt.autoindent = true
  vim.opt.number = true
  vim.opt.ruler = true
  vim.opt.cursorline = true
  vim.opt.errorbells = false
  vim.opt.visualbell = true
end

local function editing_keys()
  for _, chord in ipairs({ "jk", "kj" }) do
    vim.keymap.set({ "i", "c", "x", "s" }, chord, "<C-c>", { desc = "Cancel / leave mode" })
  end

  local function explorer(toggle)
    local file = vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) or ""
    local dir = file ~= "" and vim.fs.dirname(file) or vim.uv.cwd()
    -- Pass paths as data so spaces and special characters are handled correctly.
    require("neo-tree.command").execute({
      source = "filesystem", position = "left", action = "focus", toggle = toggle,
      dir = dir, reveal_file = file ~= "" and file or nil,
    })
  end
  vim.keymap.set("n", "sf", function() explorer(true) end, { desc = "Toggle file tree" })
  vim.keymap.set("n", "fi", function() explorer(false) end, { desc = "Reveal file in tree" })
  vim.keymap.set("n", "<leader>ve", function()
    vim.cmd.edit(vim.fn.stdpath("config") .. "/init.lua")
  end, { desc = "Edit Neovim config" })
  vim.keymap.set("n", "<leader>vr", function()
    local root = vim.fn.stdpath("config") .. "/lua/config/"
    for _, file in ipairs({ "options.lua", "keymaps.lua" }) do
      if vim.uv.fs_stat(root .. file) then
        dofile(root .. file)
      end
    end
    editing_options()
    editing_keys()
    vim.notify("Reloaded editing options and keymaps. Restart for plugin changes.")
  end, { desc = "Reload editing options and shortcuts" })
end

return {
  {
    "LazyVim/LazyVim",
    init = function()
      editing_options()
      vim.api.nvim_create_autocmd("User", {
        pattern = "VeryLazy",
        once = true,
        callback = editing_keys,
      })
    end,
  },
  { import = "lazyvim.plugins.extras.editor.neo-tree" },
  {
    "tpope/vim-surround",
    commit = "3d188ed2113431cf8dac77be61b842acb64433d9",
    lazy = false,
  },
  {
    "tpope/vim-fugitive",
    commit = "3b753cf8c6a4dcde6edee8827d464ba9b8c4a6f0",
    cmd = { "Git", "Gdiffsplit", "Gread", "Gwrite", "Ggrep", "Gclog" },
  },
  {
    "nvim-neo-tree/neo-tree.nvim",
    opts = {
      filesystem = {
        window = {
          mappings = {
            ["h"] = "navigate_up",
            ["l"] = "open",
            ["E"] = "open_vsplit",
            ["K"] = "add_directory",
            ["N"] = "add",
            ["c"] = "copy_to_clipboard",
            ["m"] = "cut_to_clipboard",
            ["p"] = "paste_from_clipboard",
            ["yy"] = function(state)
              vim.fn.setreg('"', state.tree:get_node():get_id())
            end,
            ["."] = "toggle_hidden",
            ["S"] = "order_by_modified",
            ["<C-l>"] = "refresh",
            ["<C-g>"] = "show_file_details",
          },
        },
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        omnisharp = {
          enabled = vim.fn.executable(omnisharp) == 1,
          mason = false,
          cmd = { omnisharp, "-z", "--hostPID", tostring(vim.fn.getpid()), "DotNet:enablePackageRestore=false", "--encoding", "utf-8", "--languageserver" },
          settings = { RoslynExtensionsOptions = {
            EnableAnalyzersSupport = true, EnableImportCompletion = true, AnalyzeOpenDocumentsOnly = true,
          } },
        },
      },
    },
  },
}
