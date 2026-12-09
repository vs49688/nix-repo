#!/bin/sh
set -e

[ -z "$DB_HOST" ] && export DB_HOST="127.0.0.1"
[ -z "$DB_USER" ] && export DB_USER="realmd"
[ -z "$DB_PASS" ] && export DB_PASS="realmd"
[ -z "$DB_PORT" ] && export DB_PORT="3306"
[ -z "$DB_NAME" ] && export DB_NAME="realmd"

[ -z "$REALMD_CONFIG_PATH" ] && export REALMD_CONFIG_PATH="/config/realmd.conf"
[ -z "$REALMD_PORT"        ] && export REALMD_PORT=3724
[ -z "$REALMD_BIND_IP"     ] && export REALMD_BIND_IP="0.0.0.0"
[ -z "$REALMD_LOG_LEVEL"   ] && export REALMD_LOG_LEVEL=0

##
# Generate realmd.conf if needed
##
if [ ! -f "$REALMD_CONFIG_PATH" ]; then
    echo "[*] Generating $REALMD_CONFIG_PATH..."
    echo "[*]   DB_HOST            = $DB_HOST"
    echo "[*]   DB_USER            = $DB_USER"
    echo "[*]   DB_PASS            = <hidden>"
    echo "[*]   DB_PORT            = $DB_PORT"
    echo "[*]   DB_NAME            = $DB_NAME"
    echo "[*]   REALMD_CONFIG_PATH = $REALMD_CONFIG_PATH"
    echo "[*]   REALMD_PORT        = $REALMD_PORT"
    echo "[*]   REALMD_BIND_IP     = $REALMD_BIND_IP"
    echo "[*]   REALMD_LOG_LEVEL   = $REALMD_LOG_LEVEL"

    cat <<EOF > "$REALMD_CONFIG_PATH"
[RealmdConf]
ConfVersion       = 2021010100

LoginDatabaseInfo = $DB_HOST;$DB_PORT;$DB_USER;$DB_PASS;$DB_NAME
PidFile           = ""
RealmServerPort   = $REALMD_PORT
BindIP            = $REALMD_BIND_IP

LogLevel          = $REALMD_LOG_LEVEL
LogFile           = ""
EOF
else
    echo "[*] Not generating $REALMD_CONFIG_PATH, file exists..."
fi

##
# Initialise the database
##
db_root=/share/mangos/database
updateDB()
(
    export LC_ALL=C
    kind=$1 database=$2 previous=$3
    query='SELECT CONCAT_WS(CHAR(95),version,structure,content) FROM db_version ORDER BY version DESC, structure DESC, content DESC LIMIT 1'
    current=$(runDB --database="$database" -N -e "$query") || exit 1
    for file in "$db_root/$kind"/Updates/Rel??/Rel??_??_???_*.sql; do
        [ -f "$file" ] || exit 1
        name=${file##*/Rel}
        target=$(printf '%s\n' "$name" | awk -F_ '{printf "%d_%d_%d", $1, $2, $3}')
        if [ "$current" = "$previous" ]; then
            printf 'Applying %s to %s\n' "$file" "$database"
            runDB --database="$database" < "$file" || exit 1
            current=$(runDB --database="$database" -N -e "$query") || exit 1
            if [ "$current" != "$target" ]; then
                printf '%s did not reach %s (found %s)\n' "$database" "$target" "$current" >&2
                exit 1
            fi
        fi
        previous=$target
    done
    if [ "$current" != "$previous" ]; then
        printf 'Unsupported %s db_version: %s\n' "$kind" "$current" >&2
        exit 1
    fi
)

runDB()
{
    MYSQL_PWD="$DB_PASS" mariadb --host="$DB_HOST" --port="$DB_PORT" \
        --user="$DB_USER" -sN "$@"
}

version_table=$(runDB --database="$DB_NAME" -e "SHOW TABLES LIKE 'db_version'")
if [ -z "$version_table" ]; then
    echo "[*] Realm: No version table, initialising..."
    runDB --database="$DB_NAME" < "$db_root"/Realm/Setup/realmdLoadDB.sql
else
    echo "[*] Realm: Found version table, skipping initialisation..."
fi

updateDB Realm "$DB_NAME" 21_4_1

##
# Add a dummy realm if none already
##
realm_count=$(runDB --database="$DB_NAME" -e "SELECT COUNT(id) FROM realmlist")
if [ "$realm_count" -eq 0 ]; then
    runDB --database="$DB_NAME" < /share/mangos/database/Tools/updateRealm.sql > /dev/null
fi

echo "[*] Exec'ing /bin/realmd"
exec /bin/realmd -c "$REALMD_CONFIG_PATH"
