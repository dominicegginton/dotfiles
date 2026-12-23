{ config
, lib
, hostname
, ...
}:

with config.lib.topology;

let
  isNotUserspaceNetworking = config.services.tailscale.interfaceName != "userspace-networking";
in

{
  networking = {
    hostName = lib.mkDefault hostname;
    useDHCP = lib.mkDefault true;
    # Use modern nftables for firewall backend
    nftables.enable = lib.mkDefault true;
    firewall = {
      enable = lib.mkDefault true;
      # Trust all traffic from the Tailscale interface
      trustedInterfaces = lib.mkDefault (
        lib.optional isNotUserspaceNetworking config.services.tailscale.interfaceName
      );
      # Loose reverse path filtering for Tailscale compatibility
      checkReversePath = lib.mkDefault "loose";
    };

    wireless = lib.mkIf (!config.wsl.enable) {
      fallbackToWPA2 = true;
      userControlled.enable = true;
      userControlled.group = "wheel";
      # Use iwd for modern wireless management
      iwd = {
        enable = true;
        settings = {
          IPv6.Enabled = true;
          Settings.AutoConnect = true;
          General.PowerSave = false; # Prioritize performance over battery
        };
      };
    };

    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      unmanaged = lib.mkIf (!config.wsl.enable) [ "wlp108s0" ];
      wifi = lib.mkIf (!config.wsl.enable) {
        backend = "iwd";
        powersave = false;
      };
    };

    # Regional NTP servers
    timeServers = lib.mkDefault [
      "0.uk.pool.ntp.org"
      "1.uk.pool.ntp.org"
      "2.uk.pool.ntp.org"
      "3.uk.pool.ntp.org"
    ];
  };

  # Persistent storage for networking configuration and connection states
  environment.persistence."/persist".directories = lib.mkIf config.impermanence.enable [
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/iwd"
  ];

  topology.self.interfaces = {
    loopback = {
      type = "loopback";
      virtual = true;
      addresses = [
        "localhost"
        "127.0.0.1"
      ];
    };

    wlp108s0-router-wlan0 = lib.mkIf (config.networking.wireless.iwd.enable && !config.wsl.enable) {
      type = "wifi";
      addresses = [ hostname ];
      physicalConnections = [
        (mkConnection "router" "wlan0")
      ];
    };

    wlp108s0-pixel-9-hotspot = lib.mkIf (config.networking.wireless.iwd.enable && !config.wsl.enable) {
      type = "wifi";
      addresses = [ hostname ];
      physicalConnections = [
        (mkConnection "pixel-9" "hotspot")
      ];
    };
  };
}
