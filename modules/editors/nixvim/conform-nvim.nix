{
  flake.modules.editors.nixvim =
    { pkgs, ... }:
    {
      extraPackages = with pkgs; [
        nixfmt
        prettier
        phpPackages.php-cs-fixer
        ruff
        rustfmt
        stylua
        opentofu
      ];

      plugins = {
        conform-nvim = {
          enable = true;
          settings = {
            formatters_by_ft = {
              css = [ "prettier" ];
              html = [ "prettier" ];
              javascript = [ "prettier" ];
              json = [ "prettier" ];
              lua = [ "stylua" ];
              markdown = [ "prettier" ];
              nix = [ "nixfmt" ];
              php = [ "php_cs_fixer" ];
              python = [
                "ruff_organize_imports"
                "ruff_format"
              ];
              rust = {
                __unkeyed-1 = "rustfmt";
                lsp_fallback = true;
              };
              svelte = [ "prettier" ];
              terraform = [ "tofu_fmt" ];
              tf = [ "tofu_fmt" ];
              typescript = [ "prettier" ];
              typescriptreact = [ "prettier" ];
              vue = [ "prettier" ];
              yaml = [ "prettier" ];
            };
            format_on_save = ''
              function(bufnr)
                if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
                  return
                end
                return { timeout_ms = 5000, lsp_fallback = true }, on_format
               end
            '';
          };
        };
      };
    };
}
