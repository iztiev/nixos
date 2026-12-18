{ lib, pkgs, ... }:

# Slack keeps its settings in one state file together with workspaces and
# login state, and rewrites it constantly, so Home Manager can't own the file.
# Instead Slack's launcher sets just these values each time Slack starts, in
# settings.userChoices: Slack rebuilds its settings at startup from layers
# (its defaults, IT defaults, userChoices, IT policy), and userChoices is
# where its own menu and zoom buttons store your choice.
#   autoHideMenuBar  menu bar hidden, Alt shows it (Window → Always Show Menu Bar)
#   zoomLevel        3 = 150% (Slack's steps: 0 100%, 1 110%, 2 125%, 3 150%, 4 175%, 5 200%)
# Skipped if Slack is already running (it would overwrite the change when it
# quits) and before Slack's first start (no file yet).
let
  applySettings = pkgs.writeShellScript "slack-settings" ''
    state="$HOME/.config/Slack/storage/root-state.json"
    [ -f "$state" ] || exit 0
    ${pkgs.procps}/bin/pgrep -f '/lib/slack/slack' >/dev/null && exit 0
    tmp="$(mktemp "$state.XXXXXX")" || exit 0
    if ${lib.getExe pkgs.jq} '.settings.userChoices += { autoHideMenuBar: true, zoomLevel: 3 } | .settings += { autoHideMenuBar: true, zoomLevel: 3 }' "$state" > "$tmp"; then
      mv "$tmp" "$state"
    else
      rm -f "$tmp"
    fi
  '';

  # Slack with its launcher running the above first. The menu entry calls the
  # launcher by full path, so it is rewritten to point at this one.
  slack = pkgs.symlinkJoin {
    name = "slack-${pkgs.slack.version}";
    paths = [ pkgs.slack ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm $out/bin/slack
      makeWrapper ${pkgs.slack}/bin/slack $out/bin/slack --run ${applySettings}
      for f in ${pkgs.slack}/share/applications/*.desktop; do
        rm $out/share/applications/$(basename $f)
        sed "s|${pkgs.slack}/bin/slack|$out/bin/slack|g" $f > $out/share/applications/$(basename $f)
      done
    '';
    inherit (pkgs.slack) meta;
  };
in
{
  # x86-only: skipped on ARM hosts like the rest of the platform-filtered apps.
  home.packages = lib.optional (lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.slack) slack;
}
