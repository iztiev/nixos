# Declarative disk layout for gaia's internal SSD (Apple AP2048N, 2 TB). NixOS
# takes the whole disk: macOS is removed (Intel Macs get no new macOS, and
# Internet Recovery, Option+Cmd+R, lives in the T2 firmware, so it can still
# be reinstalled from Apple later, wiping this disk).
# disko generates fileSystems."/" and fileSystems."/boot" from this, and at
# install time partitions/formats/mounts the disk (install.sh):
#   nix run github:nix-community/disko/latest -- --mode destroy,format,mount --flake .#gaia
{ ... }:
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-APPLE_SSD_AP2048N_C029425005WNPD610";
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
