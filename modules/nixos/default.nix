# Every module is imported on every host; each does nothing until a host (or a
# role) switches it on.
#   hardware/  GPU, boot, printers, power
#   services/  system services: secrets (sops), Podman, xray (client and
#              server), Seafile
#   desktop/   desktops and desktop programs: COSMIC, KDE, Steam, WoeUSB
#   roles/     bundles of settings: common (every host), desktop (workstations)
{ ... }: {
  imports = [
    ./hardware
    ./services
    ./desktop
    ./roles
  ];
}
