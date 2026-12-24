cat > /usr/local/bin/omacut <<'EOF'
#!/bin/bash

if [[ ${1:-} == "-h" || ${1:-} == "--help" || ${1:-} == "-help" || ${1:-} == "help" ]]; then
  cat <<'USAGE'
Usage: omacut [video]

Open Omacut, the video trimmer, on a video if one is named.

Options:
  -h, --help    Show this help and exit
USAGE
  exit 0
fi

exec /usr/bin/omacut "$@"
EOF
chmod +x /usr/local/bin/omacut
