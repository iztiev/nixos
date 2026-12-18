{ pkgs, ... }:

# `update`: refresh flake inputs, rebuild, then commit and push flake.lock.
{
  # `update` refreshes every input, `update llm-agents` just the ones named.
  # Only after the rebuild succeeds is flake.lock committed (nothing else) and
  # pushed. If the rebuild fails, flake.lock stays modified: fix the problem
  # or undo it with `git -C ~/nixos restore flake.lock`.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "update";
      text = ''
        repo="$HOME/nixos"
        cd "$repo"

        nix flake update --flake "$repo" "$@"

        if git diff --quiet HEAD -- flake.lock; then
          echo "update: flake.lock unchanged, nothing to rebuild or commit."
          exit 0
        fi

        if ! nixos-rebuild switch --flake "$repo" --sudo; then
          echo "update: rebuild failed; flake.lock left uncommitted." >&2
          exit 1
        fi

        git commit --quiet -m "updated flake on $(date '+%Y-%m-%d %H:%M')" -- flake.lock
        git push --quiet
        echo "update: rebuilt, committed and pushed: $(git log -1 --format=%s)"
      '';
    })
  ];
}
