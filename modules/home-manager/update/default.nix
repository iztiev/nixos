{ pkgs, ... }:

# `update`: refresh flake inputs, rebuild, then commit and push flake.lock.
{
  # `update` refreshes every input, `update llm-agents` just the ones named.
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

        nix flake update --flake "$repo" "$@"

        # nixpkgs-llm-agents back onto llm-agents' own nixpkgs revision
        # (flake.nix): only builds made with it are in numtide's cache.
        agents=$(${pkgs.jq}/bin/jq -r '.nodes["llm-agents"].locked | "github:\(.owner)/\(.repo)/\(.rev)"' flake.lock)
        rev=$(nix flake metadata --json "$agents" \
          | ${pkgs.jq}/bin/jq -r '.locks.nodes[.locks.nodes.root.inputs.nixpkgs].locked.rev')
        nix flake lock "$repo" --override-input nixpkgs-llm-agents "github:NixOS/nixpkgs/$rev"

        # Rebuild unless this exact lock was already built here: covers locks
        # changed by the pull, by the update, or left by a failed earlier run.
        lock=$(git hash-object flake.lock)
        if [ "$lock" = "$built" ]; then
          echo "update: already built with this flake.lock, nothing to rebuild."
        elif nixos-rebuild switch --flake "$repo" --sudo; then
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
  ];
}
