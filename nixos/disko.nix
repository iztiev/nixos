# Declarative disk layout for the NixOS disk (Patriot P400L 4TB).
# disko generates fileSystems."/" and fileSystems."/boot" from this, and at
# install time partitions/formats/mounts the disk:
#   nix run github:nix-community/disko/latest -- --mode destroy,format,mount --flake .#rhea
# WARNING: that command wipes `device` below. Windows lives on the Samsung 980
# (services.windows-vm.disk). Never point this at it.
{ ... }:
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-Patriot_P400L_4000GB_P400LDDBA25050890007";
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
            # Keep systemd-boot's random-seed and Secure Boot material private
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
