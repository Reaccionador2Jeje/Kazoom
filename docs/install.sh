#!/usr/bin/env bash
set -eu
root="$HOME/.kzvm"
mkdir -p "$root/bin" "$root/versions"
cat > "$root/bin/kzvm" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
root="$HOME/.kzvm"
repo=https://github.com/Reaccionador2Jeje/Kazoom
api=https://api.github.com/repos/Reaccionador2Jeje/Kazoom
cmd="${1:-help}"
v="${2:-latest}"
resolve() {
 if [ "$v" = latest ]; then
 v=$(curl -fsSL "$api/releases/latest" 2>/dev/null | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p' | head -1) || v=''
 if [ -z "$v" ]; then v=0.3.0-dev; fi
 fi
 [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$ ]] || { echo "Invalid or unavailable version" >&2; exit 1; }
}
case "$cmd" in
 install)
 resolve
 if [ "$v" = 0.3.0-dev ]; then
 tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
 curl -fsSL https://raw.githubusercontent.com/Reaccionador2Jeje/Kazoom/5ee2f5f417eb3aa6ef85e5be113bafb77a7a6b30/main.mgo -o "$tmp/main.mgo"
 mkdir -p "$root/versions/$v"
 cp "$tmp/main.mgo" "$root/versions/$v/main.mgo"
 echo "$v" > "$root/current"
 echo "Installed Kazoom $v"
 exit 0
 fi
 tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
 curl -fsSL "$repo/releases/download/v$v/kazoom-$v.mgo" -o "$tmp/kazoom-$v.mgo"
 curl -fsSL "$repo/releases/download/v$v/SHA256SUMS" -o "$tmp/SHA256SUMS"
 (cd "$tmp"; grep -F "  kazoom-$v.mgo" SHA256SUMS | sha256sum -c -)
 mkdir -p "$root/versions/$v"
 cp "$tmp/kazoom-$v.mgo" "$root/versions/$v/main.mgo"
 echo "$v" > "$root/current";;
 use|default) resolve; test -f "$root/versions/$v/main.mgo"; echo "$v" > "$root/current";;
 ls) ls -1 "$root/versions";;
 ls-remote) curl -fsSL "$api/releases?per_page=100" | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p';;
 uninstall) resolve; if [ "$(cat "$root/current" 2>/dev/null || true)" = "$v" ]; then rm -f "$root/current"; fi; rm -rf "$root/versions/$v";;
 doctor) command -v memingo || echo "Memingo missing"; cat "$root/current" 2>/dev/null || true;;
 update) curl -fsSL https://raw.githubusercontent.com/Reaccionador2Jeje/Kazoom/main/docs/install.sh -o "$root/update.sh"; bash "$root/update.sh";;
 *) echo "kzvm install|use|default|ls|ls-remote|uninstall|doctor|update";;
esac
EOF
cat > "$root/bin/kazoom" <<'EOF'
#!/usr/bin/env bash
set -eu
root="$HOME/.kzvm"
v=$(cat "$root/current") || { echo "Run kzvm install VERSION" >&2; exit 1; }
case "${1:-}" in
 run|check|disasm|exec|compile)
  cmd="$1"
  if [ "$cmd" = compile ]; then
   [ "$#" -eq 3 ] || { echo "Usage: kazoom compile FILE OUTPUT" >&2; exit 2; }
  else
   [ "$#" -eq 2 ] || { echo "Usage: kazoom $cmd FILE" >&2; exit 2; }
  fi
  input="$2"
  [ -f "$input" ] || { echo "File not found: $input" >&2; exit 1; }
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cp -- "$root/versions/$v/main.mgo" "$tmp/main.mgo"
  cp -- "$input" "$tmp/input.kz"
  if [ "$cmd" = compile ]; then
   memingo run "$tmp/main.mgo" compile input.kz output.kzb
   test -f "$tmp/output.kzb"
   cp -- "$tmp/output.kzb" "$3"
  else
   memingo run "$tmp/main.mgo" "$cmd" input.kz
  fi
  ;;
 *) exec memingo run "$root/versions/$v/main.mgo" "$@";;
esac
EOF
chmod +x "$root/bin/kzvm" "$root/bin/kazoom"
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
 if [ -f "$rc" ] && ! grep -Fq '.kzvm/bin' "$rc"; then
 printf '\nexport PATH="$HOME/.kzvm/bin:$PATH"\n' >> "$rc"
 fi
done
echo 'Installed kzvm. Run: export PATH="$HOME/.kzvm/bin:$PATH"'
