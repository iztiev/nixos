{ config, lib, osConfig, ... }:

# COSMIC Files sidebar. Rewritten at every rebuild: pins added in Files stay
# until then, so add them here to keep them.
lib.mkIf osConfig.services.cosmic.enable {
  wayland.desktopManager.cosmic.configFile."com.system76.CosmicFiles" = {
    version = 1;
    entries.favorites = {
      __type = "raw";
      value = ''
        [
            Home,
            Documents,
            Downloads,
            Music,
            Pictures,
            Videos,
            Path("${config.home.homeDirectory}/Projects"),
        ]'';
    };
  };
}
