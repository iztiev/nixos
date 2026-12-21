{ pkgs, ... }:

# `update`: refresh flake inputs, rebuild, then commit and push flake.lock.
# `rebuild`: rebuild from ~/nixos as it is.
# `reboot`: reboot into the running specialisation (or main); see below.
#
# Both take the name of one of this machine's specialisations (e.g. `update
# llm`, `rebuild llm` on thea) and switch into it; without one they switch to
# the default system, also when a specialisation is running now. Any other
# word given to update is a flake input name, as before.
let
  # Sets $spec_args: --specialisation <name> when a word in "$@" names one of
  # this machine's specialisations, and $rest: the other words. Only the
  # names are evaluated, so this is quick.
  pickSpecialisation = ''
    host=$(cat /proc/sys/kernel/hostname)
    specs=$(nix eval --json "$repo#nixosConfigurations.$host.config.specialisation" \
      --apply builtins.attrNames)
    spec_args=()
    rest=()
    for word in "$@"; do
      if ${pkgs.jq}/bin/jq -e --arg w "$word" 'index($w) != null' <<<"$specs" >/dev/null; then
        [ ''${#spec_args[@]} -eq 0 ] || { echo "only one specialisation at a time" >&2; exit 1; }
        spec_args=(--specialisation "$word")
      else
        rest+=("$word")
      fi
    done
  '';
in
{
  # `update` refreshes every input, `update llm-agents` just the ones named,
  # `update llm` all of them and then switches into thea's llm entry.
  # It first pulls, so it builds on the lock another machine already pushed
  # (rhea and thea update the same flake.lock); a local commit not yet pushed
  # stops it before anything changes. It rebuilds whenever the lock differs
  # from the one it last built here (~/.local/state/nixos-update), and commits
  # and pushes only lock changes not yet on origin.
  # Only after the rebuild succeeds is flake.lock committed (nothing else) and
  # pushed. If the rebuild fails, flake.lock stays modified: fix the problem
  # or undo it with `git -C ~/nixos restore flake.lock`.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "update";
      text = ''
        repo="$HOME/nixos"
        cd "$repo"

        # Fingerprint of the lock this machine was last rebuilt from by
        # update (none yet on the first run, so that run always rebuilds).
        state="''${XDG_STATE_HOME:-$HOME/.local/state}/nixos-update/last-built-lock"
        built=$(cat "$state" 2>/dev/null || true)

        # Start from what the other machines pushed. fetch + fast-forward
        # merge, not pull: pull may be set to rebase, which refuses to run
        # with any uncommitted change in the repo.
        if ! { git fetch --quiet && git merge --ff-only --quiet '@{u}'; }; then
          echo "update: could not fast-forward to origin; sort out git first." >&2
          exit 1
        fi

        ${pickSpecialisation}
        nix flake update --flake "$repo" "''${rest[@]}"

        # nixpkgs-llm-agents back onto llm-agents' own nixpkgs revision
        # (flake.nix): only builds made with it are in numtide's cache.
        agents=$(${pkgs.jq}/bin/jq -r '.nodes["llm-agents"].locked | "github:\(.owner)/\(.repo)/\(.rev)"' flake.lock)
        rev=$(nix flake metadata --json "$agents" \
          | ${pkgs.jq}/bin/jq -r '.locks.nodes[.locks.nodes.root.inputs.nixpkgs].locked.rev')
        nix flake lock "$repo" --override-input nixpkgs-llm-agents "github:NixOS/nixpkgs/$rev"

        # Rebuild unless this exact lock was already built here: covers locks
        # changed by the pull, by the update, or left by a failed earlier run.
        # A specialisation asked for: always switch (the build is cached if
        # the lock was built already), the point is to get into it.
        lock=$(git hash-object flake.lock)
        if [ "$lock" = "$built" ] && [ ''${#spec_args[@]} -eq 0 ]; then
          echo "update: already built with this flake.lock, nothing to rebuild."
        elif nixos-rebuild switch --flake "$repo" --sudo "''${spec_args[@]}"; then
          mkdir -p "$(dirname "$state")"
          echo "$lock" > "$state"
        else
          echo "update: rebuild failed; any new flake.lock changes left uncommitted." >&2
          exit 1
        fi

        # Nothing of ours to commit, e.g. another machine updated first and
        # we rebuilt from the lock it pushed.
        if git diff --quiet HEAD -- flake.lock; then
          echo "update: flake.lock matches origin; nothing to commit."
          exit 0
        fi

        git commit --quiet -m "updated flake on $(date '+%Y-%m-%d %H:%M')" -- flake.lock
        if ! git push --quiet; then
          # Another machine pushed meanwhile. Drop this lock commit (--keep
          # leaves any other uncommitted work alone), so the next run pulls
          # theirs and updates on top of it.
          git reset --quiet --keep HEAD~1
          git restore flake.lock
          echo "update: push rejected: another machine pushed meanwhile." >&2
          echo "  This lock commit was undone. Run update again." >&2
          exit 1
        fi
        echo "update: rebuilt, committed and pushed: $(git log -1 --format=%s)"
      '';
    })

    # rebuild [specialisation]: nixos-rebuild switch from ~/nixos. No #name:
    # nixos-rebuild picks the config named after this machine's hostname.
    # --sudo: evaluate and build as iztiev, sudo only to activate. Root has no
    # SSH key, so it couldn't fetch private inputs (e.g. a git+ssh repo).
    (pkgs.writeShellApplication {
      name = "rebuild";
      text = ''
        repo="$HOME/nixos"
        ${pickSpecialisation}
        if [ ''${#rest[@]} -gt 0 ]; then
          echo "rebuild: no specialisation named: ''${rest[*]} (this machine has: $specs)" >&2
          exit 1
        fi
        nixos-rebuild switch --flake "$repo" --sudo "''${spec_args[@]}"
      '';
    })

    # reboot [main | specialisation]: reboot into the newest generation, as
    # the default system (main) or one of its specialisations. Without a
    # word: whichever of them is running now. Once only (systemd's one-shot
    # boot entry); the boot menu default stays as it is. Before the system's
    # own reboot in PATH; `sudo reboot` still runs that one.
    (pkgs.writeShellApplication {
      name = "reboot";
      runtimeInputs = [ pkgs.gnugrep pkgs.coreutils ];
      text = ''
        profile=/nix/var/nix/profiles/system
        newest=$(readlink -f "$profile")

        # What runs now: a specialisation of some generation, or a default
        # system (main).
        running=$(readlink -f /run/current-system)
        current=main
        for spec in "$profile"-*-link/specialisation/*; do
          [ -e "$spec" ] || continue
          if [ "$(readlink -f "$spec")" = "$running" ]; then
            current=$(basename "$spec")
          fi
        done

        if [ $# -gt 1 ]; then
          echo "usage: reboot [main | specialisation]" >&2
          exit 1
        fi
        want=''${1:-$current}

        if [ "$want" = main ]; then
          target=$newest
        elif [ -e "$newest/specialisation/$want" ]; then
          target=$(readlink -f "$newest/specialisation/$want")
        else
          have=""
          for s in "$newest"/specialisation/*; do
            [ -e "$s" ] && have+="$(basename "$s") "
          done
          echo "reboot: no specialisation '$want' in the newest generation (has: main $have)" >&2
          exit 1
        fi

        # The boot entry of that system. Entries name the system by its init
        # path. /boot is root-only (0700), so grep searches the folder itself
        # as root: a *.conf glob would be expanded by this user's shell, which
        # can't list it.
        entry=$(sudo grep -rlF --include='*.conf' "$target/init" /boot/loader/entries | head -1 || true)
        if [ -z "$entry" ]; then
          echo "reboot: no boot entry for $want ($target); run rebuild first?" >&2
          exit 1
        fi
        echo "reboot: into $want (now: $current)"
        sudo systemctl reboot --boot-loader-entry="$(basename "$entry")"
      '';
    })
  ];
}
