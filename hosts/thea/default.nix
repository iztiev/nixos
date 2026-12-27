# thea: ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme, aarch64.
# NixOS only: Windows is removed (1 TB is too little to split usefully).
#
# Installed from the Omarchy live USB with install.sh: see README.md.
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.glymur-flake.nixosModules.default      # A16 kernel, device tree, firmware
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = "thea";

  roles.desktop.enable = true;
  roles.developer.enable = true;  # work Nexus: pip, npm, Docker registry
  services.seafile-sync.folders = [ "Documents" "Music" ];  # shared via Seafile (freya)
  roles.laptop.enable = true;    # battery applet in the panel

  # Home Manager parts that only fit thea: its screen at 125%, 60 Hz; no idle
  # sleep, screen-off or lock while on the charger.
  # (Not in the "llm" boot entry, which has no COSMIC: see the end.)
  home-manager.users.iztiev.imports = lib.optionals config.services.cosmic.enable [
    ./home/cosmic-displays.nix
    ./home/cosmic-awake-on-ac.nix
  ];

  # ── Desktop Environment ──
  services.kde.enable = false;
  services.cosmic.enable = true;

  # Shutdown waits at most 10 s for a login session's processes, not
  # systemd's default 90 s (2026-12-21: cosmic-settings-daemon ignored
  # SIGTERM and held a reboot for the full 90 s). Only session scopes;
  # services keep 90 s.
  systemd.units."session-.scope" = {
    overrideStrategy = "asDropin";
    text = ''
      [Scope]
      TimeoutStopSec=10s
    '';
  };

  # ── Hardware support: burk3/glymur-flake ──
  # The standard kernel can't light the built-in panel (eDP link training
  # fails) and lacks Wi-Fi power sequencing, battery, EC, audio and camera
  # patches (first boots, 2026-12-18). The flake's module brings a patched
  # kernel, the device tree (with its overlays), boot options, early-boot
  # drivers, and the ASUS firmware (DSPs, Wi-Fi board file, Bluetooth,
  # speaker topology), fetched from ASUS's public driver package.
  # Options: hardware.asus-zenbook-a16.* (see the flake's README).
  #
  # Kernel built with the flake's own pinned nixpkgs, not the system's: a
  # system update then doesn't recompile it. It compiles on thea (no binary
  # cache), only when the glymur-flake pin in flake.nix changes.
  hardware.asus-zenbook-a16.kernel.pkgs =
    inputs.glymur-flake.inputs.nixpkgs.legacyPackages.aarch64-linux;

  # Speakers sounded thin next to Windows (no bass, highs forward). Woofers
  # reach lower (flake default high-pass 100 Hz) and the tweeters are 3 dB
  # quieter. Not lower than ~70 Hz: Linux runs no speaker protection here.
  hardware.asus-zenbook-a16.audio.speakers = {
    wooferHighpassHz = 70;
    tweeterGainDb = -3;
  };

  # Secure Boot stays off: Lanzaboote can't load a device tree yet, and the
  # devicetree line systemd-boot uses isn't signature-checked anyway.
  # (boot.secure-boot.enable is off by default.)

  # If boot fails in the initrd, open a root shell there instead of a locked
  # emergency mode: no root password is set. No disk encryption here, and the
  # boot menu editor is on anyway, so this adds no real exposure.
  boot.initrd.systemd.emergencyAccess = true;

  # hardware-configuration.nix is generated at install from the Omarchy live
  # kernel's drivers; one this kernel lacks (or has built in under another
  # name) must not stop the initrd from building.
  boot.initrd.allowMissingModules = true;

  # linux-firmware for the generic Glymur blobs (GPU, Wi-Fi); the module adds
  # the ASUS-specific ones.
  hardware.enableRedistributableFirmware = true;

  # ── Battery and power ──
  # Charge to 80% only: a laptop mostly on the charger keeps its battery
  # healthier. Set as the battery appears (it comes up late, once the ADSP
  # firmware runs). system76-power can't do it here: it only knows System76
  # firmware.
  #
  # The driver (qcom_battmgr) sends the firmware a target and a delta: charge
  # up to the target, then resume only once below target - delta. Writing the
  # end threshold alone keeps a delta of 5 (start = end - 5), so the start
  # threshold is written after it: end 81, start 80, delta 1.
  # Why 81: the firmware stops 1% short of its target (end 85 stopped at 84,
  # twice, 2026-12-21). The earlier "stops at 75 with 80, ignores later
  # writes" was the hysteresis: at 75-79% it doesn't charge until below 75.
  # So: charges to 80%, resumes below 80, i.e. holds 79-80%.
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", KERNEL=="qcom-battmgr-bat", ATTR{charge_control_end_threshold}="81", ATTR{charge_control_start_threshold}="80"
    SUBSYSTEM=="power_supply", KERNEL=="ucsi-source-psy-*|qcom-battmgr-ac", RUN+="${pkgs.systemd}/bin/systemctl start --no-block power-profile-auto.service"
  '';

  # Profile switches leave screen and keyboard brightness alone. Unpatched,
  # system76-power sets them on every switch after boot (Power Saver: keyboard
  # backlight off; Balanced: at least 40% screen, 50% keyboard), also when
  # switching in the battery applet. Rebuilt from source on thea (a few minutes,
  # only when nixpkgs updates system76-power).
  nixpkgs.overlays = [
    (final: prev: {
      system76-power = prev.system76-power.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/daemon/mod.rs \
            --replace-fail "func(&mut self.profile_errors, self.initial_set);" \
                           "func(&mut self.profile_errors, false);"
        '';
      });
    })

    # llama.cpp 1.2.0's Vulkan backend builds shaderc itself and downloads its
    # sources, which fails in the Nix sandbox: hand it nixpkgs' sources. Same
    # as https://github.com/NixOS/nixpkgs/pull/605331; drop this once that is
    # in nixos-unstable. Used by llm.nix.
    (final: prev: {
      llama-cpp-vulkan = prev.llama-cpp-vulkan.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ final.python3 ];
        cmakeFlags = old.cmakeFlags ++ [
          "-DGGML_VULKAN_SHADERC_SOURCE_DIR=${final.runCommand "llama-cpp-shaderc-sources" { } ''
            cp -r --no-preserve=mode ${final.shaderc.src} $out
            ln -s ${final.glslang.src} $out/third_party/glslang
            ln -s ${final.spirv-tools.src} $out/third_party/spirv-tools
            ln -s ${final.spirv-headers.src} $out/third_party/spirv-headers
          ''}"
        ];
      });
    })
  ];

  # Power profile by power source: Balanced on the charger (schedutil, full
  # clock range), Power Saver on battery (conservative, at most 50% of the top
  # clock). Set at boot and whenever a charger is plugged in or out; a profile
  # picked by hand in the battery applet lasts until the next plug change.
  # The charger shows up as the power supply of the USB-C port it's plugged
  # into (ucsi-source-psy-*.01 / .02, one per port), so any non-battery supply
  # that is online counts. The udev rule listens only to those ports (and
  # "Mains"): qcom-battmgr-usb sends ~30 change events a second for a while
  # after plugging, which would start this service over and over.
  systemd.services.power-profile-auto = let
    script = pkgs.writeShellScript "power-profile-auto" ''
      want=battery
      for p in /sys/class/power_supply/*; do
        [ "$(cat "$p/type")" = Battery ] && continue
        [ "$(cat "$p/online" 2>/dev/null)" = 1 ] && want=balanced
      done
      s76=${pkgs.system76-power}/bin/system76-power
      # Only on a change (system76-power ignores a same-profile request
      # anyway).
      now=$($s76 profile | ${pkgs.gnused}/bin/sed -n 's/^Power Profile: //p')
      if [ "''${now,,}" != "$want" ]; then
        echo "switching to $want"
        # Errors are ignored: system76-power reports one for the SATA link
        # power setting (no SATA here) even though the profile is applied.
        $s76 profile "$want" || true
      fi
    '';
  in {
    description = "Balanced on the charger, Power Saver on battery";
    after = [ "system76-power.service" "post-resume.target" ];
    requires = [ "system76-power.service" ];
    # Also after sleep: the charger may have been plugged in or out meanwhile.
    wantedBy = [ "multi-user.target" "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = script;
    };
  };

  # ── Fn lock: F1-F12 are function keys, Fn+F1..F12 the media keys ──
  # The kernel patch for this keyboard starts every boot with Fn lock off
  # (media keys first). This sends the keyboard the same command the driver
  # uses, with "on": report 0x5a d0 4e 01, padded to 64 bytes (the keyboard
  # ignores shorter ones). Again after sleep, in case the keyboard resets.
  # Fn+Esc still toggles it; the driver doesn't see this change, so the first
  # Fn+Esc after boot may do nothing (it "turns on" what is already on).
  systemd.services.asus-fn-lock = let
    fnLock = pkgs.writers.writePython3 "asus-fn-lock" { } ''
      import fcntl
      import glob
      import os

      # HIDIOCSFEATURE(64): _IOC(READ|WRITE, 'H', 0x06, 64)
      HIDIOCSFEATURE_64 = 0xC0404806
      report = bytearray(64)
      report[0:4] = [0x5A, 0xD0, 0x4E, 0x01]

      for dev in glob.glob("/sys/class/hidraw/hidraw*"):
          if "0B05:4B42" in os.path.realpath(dev + "/device"):
              node = "/dev/" + os.path.basename(dev)
              with open(node, "rb+", buffering=0) as f:
                  fcntl.ioctl(f, HIDIOCSFEATURE_64, report)
              print("Fn lock on:", node)
    '';
  in {
    description = "Fn lock on for the ASUS keyboard (F1-F12 as function keys)";
    wantedBy = [ "multi-user.target" "post-resume.target" ];
    after = [ "systemd-udev-settle.service" "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = fnLock;
    };
  };

  # ── Containers ──
  # Rootless Podman, like rhea, but no GPU access (useNvidiaGpu): no NVIDIA
  # here. Images must be arm64 (or multi-arch); amd64-only images won't run.
  services.podman-custom.enable = true;

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): thea.ts.iztiev.dev ──
  services.tailnet.enable = true;

  # ── "llm" boot entry: headless model runner (llm.nix) ──
  # A second boot menu entry, "thea (llm)": no desktop, llama-server for
  # agents on other machines over the tailnet. Switch without a reboot:
  #   sudo /run/current-system/specialisation/llm/bin/switch-to-configuration switch
  # and back: sudo /nix/var/nix/profiles/system/bin/switch-to-configuration switch
  # While in it, rebuild with --specialisation llm, or the switch goes back
  # to the desktop.
  specialisation.llm.configuration.imports = [ ./llm.nix ];

  system.stateVersion = "27.05";
}
