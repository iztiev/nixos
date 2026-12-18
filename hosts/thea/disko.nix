# Declarative disk layout for thea's internal NVMe (1 TB). NixOS takes the whole
# disk: Windows is removed (no room for a useful dual boot).
# disko generates fileSystems."/" and fileSystems."/boot" from this, and at
# install time partitions/formats/mounts the disk:
#   nix run github:nix-community/disko/latest -- --mode destroy,format,mount --flake .#thea
# WARNING: that wipes `device` below, Windows included. Before running it,
# copy the ASUS firmware off the Windows partition (see default.nix).
{ ... }:
{
  disko.devices.disk.main = {
    type = "disk";
    # thea's 1 TB Samsung SSD (MZVL81T0HFLB), from the Omarchy live session.
    device = "/dev/disk/by-id/nvme-SAMSUNG_MZVL81T0HFLB-00BTW_S7X7NF0L124887";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "2G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            extraArgs = [ "-n" "NIXBOOT" ];
            mountpoint = "/boot";
            # Keep systemd-boot's random seed private
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            extraArgs = [ "-L" "nixos" ];
            mountpoint = "/";
          };
        };
      };
    };
  };
}
