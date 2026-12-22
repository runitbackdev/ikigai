# agent-browser (Vercel Labs) on the store's Chromium, always headless: a browser for coding
# agents that cannot open a window or take focus from a game. WAYLAND_DISPLAY names a socket
# that does not exist rather than being unset, since libwayland falls back to wayland-0, so
# `--headed` fails instead of reaching the desktop. Chromium stays out of the profile: Zen is
# the only browser with a launcher entry.
{
  symlinkJoin,
  makeWrapper,
  agent-browser,
  chromium,
}:
symlinkJoin {
  name = "agent-browser-${agent-browser.version}-ikigai";
  paths = [ agent-browser ];
  nativeBuildInputs = [ makeWrapper ];
  # Upstream's default session is one browser shared by every agent on the machine; each
  # Claude Code session gets its own unless it names one. It starts on first use and quits
  # after 10 idle minutes (upstream: an hour), so only sessions using a page cost memory.
  postBuild = ''
    wrapProgram $out/bin/agent-browser \
      --set-default AGENT_BROWSER_EXECUTABLE_PATH ${chromium}/bin/chromium \
      --set AGENT_BROWSER_HEADED false \
      --set-default AGENT_BROWSER_IDLE_TIMEOUT_MS 600000 \
      --set WAYLAND_DISPLAY ikigai-headless \
      --unset DISPLAY \
      --run 'export AGENT_BROWSER_SESSION="''${AGENT_BROWSER_SESSION:-''${CLAUDE_CODE_SESSION_ID:-default}}"'
  '';
  inherit (agent-browser) meta;
}
