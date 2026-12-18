# thea: ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme, aarch64.
# NixOS only: Windows is removed (1 TB is too little to split usefully).
#
# Not installed yet. install.sh generates hardware-configuration.nix and puts
# thea's host key into .sops.yaml. Boot parameters and initrd modules below come
# from the Omarchy 4.6.1 live session on this machine (2026-12-18).
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.glymur-firmware.nixosModules.default   # ASUS DSP firmware (see Firmware)
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = "thea";

  roles.desktop.enable = true;

  # Home Manager parts that only fit thea: its screen at 125%.
  home-manager.users.iztiev.imports = [
    ./home/cosmic-displays.nix
  ];

  # ── Desktop Environment ──
  services.kde.enable = false;
  services.cosmic.enable = true;

  # ── Boot ──
  # The firmware has only Windows-on-ARM ACPI tables, which Linux can't use, so
  # the bootloader hands the kernel the upstream device tree instead (in the
  # kernel since 7.3; linuxPackages_latest from the desktop role). systemd-boot
  # copies it next to the kernel and adds a `devicetree` line to each entry.
  # After the first build, check /boot/loader/entries for that line.
  hardware.deviceTree = {
    enable = true;
    name = "qcom/glymur-asus-zenbook-a16-ux3607oa.dtb";
  };

  # Secure Boot stays off: Lanzaboote can't load a device tree yet, and the
  # devicetree line systemd-boot uses isn't signature-checked anyway.
  # (boot.secure-boot.enable is off by default.)

  # From Omarchy's /proc/cmdline on this machine:
  #   clk_ignore_unused, pd_ignore_unused: keep clocks and power domains the
  #     firmware left on (the display and USB need them until their drivers load)
  #   arm64.nopauth: no pointer authentication; Omarchy turns it off on X2
  #   systemd.tpm2_wait=0: don't wait for a TPM at boot
  # Not taken: modprobe.blacklist=qcom_q6v5_pas and omarchy.qcom_early (Omarchy
  # delays the DSPs until it has copied their firmware from Windows; here the
  # firmware is in the system from the start), and acpi=nospcr, iommu.passthrough=0
  # (ACPI isn't used with the device tree; 0 is the default).
  boot.kernelParams = [
    "clk_ignore_unused"
    "pd_ignore_unused"
    "arm64.nopauth"
    "systemd.tpm2_wait=0"
  ];

  # The NVMe drive sits behind PCIe parts that are modules in this kernel, so
  # the initrd needs them to find the root disk; nixos-generate-config doesn't
  # detect them. tcsrcc_glymur supplies the PCIe reference clock: without it
  # the link never comes up and boot waits forever for disk-main-root (first
  # boot, 2026-12-18). reset_gpio and gpio_shared_proxy (PCIe reset lines) and
  # the M.2 power sequencing drivers were loaded in Omarchy too.
  # The keyboard is on I2C: there for the emergency shell.
  boot.initrd.availableKernelModules = [
    "nvme"
    "tcsrcc_glymur"
    "phy_qcom_qmp_pcie"
    "reset_gpio"
    "gpio_shared_proxy"
    "pci_pwrctrl_pwrseq"
    "pwrseq_pcie_m2"
    "i2c_qcom_geni"
    "i2c_hid_of"
    "hid_asus"
  ];

  # If boot fails in the initrd, open a root shell there instead of a locked
  # emergency mode: no root password is set. No disk encryption here, and the
  # boot menu editor is on anyway, so this adds no real exposure.
  boot.initrd.systemd.emergencyAccess = true;

  # Not in the mainline kernel (7.3.9), but in Omarchy's: lpasscc_glymur (audio
  # clocks), asus_glymur_ec (ASUS embedded controller), hm1092 and
  # phy_qcom_mipi_csi2 (webcam). Expect no audio and no webcam for now; audio
  # didn't work in Omarchy either ("Dummy" output).

  # ── Firmware ──
  # linux-firmware has the generic Glymur blobs. The ASUS-signed ADSP and CDSP
  # firmware (qcom/glymur/ASUSTeK/UX3607OA/) only came with Windows; the private
  # glymur-firmware input (imported above) adds it. Without it: no audio, and
  # possibly no battery/charging status. The device tree's soccp.mbn isn't
  # needed: the boot firmware starts the SOCCP and Linux only attaches to it.
  hardware.enableRedistributableFirmware = true;

  # ── Docker ──
  # Rootless, like rhea, but no GPU access (useNvidiaGpu): no NVIDIA here.
  # Images must be arm64 (or multi-arch); amd64-only images won't run.
  services.docker-custom.enable = true;

  system.stateVersion = "27.05";
}
