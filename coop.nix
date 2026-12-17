# Coop and its containers keep everything that is not code on the NAS, in /srv/nas/coop:
#   units/    the Quadlet container units      (~/.config/containers/systemd)
#   volumes/  each container's data            (~/volumes)
#   config/   Coop's settings and keys         (~/.config/coop)
#   secrets/  the podman secret store          (~/.local/share/containers/storage/secrets)
# The links below put them where podman and Coop look. They are created only where nothing
# exists yet ("L", never "L+"), so a switch never replaces a real folder.
{ config, lib, pkgs, ... }:

let
  home = "/home/michael";
  coop = "/srv/nas/coop";
  folder = path: mode: "d ${path} :${mode} :michael :users -";
  link = path: target: "L ${path} - - - - ${target}";
in
{
  systemd.tmpfiles.rules = [
    (folder "${home}/.config" "0755")
    (folder "${home}/.config/containers" "0755")
    (folder "${home}/.local" "0755")
    (folder "${home}/.local/share" "0755")
    (folder "${home}/.local/share/containers" "0700")
    (folder "${home}/.local/share/containers/storage" "0700")
    (link "${home}/.config/containers/systemd" "${coop}/units")
    (link "${home}/volumes" "${coop}/volumes")
    (link "${home}/.config/coop" "${coop}/config")
    (link "${home}/.local/share/containers/storage/secrets" "${coop}/secrets")
  ];

  # Paths every user service, container unit and shell can refer to, for example
  # Volume=${COOP_VOLUMES}/pihole/etc:/etc/pihole in a container unit.
  systemd.user.settings.Manager.DefaultEnvironment = "COOP_ROOT=${coop} COOP_VOLUMES=${coop}/volumes";
  environment.sessionVariables = {
    COOP_ROOT = coop;
    COOP_VOLUMES = "${coop}/volumes";
  };

  # The user's systemd reads the container units from the NAS when it starts, so it waits for
  # the drive. If the drive is missing the mount gives up after 30 seconds and logins go on,
  # just without the containers.
  systemd.packages = [
    (pkgs.writeTextDir "lib/systemd/system/user@.service.d/nas.conf" ''
      [Unit]
      After=srv-nas.mount
    '')
  ];

  # Coop itself; its code lives in ~/src/coop.
  systemd.user.services.coop = {
    description = "Coop web interface";
    wantedBy = [ "default.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig = {
      ConditionUser = "michael";
      ConditionPathExists = "%h/src/coop/run.sh";
      RequiresMountsFor = [ coop ];
    };
    environment.PATH = lib.mkForce "/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin";
    serviceConfig = {
      WorkingDirectory = "%h/src/coop";
      ExecStart = "%h/src/coop/run.sh";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
