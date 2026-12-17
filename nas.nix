# The NAS: a Btrfs drive at /srv/nas, shared over SMB to michael and rada.
# The drive is prepared once with ~/nas-format.sh (GPT, Btrfs labelled "nas", subvolumes).
{ config, lib, pkgs, ... }:

let
  nas = "/srv/nas";
  # A share everyone in the nas group can read and write; new files stay in the group.
  groupShare = path: {
    inherit path;
    "valid users" = "@nas";
    "read only" = "no";
    "force group" = "nas";
    "create mask" = "0664";
    "directory mask" = "2775";
  };
  privateShare = user: {
    path = "${nas}/${user}";
    "valid users" = user;
    "read only" = "no";
    "create mask" = "0600";
    "directory mask" = "0700";
  };
in
{
  environment.systemPackages = with pkgs; [ btrfs-progs compsize smartmontools ];

  users.groups.nas = { };
  users.users.michael.extraGroups = [ "nas" ];
  users.users.rada.extraGroups = [ "nas" ];

  # nofail: a missing or dead drive never stops the server from booting.
  fileSystems.${nas} = {
    device = "/dev/disk/by-label/nas";
    fsType = "btrfs";
    options = [ "compress=zstd" "noatime" "nofail" "x-systemd.device-timeout=30s" ];
  };

  # Subvolume permissions: media, family and backups are shared through the nas group
  # (setgid so new files stay in it); each person's folder is private. Runs only once the
  # drive is really mounted, so it never touches the empty folder underneath.
  systemd.services.nas-layout = {
    description = "Set ownership and permissions of the NAS subvolumes";
    wantedBy = [ "multi-user.target" ];
    unitConfig = {
      RequiresMountsFor = [ nas ];
      ConditionPathIsMountPoint = nas;
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [ pkgs.btrfs-progs ];
    script = ''
      set -eu
      # Subvolumes added after the drive was formatted are created here.
      for name in forgejo coop; do
        [ -e "${nas}/$name" ] || btrfs subvolume create "${nas}/$name"
      done
      layout() { chown "$2" "${nas}/$1"; chmod "$3" "${nas}/$1"; }
      layout media      michael:nas   2775
      layout family     michael:nas   2775
      layout backups    michael:nas   2770
      layout michael    michael:users 0700
      layout rada       rada:users    0700
      # Forgejo's repositories and database; its container runs as michael.
      layout forgejo    michael:users 0700
      # Coop: container units, their data, settings and secrets.
      layout coop       michael:users 0700
      layout .snapshots root:root     0755
    '';
  };

  # Never share or snapshot the bare folder on the SSD when the drive is missing.
  systemd.services.samba-smbd.unitConfig.RequiresMountsFor = [ nas ];
  systemd.services.samba-smbd.after = [ "nas-layout.service" ];
  systemd.services.nfs-server.unitConfig.RequiresMountsFor = [ nas ];
  systemd.services.btrbk-nas.unitConfig.RequiresMountsFor = [ nas ];

  # Read every block once a month to catch silent corruption.
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ nas ];
  };

  # Watch the drive's SMART health.
  services.smartd = {
    enable = true;
    autodetect = true;
  };

  # Read-only snapshots in /srv/nas/.snapshots, taken every hour and thinned out over time.
  services.btrbk.instances.nas = {
    onCalendar = "hourly";
    settings = {
      timestamp_format = "long";
      snapshot_preserve_min = "1d";
      snapshot_preserve = "24h 14d 8w 6m";
      volume.${nas} = {
        snapshot_dir = ".snapshots";
        subvolume = {
          family = { };
          michael = { };
          rada = { };
          backups = { };
          forgejo = { };
          coop = { };
          # Media is large and mostly re-downloadable: keep a shorter history.
          media.snapshot_preserve = "7d 4w";
        };
      };
    };
  };

  # SMB shares for Linux, macOS, Windows, Android and iPhone.
  # Each person needs an SMB password once:  sudo smbpasswd -a michael ; sudo smbpasswd -a rada
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "server-nas";
        "netbios name" = "server-nas";
        "security" = "user";
        "map to guest" = "never";
        "server min protocol" = "SMB2_10";
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:metadata" = "stream";
        "fruit:model" = "MacSamba";
        "fruit:posix_rename" = "yes";
        "fruit:veto_appledouble" = "no";
        "fruit:wipe_intentionally_left_blank_rfork" = "yes";
        "fruit:delete_empty_adfiles" = "yes";
      };
      media = groupShare "${nas}/media";
      family = groupShare "${nas}/family";
      backups = groupShare "${nas}/backups";
      michael = privateShare "michael";
      rada = privateShare "rada";
    };
  };

  # Make the server show up in Windows Explorer and the macOS Finder / Linux file managers.
  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    settings.publish = {
      "disable-publishing" = false;
      "disable-user-service-publishing" = false;
      "publish-addresses" = true;
    };
  };

  # Media for the Jellyfin machine (192.168.88.4), over NFS and read-only: it can play
  # everything but never change or delete it. fsid is needed because media is a subvolume.
  services.nfs.server = {
    enable = true;
    exports = ''
      ${nas}/media 192.168.88.4(ro,root_squash,no_subtree_check,fsid=101)
    '';
  };
}
