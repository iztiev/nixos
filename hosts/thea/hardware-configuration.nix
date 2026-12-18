# PLACEHOLDER so thea evaluates before it is installed. At install, replace it
# with the real one:
#   nixos-generate-config --root /mnt --show-hardware-config > hosts/thea/hardware-configuration.nix
# It fills in the initrd modules and the partitions' UUIDs. Keep /efi (Windows'
# EFI partition) and /boot (the new XBOOTLDR partition) as the mount points:
# hosts/thea/default.nix expects them.
{ ... }:
{
  boot.initrd.availableKernelModules = [ "nvme" ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  # Windows' EFI partition
  fileSystems."/efi" = {
    device = "/dev/disk/by-partlabel/EFI-PLACEHOLDER";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  # XBOOTLDR partition for NixOS kernels (created at install, ~2 GB)
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/XBOOTLDR";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  swapDevices = [ ];
}
