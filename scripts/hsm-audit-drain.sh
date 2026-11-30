#!/usr/bin/env bash
# Read the YubiHSM audit log into a file and mark the entries consumed.
#
# The HSM runs with force-audit: once its 62-entry log buffer is full and unread
# it refuses every operation. Run this before each signing run. The entries are
# appended to $YUBIHSM_AUDIT_DIR/audit.log (default: $RUNNER_TEMP or /tmp), which
# on the signer host is a directory of the instance and so outlives the job.
#
# Credentials come from PKCS11_URI (pin=<4 hex digits of the auth key ID><password>)
# and the connector from the PKCS#11 configuration, as for the signing steps.
set -euo pipefail

PIN=$(printf '%s' "${PKCS11_URI:?PKCS11_URI is not set}" | sed -n 's/.*pin=\([^;]*\).*/\1/p')
CONF="${YUBIHSM_PKCS11_CONF:-/etc/yubihsm_pkcs11.conf}"
CONNECTOR=$(sed -n 's/^connector *= *//p' "$CONF")
YS=(yubihsm-shell -C "$CONNECTOR" --authkey "$((16#${PIN:0:4}))" -p "${PIN:4}")

DIR="${YUBIHSM_AUDIT_DIR:-${RUNNER_TEMP:-/tmp}}"
mkdir -p "$DIR"
LOG="$DIR/audit.log"

TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
"${YS[@]}" -a get-logs > "$TMP" 2>&1 || { sed 's/-p [^ ]*/-p ***/' "$TMP" >&2; exit 1; }

LAST=$(sed -n 's/^item: *\([0-9][0-9]*\) .*/\1/p' "$TMP" | tail -1)
if [ -z "$LAST" ]; then
  echo "HSM audit log: nothing new"
  exit 0
fi

{ echo "# $(date -u +%FT%TZ) run=${GITHUB_RUN_ID:-manual} sha=${GITHUB_SHA:-}"; grep '^item:' "$TMP"; } >> "$LOG"
"${YS[@]}" -a set-log-index --log-index="$LAST" > /dev/null
echo "HSM audit log: $(grep -c '^item:' "$TMP") entries up to $LAST written to $LOG"
