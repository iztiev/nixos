{ config, pkgs, inputs, ... }:

{
  # ── Default Browser ──
  xdg.configFile."mimeapps.list".force = true;

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/about" = "firefox.desktop";
      "x-scheme-handler/unknown" = "firefox.desktop";
      "application/xhtml+xml" = "firefox.desktop";
    };
  };

  # ── Firefox with Declarative Extensions ──
  programs.firefox = {
    enable = true;
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DontCheckDefaultBrowser = true;
      DisablePocket = true;
      SearchBar = "unified";

      Preferences = {
        # Privacy settings
        "extensions.pocket.enabled" = false;
        "browser.newtabpage.pinned" = "";
        "browser.topsites.contile.enabled" = false;
        "browser.newtabpage.activity-stream.showSponsored" = false;
        "browser.newtabpage.activity-stream.system.showSponsored" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
      };
    };
    profiles.default = {
      isDefault = true;
      extensions.packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
        ublock-origin
#        styl-us
      ];
      settings = {
        # Enable add-ons installed by this config. By default Firefox disables
        # add-ons it finds in the profile folder until you approve them there.
        "extensions.autoDisableScopes" = 0;

        # Built-in "Dark" theme. Firefox enables the built-in theme named here
        # when it sets up its built-in themes (new profile, Firefox updates).
        # Not synced, so Firefox Sync neither resets it nor pushes it elsewhere.
        "extensions.activeThemeID" = "firefox-compact-dark@mozilla.org";
        "services.sync.prefs.sync.extensions.activeThemeID" = false;

        "browser.contentblocking.category" = "strict";
        "extensions.pocket.enabled" = false;
        "browser.newtabpage.activity-stream.feeds.telemetry" = false;
        "browser.ping-centre.telemetry" = false;
        "toolkit.telemetry.enabled" = false;

        # Zoom settings. Interface scale follows the system (-1): 100% on
        # rhea, 125% on thea. Pages get 150% on top of it.
        "layout.css.devPixelsPerPx" = "-1.0";
        "browser.zoom.siteSpecific" = true;  # Remember per-site zoom levels
        "browser.zoom.full" = true;          # Full page zoom (not text-only)
        "zoom.defaultPercent" = 150;
        "zoom.default" = 1.5;

        # Disable password saving and autofills
        "signon.rememberSignons" = false;    # Disable password manager
        "signon.autofillForms" = false;      # Disable autofill for login forms
        "browser.formfill.enable" = false;   # Disable form autofill
        "browser.aboutConfig.showWarning" = false;
        "browser.compactmode.show" = true;

        # Disable tab groups
        "browser.tabs.groups.enabled" = false;

        # Use the desktop's file picker (KDE or COSMIC) via XDG portal
        "widget.use-xdg-desktop-portal.file-picker" = 1;

        # Block all notification and location permission requests
        "permissions.default.desktop-notification" = 2;
        "permissions.default.geo" = 2;

        # SOCKS5 proxy (xray). type 0 = off, 1 = use the manual settings below.
        # Settings stay filled in so it is one click in Firefox's connection
        # dialog, but user.js re-applies type 0 on every start; flip here to keep.
        "network.proxy.type" = 0;
        "network.proxy.socks" = "127.0.0.1";
        "network.proxy.socks_port" = 10808;
        "network.proxy.socks_version" = 5;
        "network.proxy.socks_remote_dns" = true;
      };
    };
  };
}
