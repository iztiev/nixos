# PLACEHOLDER so gaia evaluates before it is installed. install.sh replaces it
# with the generated one (drivers only; the partitions come from disko.nix).
{ ... }:
{
  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "usbhid" ];
}
