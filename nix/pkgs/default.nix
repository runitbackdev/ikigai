# The overlay: Ikigai's own packages and the compositor fork in place of nixpkgs' own,
# and the names the rest of the tree uses (`zen`, `zed`) for packages nixpkgs names otherwise.
{ inputs }:
final: prev: {
  cosmic-comp = final.callPackage ./cosmic-comp.nix { cosmic-comp = prev.cosmic-comp; };

  # nixpkgs is at 0.41.1 and its bump (NixOS/nixpkgs#598260) stops at 0.45.0. This is that
  # PR's change at 0.45.1; drop the override once nixpkgs has 0.45.1 or later.
  agent-browser = final.callPackage ./agent-browser.nix {
    agent-browser = prev.agent-browser.overrideAttrs (
      finalAttrs: prevAttrs: {
        version = "0.45.1";
        src = final.fetchFromGitHub {
          owner = "vercel-labs";
          repo = "agent-browser";
          tag = "v${finalAttrs.version}";
          hash = "sha256-sPJfYU7CjBs7uht/Ss2wLUjhLUXYbyR5STBf1lSZ0K4=";
        };
        cargoHash = "sha256-WxUq129z7qaVqETCmXxr/ZJbBCwhNDJ/6/o8V17QFyg=";
        # nixpkgs' substitutions, at the places 0.45.1 keeps those paths: `which` is probed
        # at runtime, and /bin/sleep and /bin/false are what the tests spawn.
        postPatch = ''
          substituteInPlace src/doctor/helpers.rs src/install.rs src/native/cdp/chrome.rs \
            src/native/cdp/lightpanda.rs src/native/cdp/obscura.rs \
            src/native/webdriver/driver.rs \
            --replace-fail '"which"' '"${final.lib.getExe final.which}"'
          substituteInPlace src/native/browser.rs src/admission.rs \
            --replace-fail '"/bin/sleep"' '"${final.lib.getExe' final.coreutils "sleep"}"'
          substituteInPlace src/native/e2e_tests.rs \
            --replace-fail '"/bin/false"' '"${final.lib.getExe' final.coreutils "false"}"'
        '';
        # These launch Chrome, which the sandbox does not have. The first is the PR's skip;
        # the second is new in 0.45.1.
        checkFlags = [
          "--skip=native::actions::tests::a_rejected_write_with_stripped_credentials_still_reaches_the_replay"
          "--skip=native::actions::tests::locator_metadata_is_denied_when_get_is_denied_and_refused_on_non_locator_actions"
        ];
        # The dashboard takes its version and source from here; only its dependency hash is
        # its own.
        passthru = prevAttrs.passthru // {
          dashboard = prevAttrs.passthru.dashboard.overrideAttrs (old: {
            pnpmDeps = old.pnpmDeps.overrideAttrs {
              outputHash = "sha256-gSxTBHR2Fcaq/hUSiOMK5W+6+fLw/D2sCRurXEP8ApI=";
            };
          });
        };
      }
    );
  };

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

  # Discord Phoenix from nixcord, stock. PTB over stable: Phoenix moves fast and stable
  # lagged far behind. Not canary: Nix pins one snapshot until the next flake update, so an
  # untested build would stick.
  discord-phoenix = (inputs.nixcord.overlays.default final prev).nixcord.discord-phoenix-ptb;
}
