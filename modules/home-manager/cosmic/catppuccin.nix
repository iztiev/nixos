{ lib, osConfig, ... }:

# Catppuccin Mocha, Mauve accent (github.com/catppuccin/cosmic-desktop), for
# the dark theme and COSMIC Terminal.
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
            base: "#CBA6F7FF",
            hover: "#B598DEFF",
            pressed: "#6E5D8FFF",
            selected: "#B598DEFF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#CBA6F7FF",
            on_disabled: "#66537CFF",
            border: "#CBA6F7FF",
            disabled_border: "#CBA6F780",
        )
      '';
      accent_button = raw ''
        (
            base: "#CBA6F7FF",
            hover: "#B598DEFF",
            pressed: "#6E5D8FFF",
            selected: "#B598DEFF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#02020FFF",
            on: "#01010FFF",
            disabled: "#CBA6F7FF",
            on_disabled: "#01010F80",
            border: "#CBA6F7FF",
            disabled_border: "#CBA6F780",
        )
      '';
      background = raw ''
        (
            base: "#1E1E2EFF",
            component: (
                base: "#313243FF",
                hover: "#464656FF",
                pressed: "#5B5B69FF",
                selected: "#464656FF",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#31324380",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#4A4A58FF",
            on: "#FAFCFFFF",
            small_widget: "#2B2B3140",
        )
      '';
      button = raw ''
        (
            base: "#989DB640",
            hover: "#5F627366",
            pressed: "#272A389F",
            selected: "#5F627366",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#FFFFFF33",
            on: "#FFFFFFFF",
            disabled: "#989DB620",
            on_disabled: "#FFFFFFA6",
            border: "#B7BCD6FF",
            disabled_border: "#B7BCD680",
        )
      '';
      control_tint = raw ''
        Some("#7F849CFF")
      '';
      destructive = raw ''
        (
            base: "#F38BA8FF",
            hover: "#D5839FFF",
            pressed: "#825067FF",
            selected: "#D5839FFF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#F38BA8FF",
            on_disabled: "#7A4654FF",
            border: "#F38BA8FF",
            disabled_border: "#F38BA880",
        )
      '';
      destructive_button = raw ''
        (
            base: "#F38BA8FF",
            hover: "#D5839FFF",
            pressed: "#825067FF",
            selected: "#D5839FFF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#02020FFF",
            on: "#000000FF",
            disabled: "#F38BA8FF",
            on_disabled: "#00000080",
            border: "#F38BA8FF",
            disabled_border: "#F38BA880",
        )
      '';
      icon_button = raw ''
        (
            base: "#00000000",
            hover: "#5D627933",
            pressed: "#12142780",
            selected: "#5D627933",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#B7BCD633",
            on: "#B7BCD6FF",
            disabled: "#00000000",
            on_disabled: "#B7BCD6A6",
            border: "#B7BCD6FF",
            disabled_border: "#B7BCD680",
        )
      '';
      link_button = raw ''
        (
            base: "#00000000",
            hover: "#00000000",
            pressed: "#00000000",
            selected: "#00000000",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#CBA6F733",
            on: "#CBA6F7FF",
            disabled: "#00000000",
            on_disabled: "#66537C80",
            border: "#B7BCD6FF",
            disabled_border: "#B7BCD680",
        )
      '';
      list_button = raw ''
        (
            base: "#00000000",
            hover: "#00000000",
            pressed: "#12142780",
            selected: "#00000000",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#FFFFFF33",
            on: "#FFFFFFFF",
            disabled: "#00000000",
            on_disabled: "#FFFFFFA6",
            border: "#B7BCD6FF",
            disabled_border: "#B7BCD680",
        )
      '';
      name = raw ''
        "catppuccin-mocha-mauve+round"
      '';
      palette = raw ''
        (
            name: "catppuccin-mocha-mauve+round",
            bright_red: "#F38BA8FF",
            bright_green: "#A6E3A1FF",
            bright_orange: "#FAB387FF",
            gray_1: "#181825FF",
            gray_2: "#1E1E2EFF",
            neutral_0: "#11111BFF",
            neutral_1: "#181825FF",
            neutral_2: "#1E1E2EFF",
            neutral_3: "#313244FF",
            neutral_4: "#45475AFF",
            neutral_5: "#585B70FF",
            neutral_6: "#6C7086FF",
            neutral_7: "#7F849CFF",
            neutral_8: "#9399B2FF",
            neutral_9: "#A6ADC8FF",
            neutral_10: "#BAC2DEFF",
            accent_blue: "#89B4FAFF",
            accent_indigo: "#CBA6F7FF",
            accent_purple: "#B4BEFEFF",
            accent_pink: "#F5C2E7FF",
            accent_red: "#F38BA8FF",
            accent_orange: "#FAB387FF",
            accent_yellow: "#F9E2AFFF",
            accent_green: "#A6E3A1FF",
            accent_warm_grey: "#9399B2FF",
            ext_warm_grey: "#9399B2FF",
            ext_orange: "#FAB387FF",
            ext_yellow: "#F9E2AFFF",
            ext_blue: "#89B4FAFF",
            ext_purple: "#B4BEFEFF",
            ext_pink: "#F5C2E7FF",
            ext_indigo: "#CBA6F7FF",
        )
      '';
      primary = raw ''
        (
            base: "#313244FF",
            component: (
                base: "#404254FF",
                hover: "#535465FF",
                pressed: "#666776FF",
                selected: "#535465FF",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#40425480",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#5A5B69FF",
            on: "#FFFFFFFF",
            small_widget: "#3F404640",
        )
      '';
      secondary = raw ''
        (
            base: "#45475AFF",
            component: (
                base: "#4D4F63FF",
                hover: "#5F6172FF",
                pressed: "#717282FF",
                selected: "#5F6172FF",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#4D4F6380",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#6A6C7BFF",
            on: "#FFFFFFFF",
            small_widget: "#55565C40",
        )
      '';
      shade = raw ''
        "#00000052"
      '';
      success = raw ''
        (
            base: "#A6E3A1FF",
            hover: "#97C999FF",
            pressed: "#5C7C64FF",
            selected: "#97C999FF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#A6E3A1FF",
            on_disabled: "#537250FF",
            border: "#A6E3A1FF",
            disabled_border: "#A6E3A180",
        )
      '';
      success_button = raw ''
        (
            base: "#A6E3A1FF",
            hover: "#97C999FF",
            pressed: "#5C7C64FF",
            selected: "#97C999FF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#02020FFF",
            on: "#000000FF",
            disabled: "#A6E3A1FF",
            on_disabled: "#00000080",
            border: "#A6E3A1FF",
            disabled_border: "#A6E3A180",
        )
      '';
      text_button = raw ''
        (
            base: "#00000000",
            hover: "#5D627933",
            pressed: "#12142780",
            selected: "#5D627933",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#CBA6F733",
            on: "#CBA6F7FF",
            disabled: "#00000000",
            on_disabled: "#CBA6F7A6",
            border: "#B7BCD6FF",
            disabled_border: "#B7BCD680",
        )
      '';
      text_tint = raw ''
        Some("#CDD6F4FF")
      '';
      transparent_background = raw ''
        (
            base: "#1E1E2EC2",
            component: (
                base: "#313243C2",
                hover: "#454554C8",
                pressed: "#585865CE",
                selected: "#454554C8",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#31324361",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#494956CE",
            on: "#FAFCFFFF",
            small_widget: "#2B2B3140",
        )
      '';
      transparent_primary = raw ''
        (
            base: "#313244FF",
            component: (
                base: "#404254FF",
                hover: "#404254FF",
                pressed: "#404254FF",
                selected: "#404254FF",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#40425480",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#5A5B69FF",
            on: "#FFFFFFFF",
            small_widget: "#3F404640",
        )
      '';
      transparent_secondary = raw ''
        (
            base: "#45475AFF",
            component: (
                base: "#4D4F63FF",
                hover: "#5F6172FF",
                pressed: "#717282FF",
                selected: "#5F6172FF",
                selected_text: "#CBA6F7FF",
                focus: "#CBA6F7FF",
                divider: "#FFFFFF33",
                on: "#FFFFFFFF",
                disabled: "#4D4F6380",
                on_disabled: "#FFFFFFA6",
                border: "#B7BCD6FF",
                disabled_border: "#B7BCD680",
            ),
            divider: "#6A6C7BFF",
            on: "#FFFFFFFF",
            small_widget: "#55565C40",
        )
      '';
      warning = raw ''
        (
            base: "#F9E2AFFF",
            hover: "#DAC8A4FF",
            pressed: "#857B6BFF",
            selected: "#DAC8A4FF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#000000FF",
            on: "#000000FF",
            disabled: "#F9E2AFFF",
            on_disabled: "#7D7158FF",
            border: "#F9E2AFFF",
            disabled_border: "#F9E2AF80",
        )
      '';
      warning_button = raw ''
        (
            base: "#F9E2AFFF",
            hover: "#DAC8A4FF",
            pressed: "#857B6BFF",
            selected: "#DAC8A4FF",
            selected_text: "#CBA6F7FF",
            focus: "#CBA6F7FF",
            divider: "#FFFFFFFF",
            on: "#000000FF",
            disabled: "#F9E2AFFF",
            on_disabled: "#00000080",
            border: "#F9E2AFFF",
            disabled_border: "#F9E2AF80",
        )
      '';
      window_hint = raw ''
        Some((
            red: 0.7960785,
            green: 0.6509804,
            blue: 0.9686275,
        ))
      '';
  };

  builder = {
      accent = raw ''
        Some("#CBA6F7FF")
      '';
      bg_color = raw ''
        Some("#1E1E2EFF")
      '';
      destructive = raw ''
        Some("#F38BA8FF")
      '';
      neutral_tint = raw ''
        Some("#7F849CFF")
      '';
      palette = raw ''
        Dark((
            name: "catppuccin-mocha-mauve+round",
            bright_red: "#F38BA8FF",
            bright_green: "#A6E3A1FF",
            bright_orange: "#FAB387FF",
            gray_1: "#181825FF",
            gray_2: "#1E1E2EFF",
            neutral_0: "#11111BFF",
            neutral_1: "#181825FF",
            neutral_2: "#1E1E2EFF",
            neutral_3: "#313244FF",
            neutral_4: "#45475AFF",
            neutral_5: "#585B70FF",
            neutral_6: "#6C7086FF",
            neutral_7: "#7F849CFF",
            neutral_8: "#9399B2FF",
            neutral_9: "#A6ADC8FF",
            neutral_10: "#BAC2DEFF",
            accent_blue: "#89B4FAFF",
            accent_indigo: "#CBA6F7FF",
            accent_purple: "#B4BEFEFF",
            accent_pink: "#F5C2E7FF",
            accent_red: "#F38BA8FF",
            accent_orange: "#FAB387FF",
            accent_yellow: "#F9E2AFFF",
            accent_green: "#A6E3A1FF",
            accent_warm_grey: "#9399B2FF",
            ext_warm_grey: "#9399B2FF",
            ext_orange: "#FAB387FF",
            ext_yellow: "#F9E2AFFF",
            ext_blue: "#89B4FAFF",
            ext_purple: "#B4BEFEFF",
            ext_pink: "#F5C2E7FF",
            ext_indigo: "#CBA6F7FF",
        ))
      '';
      primary_container_bg = raw ''
        Some("#313244FF")
      '';
      secondary_container_bg = raw ''
        Some("#45475AFF")
      '';
      success = raw ''
        Some("#A6E3A1FF")
      '';
      text_tint = raw ''
        Some("#CDD6F4FF")
      '';
      warning = raw ''
        Some("#F9E2AFFF")
      '';
      window_hint = raw ''
        Some("#CBA6F7FF")
      '';
  };
in

lib.mkIf osConfig.services.cosmic.enable {
  wayland.desktopManager.cosmic.configFile = {
    "com.system76.CosmicTheme.Dark" = { version = 2; entries = theme; };
    "com.system76.CosmicTheme.Dark.Builder" = { version = 2; entries = builder; };

    # The terminal picks its scheme by name; the scheme itself is defined here.
    "com.system76.CosmicTerm".entries = {
      syntax_theme_dark = "Catppuccin Mocha";
      color_schemes_dark = raw ''
        {
            0: (
                name: "Catppuccin Mocha",
                foreground: "#CDD6F4",
                cursor: "#F5E0DC",
                bright_foreground: "#CDD6F4",
                dim_foreground: "#6C7086",
                normal: (
                    black: "#45475A",
                    red: "#F38BA8",
                    green: "#A6E3A1",
                    yellow: "#F9E2AF",
                    blue: "#89B4FA",
                    magenta: "#F5C2E7",
                    cyan: "#94E2D5",
                    white: "#BAC2DE",
                ),
                bright: (
                    black: "#585B70",
                    red: "#F38BA8",
                    green: "#A6E3A1",
                    yellow: "#F9E2AF",
                    blue: "#89B4FA",
                    magenta: "#F5C2E7",
                    cyan: "#94E2D5",
                    white: "#A6ADC8",
                ),
                dim: (
                    black: "#45475A",
                    red: "#F38BA8",
                    green: "#A6E3A1",
                    yellow: "#F9E2AF",
                    blue: "#89B4FA",
                    magenta: "#F5C2E7",
                    cyan: "#94E2D5",
                    white: "#BAC2DE",
                ),
            ),
        }
      '';
    };
  };
}
