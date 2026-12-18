# PLACEHOLDER so thea evaluates before it is installed. At install, replace it
# with the real one (filesystems come from disko.nix, so leave those out):
#   nixos-generate-config --root /mnt --no-filesystems --show-hardware-config \
#     > hosts/thea/hardware-configuration.nix
# Compare its initrd modules with `lsmod` in the Omarchy live session.
{ ... }:
{
  boot.initrd.availableKernelModules = [ "nvme" ];
}
