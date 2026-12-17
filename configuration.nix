# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      ./nas.nix
      ./coop.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "server-nas"; # Define your hostname.

  # Configure network connections interactively with nmcli or nmtui.
  networking.wireless = {
    enable = false;
    secretsFile = "/etc/nixos/wireless.secrets";
    networks."ExampleSSID".pskRaw = "ext:psk_home";
  };

  # Set your time zone.
  time.timeZone = "America/New_York";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  users.users.michael = {
    isNormalUser = true;
    # Start this user's services (the containers and Coop) at boot, without a login.
    linger = true;
    extraGroups = [ "wheel" "nas" ];
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCXfBEtNLgAO1yDLjugfVCi8M8ZjHNv+dzgwC5GsIcRwv9ORcuBg3WBmHbszVVmQblKb04J92M0kEny1aqAhSq0u5VXJXNa1EnBxzJpnzXmejJzDysjFjguD/J4UJkQcy9uQb2/x6nsP5gz8XM7Phvz2H9j7viWIkozf1fG0RDJfnV140C1He5XSvynSWE266gevlPUwmeSvyZ8zMOabrZUNMTFT+W0wro5YMUiSI9iUwOSoQjbFphsFhNQNMa5amT9pEtV4/tROItxQ7yDa3/D4m/vlMakNE9JPSITdwqJx6ZqEamBdzbNhaVx0O86uxezqwrIrAQdFieoWvrY3ns4UznBECz4MvDP8BFJsuR9llFZQkp++s+kO4MZOstcQYZEoyV9VvBuR8feqxA2/LE5NzwU5umsfWISDGaCuRf0F4FA+MYyShX0TVgqA5YuAR14kglcEUOkm+HiWcqGVs+CyJ/bxwHzos61F+OjB0g4aqitzZX4VduBUnXeg3qPe38= michael@server-nix"
    ];
  };
  users.users.rada = {
    isNormalUser = true;
    extraGroups = [ "wheel" "nas" ];
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDOel2Xlncadvw609FLiIx2+PvnWSM0REAB6fIwqKHQp5SRuQsEfgfc4J5e+wq/hr0CsMv+HsT3F/XmGPGe0MWs/p9wWAVpXPPX6kvfHFjB02mLy2QxAcL5WBPkhCYDtTQLUhcAvjAA5TlLYlyX/rjDxU+n+fFuSJeNAV3WdhhYxZmHgouyhlXbdvQJffZMGMFaI6FyNi2BFscaqVhVpSSD92/UA86n22VpWTB5CVAq75euxYLJBM4FDby55HUJ78UihL1yYcv5rPE6J7zEcsYan8qRc0REM2T73qrNYbrDs0QluKgKhtKKEJT8K3sy1+1dzLiiNnvihqVo4gui7AwVXaKml1vcwd+6i62pN5NeileEmougZyoKbx3YuLfFuqqPw0PRSpbjJ26sTWk1YBcP5FKTKTW3ymSl5EycjMr3+hb9IcIB543DxHYqMW7/D9oX4jBI27P3HZF/hyMKQeZ+JleQjMAOSs4wHUkChAH5FrvdhaQhNvH0kHYGsmxCE9ZuZg/NykAnKvFHomSN6PC5qohJFxLcvuT21JsiFxJ04pe5tdyAXhrfpyMGcvrklR7PaXPcseCtgjjjQee0NKbma0pZ0Nf6zJAb7rFT+LvoJWCJtlawo/qioGZKhkTYmjH8/mVPCRS/B4Hn25gToTZLeYz8qHYTKP7v+So8iN63Qw== rada@server-nix"
    ];
  };

  # Runs the containerized services: rootless podman, one Quadlet unit per
  # service in ~containers/.config/containers/systemd/. Lingering starts the
  # user's systemd (and so the services) at boot, without a login.
  users.users.containers = {
    isNormalUser = true;            # gives it a home and a subuid/subgid range
    description = "Rootless podman services";
    linger = true;
  };

  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    defaultNetwork.settings.dns_enabled = true;  # containers resolve each other by name
    autoPrune.enable = true;
  };

  nixpkgs.config.allowUnfree = true;
  
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    tree
    vim
    wget
    claude-code
    git
    gh
    powertop
    pciutils
    lm_sensors
    linuxPackages.turbostat
    # TurboAda, pinned to a commit; brings its own libLLVM and C linker.
    (callPackage ./pkgs/turboada.nix { })
  ];

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  system.autoUpgrade = {
    enable = true;
    dates = "04:00";
    allowReboot = true;
    rebootWindow = { lower = "03:00"; upper = "06:00"; };
  };

  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ 8080 ];
  networking.firewall.trustedInterfaces = [ "enp1s0" ];

  # Let rootless containers publish any port, including DNS on 53 and HTTP on 80.
  boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 0;

  # Reach network-online.target at boot. Podman's Quadlet services wait for it,
  # and without this every container start stalls 90 seconds on a timeout.
  systemd.targets.network-online.wantedBy = [ "multi-user.target" ];

  # If the final reset hangs during a reboot, the hardware watchdog forces it after a minute.
  systemd.settings.Manager.RebootWatchdogSec = "1min";
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}

