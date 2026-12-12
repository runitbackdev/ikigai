# Nix itself: flakes, the binary cache CI fills, weekly garbage collection in place of
# paccache, the store deduplicated at night, and the wheel group allowed to use the cache
# from a rebuild.
{
  config,
  lib,
  ...
}:
let
  cfg = config.ikigai;
in
{
  config = lib.mkIf cfg.enable {
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # A garbage collection keeps what a dev shell was built from, so the next
      # `nix develop` after one does not rebuild or re-download the shell.
      keep-outputs = true;
      trusted-users = [ "@wheel" ];
      substituters = [ "https://ikigai-desktop.cachix.org" ];
      trusted-public-keys = [ "ikigai-desktop.cachix.org-1:U+xIEO/ryk/+zJxA6nYXJTFdaT7uIu2VY3DkqhLX2B4=" ];
    };
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
    # Identical files in the store become hard links, on a timer (03:45) rather than at
    # the end of every build, where it made each build wait on it.
    nix.optimise.automatic = true;
    # Ten generations stay in the boot menu; rollback is picking one.
    boot.loader.systemd-boot.configurationLimit = lib.mkDefault 10;
    # A new generation gets three tries to reach boot-complete.target. One that never
    # does, a driver that hangs before the greeter, is skipped for the one before it
    # without anyone at the boot menu.
    boot.loader.systemd-boot.bootCounting.enable = lib.mkDefault true;
  };
}
