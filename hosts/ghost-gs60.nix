{ self
, config
, lib
, pkgs
, hostname
, platform
, ...
}:

{
  # Set host platform
  nixpkgs.hostPlatform = lib.mkDefault platform;

  # Explicitly disable impermanence on this machine
  impermanence.enable = false;

  imports = with self.inputs.nixos-hardware.nixosModules; [
    common-pc-laptop
    common-pc-laptop-ssd
    msi-gs60
  ];

  # Disko configuration for storage layout
  disko.devices = {
    disk = {
      main = {
        device = "/dev/sdb";
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            # EFI System Partition
            ESP = {
              priority = 1;
              name = "ESP";
              start = "1M";
              end = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };
            # Btrfs root partition
            root = {
              size = "100%";
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ];
                mountpoint = "/";
                mountOptions = [ "noatime" ];
              };
            };
          };
        };
      };
      extra = {
        device = "/dev/sda";
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            data = {
              size = "100%";
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ];
                mountpoint = "/mnt/data";
                mountOptions = [ "noatime" ];
              };
            };
          };
        };
      };
    };
  };
  # Permanent Swap configuration to prevent out-of-memory issues during builds
  swapDevices = [
    {
      device = "/swapfile";
      size = 16384; # 16 GB swap file
    }
  ];

  boot = {
    initrd.availableKernelModules = [
      "xhci_pci"
      "ehci_pci"
      "ahci"
      "usb_storage"
      "sd_mod"
      "sr_mod"
    ];

    initrd.kernelModules = [ ];
    kernelModules = [
      "kvm-intel"
      "nvidia"
      "nvidia_modeset"
      "nvidia_uvm"
      "nvidia_drm"
    ];
    extraModulePackages = [ ];

    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  # Systemd configuration to prevent system from sleeping/suspending
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # Hardware services and application servers
  services = {
    # Ignore events from the lid switch to keep server online
    logind.settings.Login.HandleLidSwitch = "ignore";
    upower.ignoreLid = true;

    # Thermal daemon to regulate temperature on headless laptop server
    thermald.enable = true;

    # Headless NVIDIA GPU configuration for hardware media transcoding & compute
    xserver.videoDrivers = [ "nvidia" ];

    # Enable Tailscale Identity Provider (IdP)
    tsidp.enable = true;

    # Enable the Tailscale-backed LDAP directory
    dit0.enable = true;

    # Enable Rex terminal multiplexer server
    rex.enable = true;

    # Enable Immich Photos/Video Management Services with CUDA acceleration
    immich = {
      enable = true;
      accelerationDevices = [ "cuda" ];
      settings.ffmpeg.accel = "nvenc";
    };

    # Enable Jellyfin Media Server Services
    jellyfin.enable = true;

    # Enable Transmission BitTorrent client
    transmission = {
      enable = true;
      settings = {
        download-dir = "/mnt/data/transmission/Downloads";
        incomplete-dir = "/mnt/data/transmission/.incomplete";
      };
    };

    # Enable Frigate NVR & OD Services
    frigate = {
      enable = true;
      settings = {
        ffmpeg.hwaccel_args = "preset-nvidia-h264";
        cameras = {
          "Frontdoor" = {
            ffmpeg = {
              inputs =
                let
                  topologyData = import ../topology.nix {
                    inherit pkgs;
                    config = {
                      lib.topology = {
                        mkInternet = _: { };
                        mkRouter = _: x: x;
                        mkSwitch = _: x: x;
                        mkDevice = _: x: x;
                        mkConnection = _: _: { };
                      };
                    };
                  };
                  cameraIp = builtins.head topologyData.nodes.security-camera.interfaces.eth0.addresses;
                in
                [
                  {
                    path = "rtsp://frigate:frigate123@${cameraIp}:554/Preview_01_main";
                    roles = [ "record" ];
                  }
                  {
                    path = "rtsp://frigate:frigate123@${cameraIp}:554/Preview_01_sub";
                    roles = [ "detect" ];
                  }
                ];
            };
          };
        };
      };
    };

    # Enable Home Assistant Service
    home-assistant.enable = true;

    # Enable Taildrive File Sharing (Self-hosted Google Drive replacement)
    taildrive = {
      enable = true;
      shares = {
        "drive" = {
          path = "/mnt/data/taildrive";
          user = "dom";
          group = "users";
          mode = "0777";
        };
      };
    };

    # Enable SilverBullet Notes Services
    silverbullet.enable = true;

    # Enable VS Code Server Service
    code-server.enable = true;

    # Enable Ollama AI Service with preloaded models
    ollama = {
      enable = true;
      package = pkgs.ollama;
      loadModels = [
        "llama3.2:3b"
        "deepseek-r1:1.5b"
        "qwen2.5-coder:3b"
        "phi3.5:3.8b"
      ];
    };

    # Enable Open WebUI for Ollama
    open-webui.enable = false;

    # Enable Nix Distributed Build and Harmonia services (Machine Mesh)
    nix-builder.enable = true;
    harmonia-custom.enable = true;
  };

  # Hardware-accelerated graphics drivers for VA-API media transcoding
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver
      intel-vaapi-driver
    ];
  };

  hardware.nvidia = {
    package = config.boot.kernelPackages.nvidiaPackages.legacy_470;
    modesetting.enable = true;
    open = false;
    nvidiaSettings = false; # Disable X11 GUI settings app on headless server
    nvidiaPersistenced = true;
  };

  # Topology Definition
  topology.self = {
    hardware.info = "MSI Ghost GS60";

    # Network Interface Configuration
    interfaces.eth0 = {
      network = "ribble";
      type = "ethernet";
      addresses = [ hostname ];
      physicalConnections = [ (config.lib.topology.mkConnection "switch" "eth3") ];
    };
  };
}
