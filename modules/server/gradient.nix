{ config, pkgs, vars, lib, gradient, ... }:
with lib;
{
  imports = [
    gradient.nixosModules.default
    gradient.nixosModules.client # for pull-deploy
  ];
  disabledModules = [
    "services/continuous-integration/gradient/default.nix"
    "services/continuous-integration/gradient/worker.nix"
  ];


  options = {
    gradient-ci = {
      enable = mkOption {
        type = types.bool;
        default = false;
      };
    };
  };
  config = mkIf (config.gradient-ci.enable) {
    services.gradient = {
      enable = true;
      domain = "gradient.${vars.domain}";
      secrets.jwtFile = "/run/secrets/gradient/jwt";
      secrets.cryptFile = "/run/secrets/gradient/crypt";
      postgres.enable = true;
      worker.enable = true;
      proto.public = true;
      state = {
        users.admin = {
          email = "info@${vars.domain}";
          password_file = "/run/secrets/gradient/admin-password";
          superuser = true;
        };
        projects.nix-fleet = { created_by = "admin"; private_key_file = "/run/secrets/gradient/project-ssh-key"; };
        caches.fleet-cache = {
          public = true;
          created_by = "admin";
          signing_key_file = "/run/secrets/gradient/cache-signing-file";
          projects = [ "nix-fleet" ];
          upstream_caches = [
            {
              active = true;
              display_name = "cache.nixos.org";
              public_key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
              type = "external";
              url = "https://cache.nixos.org";
            }
            {
              active = true;
              display_name = "cache.gradient.ci";
              public_key = "public.gradient.ci-main:qmxRE+saUvhNa3jqaCMWje+feVU77TjABchZrPGf7A8=";
              type = "external";
              url = "https://public.gradient.ci/cache/main";
            }
          ];
        };
        tasks = {
          deploy = {
            project = "nix-fleet";
            created_by = "admin";
            repository = "https://github.com/${vars.user}/nixos-config.git";
            git_host_connection = "github-${vars.user}";
            report_status = true;
            wildcard = [ "packages.x86_64-linux.**" "nixosConfigurations.*.config.system.build.toplevel" ];
            triggers = [
              { type = "reporter_push"; config.branches = [ "master" ]; }
            ];
            actions = [
            ];
          };
          build = {
            project = "nix-fleet";
            created_by = "admin";
            repository = "https://github.com/${vars.user}/nixos-config.git";
            git_host_connection = "github-${vars.user}";
            report_status = true;
            wildcard = [ "packages.x86_64-linux.**" "nixosConfigurations.*.config.system.build.toplevel" ];
            triggers = [
              { type = "reporter_pull_request"; config.branches = [ ]; }
            ];
            actions = [
            ];
            flake_input_overrides = {
              "*".keep_url = true;
            };
          };
        };
        workers.vps = {
          worker_id = "a0a70927-208f-4f58-b3d9-be931ac791de";
          projects = [ "nix-fleet" ];
          token_file = "/run/secrets/gradient/workers-token";
        };
        git_host_connections."github-${vars.user}" = {
          owner = "instance";
          git_host_type = "github";
          installation_id = 183856560;
          account_login = vars.user;
          reports_status = true;
          created_by = "admin";
        };

      };
      githubApp = {
        enable = true;
        id = 5453140;
        privateKeyFile = "/run/secrets/gradient/github-app.pem";
        webhookSecretFile = "/run/secrets/gradient/github-app-webhook";
      };
    };
    services.postgresql.package = pkgs.postgresql_19;
  };
}
