{ lib, pkgs, osConfig, ... }:

# Catppuccin Macchiato, Mauve accent (github.com/catppuccin/cosmic-desktop),
# for the dark theme and COSMIC Terminal.
#
# COSMIC only rebuilds its theme from a Builder in the Settings app, so this
# holds both: the Builder (what you'd pick) and the built theme apps read.
# Generated from what Settings → Appearance → Import wrote on rhea, minus
# corner_radii: style.nix sets those (square buttons, rounded windows).
# To change flavor/accent: import another theme in Settings, then regenerate.
let
  raw = value: { __type = "raw"; inherit value; };

  theme = {
      accent = raw ''
        (
            base: "#C6A0F6FF",
            hover: "#B194DDFF",
            pressed: "#6B5A8FFF",
            selected: "#B194DDFF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#C6A0F6FF",
            on_disabled: "#63507BFF",
            border: "#C6A0F6FF",
            disabled_border: "#C6A0F680",
        )
      '';
      accent_button = raw ''
        (
            base: "#C6A0F6FF",
            hover: "#B194DDFF",
            pressed: "#6B5A8FFF",
            selected: "#B194DDFF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#020210FF",
            on: "#01000BFF",
            disabled: "#C6A0F6FF",
            on_disabled: "#01000B80",
            border: "#C6A0F6FF",
            disabled_border: "#C6A0F680",
        )
      '';
      background = raw ''
        (
            base: "#24273AFF",
            component: (
                base: "#393D51FF",
                hover: "#4D5062FF",
                pressed: "#616374FF",
                selected: "#4D5062FF",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#393D5180",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#505261FF",
            on: "#FFFFFFFF",
            small_widget: "#35353B40",
        )
      '';
      button = raw ''
        (
            base: "#969DB940",
            hover: "#5D627566",
            pressed: "#262A399F",
            selected: "#5D627566",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#FFFFFF33",
            on: "#FFFFFFFF",
            disabled: "#969DB920",
            on_disabled: "#FFFFFFA6",
            border: "#B5BCD9FF",
            disabled_border: "#B5BCD980",
        )
      '';
      control_tint = raw ''
        Some("#8087A2FF")
      '';
      destructive = raw ''
        (
            base: "#ED8796FF",
            hover: "#D08091FF",
            pressed: "#7F4E5FFF",
            selected: "#D08091FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#ED8796FF",
            on_disabled: "#77444BFF",
            border: "#ED8796FF",
            disabled_border: "#ED879680",
        )
      '';
      destructive_button = raw ''
        (
            base: "#ED8796FF",
            hover: "#D08091FF",
            pressed: "#7F4E5FFF",
            selected: "#D08091FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#020210FF",
            on: "#000000FF",
            disabled: "#ED8796FF",
            on_disabled: "#00000080",
            border: "#ED8796FF",
            disabled_border: "#ED879680",
        )
      '';
      icon_button = raw ''
        (
            base: "#00000000",
            hover: "#5B627B33",
            pressed: "#10142980",
            selected: "#5B627B33",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#B5BCD933",
            on: "#B5BCD9FF",
            disabled: "#00000000",
            on_disabled: "#B5BCD9A6",
            border: "#B5BCD9FF",
            disabled_border: "#B5BCD980",
        )
      '';
      link_button = raw ''
        (
            base: "#00000000",
            hover: "#00000000",
            pressed: "#00000000",
            selected: "#00000000",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#C6A0F633",
            on: "#C6A0F6FF",
            disabled: "#00000000",
            on_disabled: "#63507B80",
            border: "#B5BCD9FF",
            disabled_border: "#B5BCD980",
        )
      '';
      list_button = raw ''
        (
            base: "#00000000",
            hover: "#00000000",
            pressed: "#10142980",
            selected: "#00000000",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#FFFFFF33",
            on: "#FFFFFFFF",
            disabled: "#00000000",
            on_disabled: "#FFFFFFA6",
            border: "#B5BCD9FF",
            disabled_border: "#B5BCD980",
        )
      '';
      name = raw ''
        "catppuccin-macchiato-mauve+round"
      '';
      palette = raw ''
        (
            name: "catppuccin-macchiato-mauve+round",
            bright_red: "#ED8796FF",
            bright_green: "#A6DA95FF",
            bright_orange: "#F5A97FFF",
            gray_1: "#1E2030FF",
            gray_2: "#24273AFF",
            neutral_0: "#181926FF",
            neutral_1: "#1E2030FF",
            neutral_2: "#24273AFF",
            neutral_3: "#363A4FFF",
            neutral_4: "#494D64FF",
            neutral_5: "#5B6078FF",
            neutral_6: "#6E738DFF",
            neutral_7: "#8087A2FF",
            neutral_8: "#939AB7FF",
            neutral_9: "#A5ADCBFF",
            neutral_10: "#B8C0E0FF",
            accent_blue: "#8AADF4FF",
            accent_indigo: "#C6A0F6FF",
            accent_purple: "#B7BDF8FF",
            accent_pink: "#F5BDE6FF",
            accent_red: "#ED8796FF",
            accent_orange: "#F5A97FFF",
            accent_yellow: "#EED49FFF",
            accent_green: "#A6DA95FF",
            accent_warm_grey: "#939AB7FF",
            ext_warm_grey: "#939AB7FF",
            ext_orange: "#F5A97FFF",
            ext_yellow: "#EED49FFF",
            ext_blue: "#8AADF4FF",
            ext_purple: "#B7BDF8FF",
            ext_pink: "#F5BDE6FF",
            ext_indigo: "#C6A0F6FF",
        )
      '';
      primary = raw ''
        (
            base: "#363A4FFF",
            component: (
                base: "#464A60FF",
                hover: "#585C70FF",
                pressed: "#6B6E80FF",
                selected: "#585C70FF",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#464A6080",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#5E6172FF",
            on: "#FFFFFFFF",
            small_widget: "#47484E40",
        )
      '';
      secondary = raw ''
        (
            base: "#494D64FF",
            component: (
                base: "#53586FFF",
                hover: "#65687EFF",
                pressed: "#76798CFF",
                selected: "#65687EFF",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#53586F80",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#6D7183FF",
            on: "#FFFFFFFF",
            small_widget: "#42434940",
        )
      '';
      shade = raw ''
        "#00000052"
      '';
      success = raw ''
        (
            base: "#A6DA95FF",
            hover: "#97C290FF",
            pressed: "#5B775FFF",
            selected: "#97C290FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#A6DA95FF",
            on_disabled: "#536D4AFF",
            border: "#A6DA95FF",
            disabled_border: "#A6DA9580",
        )
      '';
      success_button = raw ''
        (
            base: "#A6DA95FF",
            hover: "#97C290FF",
            pressed: "#5B775FFF",
            selected: "#97C290FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#020210FF",
            on: "#000000FF",
            disabled: "#A6DA95FF",
            on_disabled: "#00000080",
            border: "#A6DA95FF",
            disabled_border: "#A6DA9580",
        )
      '';
      text_button = raw ''
        (
            base: "#00000000",
            hover: "#5B627B33",
            pressed: "#10142980",
            selected: "#5B627B33",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#C6A0F633",
            on: "#C6A0F6FF",
            disabled: "#00000000",
            on_disabled: "#C6A0F6A6",
            border: "#B5BCD9FF",
            disabled_border: "#B5BCD980",
        )
      '';
      text_tint = raw ''
        Some("#CAD3F5FF")
      '';
      transparent_background = raw ''
        (
            base: "#24273AC2",
            component: (
                base: "#393D51C2",
                hover: "#4B4E60C8",
                pressed: "#5E6170CE",
                selected: "#4B4E60C8",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#393D5161",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#4E505FCE",
            on: "#FFFFFFFF",
            small_widget: "#35353B40",
        )
      '';
      transparent_primary = raw ''
        (
            base: "#363A4FFF",
            component: (
                base: "#464A60FF",
                hover: "#464A60FF",
                pressed: "#464A60FF",
                selected: "#464A60FF",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#464A6080",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#5E6172FF",
            on: "#FFFFFFFF",
            small_widget: "#47484E40",
        )
      '';
      transparent_secondary = raw ''
        (
            base: "#494D64FF",
            component: (
                base: "#53586FFF",
                hover: "#65687EFF",
                pressed: "#76798CFF",
                selected: "#65687EFF",
                selected_text: "#C6A0F6FF",
                focus: "#C6A0F6FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#53586F80",
                on_disabled: "#FFFFFFA6",
                border: "#B5BCD9FF",
                disabled_border: "#B5BCD980",
            ),
            divider: "#6D7183FF",
            on: "#FFFFFFFF",
            small_widget: "#42434940",
        )
      '';
      warning = raw ''
        (
            base: "#EED49FFF",
            hover: "#D1BD98FF",
            pressed: "#7F7464FF",
            selected: "#D1BD98FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#EED49FFF",
            on_disabled: "#776A50FF",
            border: "#EED49FFF",
            disabled_border: "#EED49F80",
        )
      '';
      warning_button = raw ''
        (
            base: "#EED49FFF",
            hover: "#D1BD98FF",
            pressed: "#7F7464FF",
            selected: "#D1BD98FF",
            selected_text: "#C6A0F6FF",
            focus: "#C6A0F6FF",
            divider: "#FFFFFFFF",
            on: "#000000FF",
            disabled: "#EED49FFF",
            on_disabled: "#00000080",
            border: "#EED49FFF",
            disabled_border: "#EED49F80",
        )
      '';
      window_hint = raw ''
        Some((
            red: 0.77647066,
            green: 0.627451,
            blue: 0.96470594,
        ))
      '';
  };

  builder = {
      accent = raw ''
        Some("#C6A0F6FF")
      '';
      bg_color = raw ''
        Some("#24273AFF")
      '';
      destructive = raw ''
        Some("#ED8796FF")
      '';
      neutral_tint = raw ''
        Some("#8087A2FF")
      '';
      palette = raw ''
        Dark((
            name: "catppuccin-macchiato-mauve+round",
            bright_red: "#ED8796FF",
            bright_green: "#A6DA95FF",
            bright_orange: "#F5A97FFF",
            gray_1: "#1E2030FF",
            gray_2: "#24273AFF",
            neutral_0: "#181926FF",
            neutral_1: "#1E2030FF",
            neutral_2: "#24273AFF",
            neutral_3: "#363A4FFF",
            neutral_4: "#494D64FF",
            neutral_5: "#5B6078FF",
            neutral_6: "#6E738DFF",
            neutral_7: "#8087A2FF",
            neutral_8: "#939AB7FF",
            neutral_9: "#A5ADCBFF",
            neutral_10: "#B8C0E0FF",
            accent_blue: "#8AADF4FF",
            accent_indigo: "#C6A0F6FF",
            accent_purple: "#B7BDF8FF",
            accent_pink: "#F5BDE6FF",
            accent_red: "#ED8796FF",
            accent_orange: "#F5A97FFF",
            accent_yellow: "#EED49FFF",
            accent_green: "#A6DA95FF",
            accent_warm_grey: "#939AB7FF",
            ext_warm_grey: "#939AB7FF",
            ext_orange: "#F5A97FFF",
            ext_yellow: "#EED49FFF",
            ext_blue: "#8AADF4FF",
            ext_purple: "#B7BDF8FF",
            ext_pink: "#F5BDE6FF",
            ext_indigo: "#C6A0F6FF",
        ))
      '';
      primary_container_bg = raw ''
        Some("#363A4FFF")
      '';
      secondary_container_bg = raw ''
        Some("#494D64FF")
      '';
      success = raw ''
        Some("#A6DA95FF")
      '';
      text_tint = raw ''
        Some("#CAD3F5FF")
      '';
      warning = raw ''
        Some("#EED49FFF")
      '';
      window_hint = raw ''
        Some("#C6A0F6FF")
      '';
  };

  # Icon theme. Since COSMIC 1.12 it is part of the theme (and its Builder),
  # not com.system76.CosmicTk.
  icons.icon_theme = iconThemeName;

  # Papirus-Dark (light icons for the dark theme) with Catppuccin folders,
  # except the title-bar buttons: Papirus draws those small, so this theme
  # holds COSMIC's own and takes everything else from Papirus-Dark.
  iconThemeName = "Papirus-Dark-Cosmic-Buttons";
  iconTheme = pkgs.runCommand iconThemeName { } ''
    dir=$out/share/icons/${iconThemeName}
    mkdir -p $dir/scalable/actions
    for i in close maximize minimize restore; do
      ln -s ${pkgs.cosmic-icons}/share/icons/Cosmic/scalable/actions/window-$i-symbolic.svg $dir/scalable/actions/
    done
    cat > $dir/index.theme <<EOF
    [Icon Theme]
    Name=${iconThemeName}
    Comment=Papirus-Dark with COSMIC window buttons
    Inherits=Papirus-Dark,hicolor
    Directories=scalable/actions

    [scalable/actions]
    Context=Actions
    Size=16
    MinSize=8
    MaxSize=512
    Type=Scalable
    EOF
  '';
in

lib.mkIf osConfig.services.cosmic.enable {
  # Icons: Papirus with Catppuccin-colored folders (catppuccin/papirus-folders).
  home.packages = [
    (pkgs.catppuccin-papirus-folders.override { flavor = "macchiato"; accent = "mauve"; })
    iconTheme
  ];

  wayland.desktopManager.cosmic.configFile = {

    "com.system76.CosmicTheme.Dark" = { version = 2; entries = theme // icons; };
    "com.system76.CosmicTheme.Dark.Builder" = { version = 2; entries = builder // icons; };

    # The terminal picks its scheme by name; only this scheme is kept, so the
    # earlier imported ones disappear from its list.
    "com.system76.CosmicTerm".entries = {
      syntax_theme_dark = "Catppuccin Macchiato";
      color_schemes_dark = raw ''
        {
            0: (
                name: "Catppuccin Macchiato",
                foreground: "#CAD3F5",
                cursor: "#F4DBD6",
                bright_foreground: "#CAD3F5",
                dim_foreground: "#6E738D",
                normal: (
                    black: "#494D64",
                    red: "#ED8796",
                    green: "#A6DA95",
                    yellow: "#EED49F",
                    blue: "#8AADF4",
                    magenta: "#F5BDE6",
                    cyan: "#8BD5CA",
                    white: "#B8C0E0",
                ),
                bright: (
                    black: "#5B6078",
                    red: "#ED8796",
                    green: "#A6DA95",
                    yellow: "#EED49F",
                    blue: "#8AADF4",
                    magenta: "#F5BDE6",
                    cyan: "#8BD5CA",
                    white: "#A5ADCB",
                ),
                dim: (
                    black: "#494D64",
                    red: "#ED8796",
                    green: "#A6DA95",
                    yellow: "#EED49F",
                    blue: "#8AADF4",
                    magenta: "#F5BDE6",
                    cyan: "#8BD5CA",
                    white: "#B8C0E0",
                ),
            ),
        }
      '';
    };
  };
}
