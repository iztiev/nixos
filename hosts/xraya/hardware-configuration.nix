# PLACEHOLDER so xraya evaluates before it is installed. deploy-new.sh replaces
# it with the generated one (drivers only; the partitions come from disko.nix).
{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.initrd.availableKernelModules = [ "ata_piix" "uhci_hcd" "virtio_pci" "virtio_scsi" "sd_mod" "sr_mod" ];
}
