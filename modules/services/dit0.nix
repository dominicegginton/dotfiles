{ lib
, config
, pkgs
, tailnet
, ...
}:

let
  cfg = config.services.dit0;
  hasSops = lib.sopsFileForHost config != null;

  dit0ConfigJson = pkgs.writeText "dit0-config.json" (
    builtins.toJSON (
      {
        inherit (cfg)
          ldap_port
          web_port
          ts_api_base_url
          ts_id
          base_dn
          ts_hostname
          data_dir
          yubico_api_url
          yubico_client_id;
        ts_api_key_file = config.sops.secrets."services/dit0/ts-api-key".path;
      }
      // lib.optionalAttrs (cfg.ts_auth_key_file != null) {
        ts_auth_key_file = config.sops.secrets."services/dit0/ts-auth-key".path;
      }
      // lib.optionalAttrs (cfg.yubico_secret_key_file != null) {
        yubico_secret_key_file = config.sops.secrets."services/dit0/yubikey-secret-key".path;
      }
    )
  );
in

{
  config = lib.mkIf cfg.enable {
    sops.secrets = lib.mkIf hasSops {
      "services/dit0/ts-api-key" = {
        sopsFile = lib.sopsFileForHost config;
        owner = "dit0";
        group = "dit0";
        restartUnits = [ "dit0.service" ];
      };
      "services/dit0/ts-auth-key" = {
        sopsFile = lib.sopsFileForHost config;
        owner = "dit0";
        group = "dit0";
        restartUnits = [ "dit0.service" ];
      };
      "services/dit0/yubikey-secret-key" = {
        sopsFile = lib.sopsFileForHost config;
        owner = "dit0";
        group = "dit0";
        restartUnits = [ "dit0.service" ];
      };
    };

    systemd.services.dit0 = {
      wants = [ "sops-nix.service" ];
      after = [ "sops-nix.service" ];
      environment.CONFIG_FILE = lib.mkForce "${dit0ConfigJson}";
    };

    # Directory Information Tree & LDAP Services
    services.dit0 = {
      base_dn = "dc=T2YHuJgy2121CNTRL";
      ldap_port = 636;
      web_port = 443;
      data_dir = "/var/lib/dit0";
      yubico_client_id = "122159";
      yubico_api_url = "https://api.yubico.com/wsapi/2.0/verify";
      ts_id = "T2YHuJgy2121CNTRL";
      ts_hostname = "dit0";
      ts_api_base_url = "https://api.tailscale.com/api/v2";
      ts_api_key_file = config.sops.secrets."services/dit0/ts-api-key".path;
      ts_auth_key_file = config.sops.secrets."services/dit0/ts-auth-key".path;
      yubico_secret_key_file = config.sops.secrets."services/dit0/yubikey-secret-key".path;
    };

    # Persistent storage for the Dit0 LDAP server
    environment.persistence."/persist".directories = lib.mkIf config.impermanence.enable [
      config.services.dit0.data_dir
    ];

    topology.self = {
      interfaces.tsnsrv-dit0 = {
        network = tailnet;
        addresses = [ "https://dit0.${tailnet}" ];
      };

      services.dit0 = {
        name = "Dit0";
        details.listen.text = "https://dit0.${tailnet}";
      };
    };
  };
}
