{ config, lib, pkgs, vars, ... }:

let
  inherit (lib) mkOption mkIf types;
  seafilePath = "/home/${vars.user}/git/seafile-docker-ce";
in
#external nas storage is a two step installation process. adapt docker-compose.yml
  #- /mnt/nas/seafile-data:/shared/seafile/seafile-data #folder needs to be non existent for setup new db.. uncomment after first startup!
{
  options.seafile = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable Dockerized Seafile service";
    };
  };

  config = mkIf config.seafile.enable {
    #make sure folder exists
    systemd.tmpfiles.rules = [
      "d /home/${vars.user}/git 0755 ${vars.user} users -"
      "d ${seafilePath} 0755 ${vars.user} users -"
    ];
    # Clone the repo if not already done (optional, or manage manually)
    systemd.services.seafile-setup = {
      description = "Initial clone of seafile-docker-ce repository";
      wantedBy = [ "multi-user.target" ];
      before = [ "seafile-docker-compose.service" ];
      serviceConfig = {
        Type = "oneshot";
        User = vars.user;
        WorkingDirectory = "/home/${vars.user}/git";
        ExecStart = pkgs.writeShellScript "seafile-clone-once" ''
          set -e
          if [ ! -d "${seafilePath}/.git" ]; then
            ${pkgs.git}/bin/git clone https://github.com/caldetas/seafile-docker-ce.git ${seafilePath}
          fi
        '';

      };
    };

    # SOPS secret for .env
    sops.secrets."seafile/.env" = {
      sopsFile = ./../../secrets/hosts/nixcz.yaml;
      group = "users";
      owner = "${vars.user}";
    };
    systemd.services.link-seafile-env = {
      wantedBy = [ "multi-user.target" "seafile-docker-compose.service" ];
      requires = [ "docker.service" "seafile-setup.service" ];
      after = [ "sops-nix.service" "seafile-setup.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = pkgs.writeShellScript "link-env" ''
          ln -sf /run/secrets/seafile/.env /home/${vars.user}/git/seafile-docker-ce/.env
        '';
      };
    };
    # Docker Compose service
    systemd.services."seafile-docker-compose" = {
      wantedBy = [ "multi-user.target" ];
      after = [
        "network-online.target"
        "docker.service"
        "link-seafile-env.service"
        "seafile-setup.service"
      ];
      requires = [
        "network-online.target"
        "docker.service"
        "link-seafile-env.service"
        "seafile-setup.service"
      ];
      unitConfig.ConditionPathExists = "/run/secrets/seafile/.env";
      serviceConfig = {
        WorkingDirectory = seafilePath;
        ExecStartPre = "${pkgs.docker-compose}/bin/docker-compose pull";
        ExecStart = "${pkgs.docker-compose}/bin/docker-compose up";
        ExecStop = "${pkgs.docker-compose}/bin/docker-compose down";
        # Restart = "always";
        User = vars.user;
      };
    };

    # One-time setup: modify gunicorn + restart seahub
    systemd.services.seafile-postsetup = {
      description = "One-time Seafile config patch (gunicorn + CSRF)";
      after = [ "seafile-docker-compose.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart =
          pkgs.writeShellScript "seafile-postsetup" ''
            set -e
            if [ ! -f "${seafilePath}/.setup" ]; then
                echo "Waiting for container to be ready to execute seafile-postsetup.."
                ${pkgs.coreutils}/bin/sleep 30
                ${pkgs.docker}/bin/docker exec seafile sed -i 's/bind = "127.0.0.1:8000"/bind = "0.0.0.0:8000"/' /opt/seafile/conf/gunicorn.conf.py
                echo "CSRF_TRUSTED_ORIGINS = ['https://seafile.${vars.domain}']" | ${pkgs.coreutils}/bin/tee -a ${seafilePath}/data/seafile/conf/seahub_settings.py > /dev/null
                ${pkgs.docker}/bin/docker exec seafile /opt/seafile/seafile-server-latest/seahub.sh restart
                ${pkgs.coreutils}/bin/touch ${seafilePath}/.setup
            else
                echo "not executing seafile-postsetup.."
            fi
          '';
      };
    };

    # Nginx reverse proxy
    services.nginx = {
      enable = true;
      virtualHosts = {
        "seafile.${vars.domain}" = {
          enableACME = true;
          forceSSL = true;
          locations = {
            "/" = {
              proxyPass = "http://127.0.0.1:8000";
              extraConfig = ''
                proxy_set_header X-Real-IP $remote_addr;
                proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                proxy_set_header X-Forwarded-Host $server_name;
              '';
            };
            "/seafhttp" = {
              proxyPass = "http://127.0.0.1:8082";
              extraConfig = ''
                rewrite ^/seafhttp(.*)$ $1 break;
                client_max_body_size 0;
                proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                proxy_connect_timeout 36000s;
                proxy_read_timeout 36000s;
                proxy_send_timeout 36000s;
                send_timeout 36000s;
              '';
            };
          };
        };
        "oods.${vars.domain}" = {
          enableACME = true;
          forceSSL = true;
          locations = {
            "/" = {
              proxyPass = "http://127.0.0.1:8081";
              extraConfig = ''
                proxy_set_header X-Real-IP $remote_addr;
                proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                proxy_set_header X-Forwarded-Host $server_name;
              '';
            };
          };
        };
      };
    };
  };
  /*

    #for onlyoffice appended the following vars to seafile-docker-ce/data/seafile/conf/seahub_settings.py

    TIME_ZONE = 'Europe/Zurich'
    FILE_SERVER_ROOT = 'https://seafile.caldetas.com/seafhttp'
    CSRF_TRUSTED_ORIGINS = ['https://seafile.caldetas.com', 'https://oods.caldetas.com']
    ENABLE_ONLYOFFICE = True
    VERIFY_ONLYOFFICE_CERTIFICATE = True
    ONLYOFFICE_FORCE_SAVE = True # user save saves to file, default is save upon closing tab

    ONLYOFFICE_INNER_URL = 'http://seafile/seafhttp'
    ONLYOFFICE_DOCUMENT_CALLBACK = 'http://seafile/seahub/api2/onlyoffice/callback'
    ONLYOFFICE_APIJS_URL = 'https://oods.caldetas.com/web-apps/apps/api/documents/api.js'
    ONLYOFFICE_FILE_EXTENSION = (
    'doc', 'docx', 'pdf', 'ppt', 'pptx', 'xls', 'xlsx',
    'odt', 'fodt', 'odp', 'fodp', 'ods', 'fods'
    )
    ONLYOFFICE_EDIT_FILE_EXTENSION = ('docx', 'pdf', 'pptx', 'xlsx')
    ONLYOFFICE_JWT_SECRET = 'REDACTED'  # must match ONLYOFFICE_JWT_SECRET in .env

    EMAIL_USE_TLS = True
    EMAIL_HOST = 'smtp.example.com'        # smpt server
    EMAIL_HOST_USER = 'username@example.com'    # username and domain
    EMAIL_HOST_PASSWORD = 'password'    # password
    EMAIL_PORT = 587
    DEFAULT_FROM_EMAIL = EMAIL_HOST_USER
    SERVER_EMAIL = EMAIL_HOST_USER


    #and to doker-compose.yml

    onlyoffice-documentserver:
    ports:
      - "8081:80"
    image: onlyoffice/documentserver:latest
    restart: unless-stopped
    container_name: seafile-oods
    #volumes:
      # Optional: see https://manual.seafile.com/12.0/extension/only_office/
      #- ${ONLYOFFICE_CONFIG:-./data/onlyoffice/local.conf}:/etc/onlyoffice/documentserver/local.json
    environment:
      - JWT_ENABLED=true
      - JWT_SECRET=${ONLYOFFICE_JWT_SECRET:-Supers3cr3t}
    networks:
      - seafile-net

  */
}
