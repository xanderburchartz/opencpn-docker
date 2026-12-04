#!/usr/bin/env bash
# Shows or hides the KasmVNC controls in the browser, set with OPENCPN_WEB_UI in .env:
#   hide (default)  only OpenCPN: no top bar, no side panel; the main window has no title
#                   bar, fills the screen, and the screen follows the browser size
#   sidebar         no top bar, but the side panel (on-screen keyboard for tablets,
#                   clipboard, full screen)
#   full            everything as the base image ships it
# Older Dutch names still work: OPENCPN_WEBBALK=verbergen|zijbalk|tonen.
# Works on a saved copy of the original pages, so switching back is always possible.
# If the base image changes these pages, nothing breaks: the script only adds a style
# rule and changes a URL parameter when it is present.
MODE=${OPENCPN_WEB_UI:-${OPENCPN_WEBBALK:-hide}}
case "$MODE" in
  verbergen) MODE=hide ;;
  zijbalk)   MODE=sidebar ;;
  tonen)     MODE=full ;;
esac
K=/kclient/public/index.html          # outer page with the top bar (#lsbar)
V=/usr/share/kasmvnc/www/index.html   # VNC page with the side panel and its handle
R=/etc/xdg/openbox/rc.xml             # Openbox: rule for the main window
for P in "$K" "$V" "$R"; do
  [ -f "$P" ] || continue
  [ -f "$P.orig" ] || cp "$P" "$P.orig"
  cp "$P.orig" "$P"
done
# Add a style rule after </title> (the VNC page is minified and has no </head>)
style() { [ -f "$2" ] && sed -i "0,/<\/title>/s##</title><style>$1</style>#" "$2"; }
case "$MODE" in
  hide)
    style '\#lsbar{display:none !important}' "$K"
    [ -f "$K" ] && sed -i 's#show_control_bar=true#show_control_bar=false#' "$K"
    style '\#noVNC_control_bar_anchor{display:none !important}' "$V"
    # Resize the remote screen to the browser (no dark border) instead of scaling the image
    [ -f "$K" ] && sed -i 's#resize=scale#resize=remote#' "$K"
    # Only the main window ("OpenCPN 5.x") without title bar and maximised.
    # Dialogs (Options, Route Manager) keep their title bar and can still be moved.
    [ -f "$R" ] && sed -i 's#<applications>#<applications><application class="OpenCPN" title="OpenCPN ?.*" type="normal"><decor>no</decor><maximized>yes</maximized></application>#' "$R"
    ;;
  sidebar)
    style '\#lsbar{display:none !important}' "$K"
    ;;
  full) ;;
  *) echo "web-ui: unknown value '$MODE', using full"; MODE=full ;;
esac
echo "web-ui: $MODE"
