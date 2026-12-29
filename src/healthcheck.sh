#!/busybox/sh
set -eu

VAULT_SYNC_INTERVAL="${VAULT_SYNC_INTERVAL:-120}"

STATUS=$(/busybox/wget -qO- http://127.0.0.1:8087/status)

if ! echo "$STATUS" | grep -Eq '"success"[[:space:]]*:[[:space:]]*true'; then
    echo "API status request was not successful"
    exit 1
fi

if ! echo "$STATUS" | grep -Eq '"status"[[:space:]]*:[[:space:]]*"unlocked"'; then
    echo "Vault is not unlocked"
    exit 1
fi

# sleep also accepts values like "5m". The maximum age can only be calculated from whole seconds.
case "$VAULT_SYNC_INTERVAL" in
    *[!0-9]*)
        echo "Vault is unlocked, sync age not checked (VAULT_SYNC_INTERVAL is not in whole seconds)"
        exit 0
        ;;
esac

LAST_SYNC=$(echo "$STATUS" | sed -nE 's/.*"lastSync"[[:space:]]*:[[:space:]]*"([0-9-]+)T([0-9:]+)[^"]*".*/\1 \2/p')
if [ -z "$LAST_SYNC" ]; then
    echo "Vault has never been synced"
    exit 1
fi

# Allow a few failed syncs, so that a short network problem does not make the container unhealthy.
MAX_AGE=$((VAULT_SYNC_INTERVAL * 3 + 60))
AGE=$(($(date -u +%s) - $(date -u -d "$LAST_SYNC" +%s)))
if [ "$AGE" -gt "$MAX_AGE" ]; then
    echo "Last vault sync was $AGE seconds ago (maximum: $MAX_AGE)"
    exit 1
fi

echo "Vault is unlocked, last sync was $AGE seconds ago"
