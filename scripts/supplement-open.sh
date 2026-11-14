#!/usr/bin/env bash
# Opens the supplements' index in a browser, from the clone: under WSL in Windows'
# own browser, on a Linux desktop in its browser. With neither, it says how to read
# the pages on a laptop instead, from a ZIP of the repo.
#
# Run it from the clone: task supplement:open
set -euo pipefail

page="curriculum/supplemental/index.html"
if [ ! -f "$page" ]; then
  echo "supplement:open: no $page here. Run it from your clone of the workshop repo." >&2
  exit 1
fi

if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null && command -v wslpath >/dev/null 2>&1; then
  # explorer.exe hands the file to Windows' default browser. It exits 1 even when
  # it worked, so its exit status says nothing.
  explorer.exe "$(wslpath -w "$page")" || true
  echo "Opened the supplements in your Windows browser."
  echo "If no browser window appeared, paste this into its address bar:"
  echo "  $(wslpath -w "$PWD/$page")"
  exit 0
fi

if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open >/dev/null 2>&1; then
  xdg-open "$page" >/dev/null 2>&1 &
  echo "Opened the supplements in your browser."
  echo "If no browser window appeared, open this file in it: $PWD/$page"
  exit 0
fi

cat <<EOF
This machine has no desktop, so there is no browser here to open the pages in.
Read them on your laptop instead:

  1. In your laptop's browser, open https://github.com/Dbaker1298/k8s-workshop-v2
     and sign in to GitHub if it asks.
  2. Click the green Code button, then Download ZIP.
  3. Unzip it, open the folder curriculum, then supplemental,
     and double-click index.html.

Run the commands here, on this machine. When the material changes, download the
ZIP again: it does not update itself. See docs/supplement-setup.md, "No browser
on your own VM".
EOF
