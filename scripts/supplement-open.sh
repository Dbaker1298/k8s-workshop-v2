#!/usr/bin/env bash
# Opens the supplements' index in a browser, from the clone: under WSL in Windows'
# own browser, on a Linux desktop in its browser. With neither, it points to the
# same pages on the course's site, to read on a laptop instead.
#
# Run it from the clone: task supplement:open
set -euo pipefail

page="curriculum/supplemental/index.html"
if [ ! -f "$page" ]; then
  echo "supplement:open: no $page here. Run it from your clone of the course repo." >&2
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
Read them on your laptop instead, on the course's site:

  https://dbaker1298.github.io/k8s-workshop-v2/

Run their commands here, on this machine. See docs/supplement-setup.md,
"No browser on your own VM".
EOF
