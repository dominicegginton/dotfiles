{ self
, lib
, config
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
    dell-latitude-7390
  ];

  # Filesystems
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/591e8f6a-01bb-4a7b-8f9d-546400359853";
    fsType = "ext4";
  };

  # Boot partition (EFI)
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/5D74-0ED5";
    fsType = "vfat";
    options = [
      "fmask=0077" # Restrict file permissions
      "dmask=0077" # Restrict directory permissions
    ];
  };

  # Swap configuration
  swapDevices = [
    {
      device = "/swapfile";
      size = 8192;
    }
  ];

  boot = {
    loader = {
      systemd-boot.enable = lib.mkDefault true;
      efi.canTouchEfiVariables = lib.mkDefault true;
    };

    # Kernel modules for hardware support
    kernelModules = [
      "kvm-intel" # Virtualization
      "vhost_vsock" # Virtio socket support
      "i2c-dev" # I2C device access
      "ddcci_backlight" # DDC/CI monitor control
      "hid-apple" # Keychron / Apple keyboard support (must be pre-loaded because lockKernelModules is active)
    ];

    # Additional kernel drivers
    extraModulePackages = [
      config.boot.kernelPackages.ddcci-driver # DDC/CI driver
    ];

    # Initrd modules for boot-time hardware access
    initrd.availableKernelModules = [
      "xhci_pci" # USB 3.0
      "ahci" # SATA
      "usb_storage" # USB storage
      "sd_mod" # SD card
      "nvme" # NVMe storage
    ];
  };

  # Enable host-specific features
  hardware.bluetooth.enable = true;
  hardware.huion.enable = true; # Huion tablet support (Digimend + huion-switcher)
  programs.vscode.enable = true;

  # Services configuration
  services = {
    thermald.enable = true; # Intel thermal management daemon
    # displayManager.velvet.enable = true;
    nix-builder.client.enable = true; # Enable Nix Distributed Build client (Machine Mesh)
    rex.enable = true; # Enable Rex terminal multiplexer server
  };

  # Graphical desktop environments
  display.gnome.enable = true;
  display.driftwm.enable = true;

  users.sssd.enable = false;
  users.ldap.enable = true;

  topology.self.hardware.info = "Workstation";
}
