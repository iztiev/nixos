#!/usr/bin/env bash
# Get a Seafile API token for the account in secrets/documents.yaml and store
# it there (seafile-token), for the Documents sync on rhea, thea and gaia
# (services.documents-sync). Asks for the account's Seafile password; it is
# sent to the server only, never stored or shown. Then commit the file and
# rebuild the machines.
#
#   ./scripts/seafile-token.sh
#
# Needs the admin age key (~/.config/sops/age/keys.txt), like any secret edit.
# The token never expires, but Seafile deletes it, and the machines' sync
# tokens for the library, when the account's password changes (or the account
# is deactivated). After a password change: run this again, commit, rebuild,
# and reconnect each machine: seaf-cli desync -d ~/Documents, then
# systemctl --user restart seafile-documents-setup.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."
FILE=secrets/documents.yaml

url=$(sops -d --extract '["seafile-url"]' "$FILE")
user=$(sops -d --extract '["seafile-user"]' "$FILE")

read -rsp "Seafile password for $user: " password
echo

# The password goes to curl on stdin, not on its command line
response=$(printf '%s' "$password" | curl -sS --fail-with-body \
  --data-urlencode "username=$user" --data-urlencode "password@-" \
  "$url/api2/auth-token/") || { echo "Login failed: $response" >&2; exit 1; }
unset password

token=$(jq -er .token <<<"$response") || { echo "No token in the answer: $response" >&2; exit 1; }
jq -n --arg t "$token" '$t' | sops set --value-stdin "$FILE" '["seafile-token"]'
echo "Token stored in $FILE: commit it, then rebuild rhea, thea and gaia."
