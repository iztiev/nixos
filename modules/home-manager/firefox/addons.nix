# Firefox add-ons and their settings, all by policy (in every profile):
#   - installed from addons.mozilla.org, latest version, kept updated by
#     Firefox; they can't be removed or disabled in Firefox, only here
#   - uBlock Origin and FoxyProxy read their settings from the policy
#     ("managed storage") at every start
#   - the YouTube style (github.com/iztiev/stylus) is Firefox's own page
#     stylesheet, userContent.css, so it needs no add-on; Stylus stays for
#     writing styles
#   - Audio Equalizer has no such hook: its values are set by hand
# Other add-ons can still be installed by hand.
{ pkgs, inputs, ... }:
let
  amo = slug: {
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
    installation_mode = "force_installed";
  };

  # A user stylesheet only beats the site's own rules with !important (a
  # style in Stylus doesn't need it), so it is added to every declaration
  youtubeCss = pkgs.runCommand "youtube-user-content.css" { } ''
    sed -E '/!important/! s/;[[:space:]]*$/ !important;/' \
      ${inputs.stylus}/youtube.user.css > $out
    if grep -E ';[[:space:]]*$' $out | grep -qv '!important'; then
      echo "youtube.user.css: a declaration without !important" >&2; exit 1
    fi
  '';
in
{
  programs.firefox.policies = {
    ExtensionSettings = {
      "uBlock0@raymondhill.net" = amo "ublock-origin";
      "foxyproxy@eric.h.jung" = amo "foxyproxy-standard";
      "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}" = amo "styl-us";               # Stylus
      "{63d150c4-394c-4275-bc32-c464e76a891c}" = amo "audio-equalizer-wext";  # Audio Equalizer
      "{71f07200-1221-47d5-8538-dea1c4be3fa9}" = amo "hide-twitch-carousel";
    };

    "3rdparty".Extensions = {
      # uBlock Origin. toOverwrite replaces the dashboard's lists and "My
      # filters" at every start: add filters here, not there.
      "uBlock0@raymondhill.net" = {
        toOverwrite = {
          filterLists = [
            "user-filters"
            "ublock-filters"
            "ublock-badware"
            "ublock-privacy"
            "ublock-quick-fixes"
            "ublock-unbreak"
            "easylist"
            "easyprivacy"
            "urlhaus-1"         # Online Malicious URL Blocklist
            "plowe-0"           # Peter Lowe's list
            "RUS-0"             # RU AdList
            "RUS-1"             # RU AdList: annoyances
          ];
          filters = [
            "! Dec 19, 2026 https://informburo.kz"
            "||accounts.google.com/gsi/iframe/select$subdocument"
            "informburo.kz###credential_picker_container"
          ];
        };
        userSettings = [
          [ "popupPanelSections" "15" ]   # the popup's sections shown (all)
        ];
      };

      # FoxyProxy. With these, its own Import/Export and the popup's
      # include/exclude-host menus are locked; switching proxies works. At
      # every start it is back on "mode".
      "foxyproxy@eric.h.jung" = {
        mode = "127.0.0.1:10808";   # hzr, for everything
        sync = false;
        autoBackup = false;
        # Not through the proxy: the model server on thea and the mesh VPN
        # (a pattern with a port needs its own line, CIDR covers ports)
        passthrough = builtins.concatStringsSep "\n" [
          "thea"
          "thea:*"
          "*.ts.iztiev.dev"
          "*.ts.iztiev.dev:*"
          "100.64.0.0/10"
        ];
        data = [
          {
            active = true;
            title = "hzr";
            type = "socks5";
            hostname = "127.0.0.1";   # xray's SOCKS inbound (services.xray-custom)
            port = "10808";
            username = "";
            password = "";
            cc = "FI";
            color = "#b8860b";
            proxyDNS = true;
            include = [ ];
            exclude = [ ];
            tabProxy = [ ];
          }
        ];
      };
    };
  };

  programs.firefox.profiles.default.settings = {
    "toolkit.legacyUserProfileCustomizations.stylesheets" = true;   # read userContent.css
  };
  xdg.configFile."mozilla/firefox/default/chrome/userContent.css".source = youtubeCss;
}
