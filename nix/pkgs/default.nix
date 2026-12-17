# The overlay: Ikigai's own packages and the compositor fork in place of nixpkgs' own,
# and the names the rest of the tree uses (`zen`, `zed`) for packages nixpkgs names otherwise.
{ inputs }:
final: prev: {
  cosmic-comp = final.callPackage ./cosmic-comp.nix { cosmic-comp = prev.cosmic-comp; };

  ikigai-session = final.callPackage ./ikigai-session.nix { };
  ikigai-monitor = final.callPackage ./ikigai-monitor.nix { };
  ikigai-shell-plugins = final.callPackage ./ikigai-shell-plugins.nix { };
  ikigai-shell = final.callPackage ./ikigai-shell.nix { };
  ikigai-theme = final.callPackage ./ikigai-theme.nix { };
  ikigai-icons = final.callPackage ./ikigai-icons.nix { };
  ikigai-cosmic-config = final.callPackage ./cosmic-config.nix { };
  ikigai-commands = final.callPackage ./commands.nix { };
  phosphor-font = final.callPackage ./phosphor-font.nix { };

  zen = final.callPackage ./zen.nix {
    zen-beta = inputs.zen-browser.packages.${final.stdenv.hostPlatform.system}.beta;
  };
  # nixpkgs ships Zed's binary as zeditor (zed is ZFS's event daemon). Zed's own installer,
  # the Super+E shortcut, EDITOR and every doc say zed; this makes that name true here too.
  zed = final.writeShellScriptBin "zed" ''exec ${final.zed-editor}/bin/zeditor "$@"'';

  # TEMPORARY until NixOS/nixpkgs#600743 merges: the PR's package, built on our nixpkgs.
  # Its CEF names the timezone from readlink(/etc/localtime), one hop only, and in the FHS
  # sandbox that hop is /.host-etc/localtime, so Discord fell back to UTC. TZ spells it out.
  discord-phoenix =
    let
      unwrapped = final.callPackage "${inputs.discord-phoenix-pr}/pkgs/by-name/di/discord-phoenix/package.nix" {
        # PTB over stable: Phoenix moves fast and stable lags far behind. Not canary: Nix
        # pins one snapshot until the next flake update, so an untested build would stick.
        channel = "ptb";
      };
      # Phoenix's x86 download carries no icon, so the PR's entry names internet-chat, which
      # no theme here has: Vicinae and Alt+Tab drew a blank. The Electron client's download
      # still has Discord's mark, the one its package installed until 2026-12-11.
      icon = final.runCommandLocal "discord-icon.png" { nativeBuildInputs = [ final.brotli ]; } ''
        brotli -dc ${final.discord.src} | tar -xf - -O files/discord.png > $out
      '';
      entry = "share/applications/com.discord.libdiscord.desktop";
    in
    final.symlinkJoin {
      inherit (unwrapped) name version meta;
      paths = [ unwrapped ];
      nativeBuildInputs = [ final.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/discord-phoenix --run \
          'export TZ="''${TZ:-$(readlink -f /etc/localtime | sed "s|.*/zoneinfo/||")}"'
        rm -rf $out/share/applications
        mkdir -p $out/share/applications
        sed 's|^Icon=.*|Icon=com.discord.libdiscord|' ${unwrapped}/${entry} > $out/${entry}
        install -Dm644 ${icon} $out/share/icons/hicolor/256x256/apps/com.discord.libdiscord.png
      '';
    };
}
