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
    # PLACEHOLDER: set from `ls -l /dev/disk/by-id/` on thea (the nvme-… entry
    # without -part, not the nvme-eui.… alias of the same disk).
    device = "/dev/disk/by-id/nvme-THEA-PLACEHOLDER";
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
