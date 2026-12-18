# PLACEHOLDER so anthea evaluates before it is installed. deploy-hetzner.sh
# replaces it with the one generated on the server (drivers only; the
# partitions come from disko.nix).
{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.initrd.availableKernelModules = [ "ahci" "xhci_pci" "virtio_pci" "virtio_scsi" "sd_mod" "sr_mod" ];
}
