#!/bin/bash
exec 9>/var/lock/quota_report.lock
flock -n 9 || exit 0

OUTPUT_FILE="/etc/openpanel/openpanel/quota_report.json"
TMP_FILE="${OUTPUT_FILE}.tmp"
FILTER_USER="${1-}"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# AWK: reads /etc/passwd + repquota output, builds full JSON
repquota -u / 2>/dev/null | awk -v ts="$TIMESTAMP" -v filter="$FILTER_USER" '
BEGIN {
    # Load UID map from /etc/passwd in one pass
    while ((getline line < "/etc/passwd") > 0) {
        n = split(line, f, ":")
        if (f[3]+0 >= 1000) uid_map[f[1]] = f[3]
    }
    close("/etc/passwd")
    printf "{\n  \"timestamp\": \"%s\",\n  \"users\": [\n", ts
    first = 1
}
/^[^#]/ && $2 == "--" {
    user = $1
    if (!(user in uid_map)) next
    uid = uid_map[user]
    if (filter != "" && user != filter) next

    # NF tells us total fields — inodes are always the last 3
    inodes_used = $(NF-2)
    inodes_soft = $(NF-1)
    inodes_hard = $NF

    # disk fields are always 3,4,5
    disk_used = $3
    disk_soft = $4
    disk_hard = $5

    if (!first) printf ",\n"
    first = 0
    printf "    {\"username\":\"%s\",\"uid\":%s,\"home_path\":\"/home/%s/\",\"disk_used\":%s,\"disk_soft\":%s,\"disk_hard\":%s,\"inodes_used\":%s,\"inodes_soft\":%s,\"inodes_hard\":%s}",
        user, uid, user, disk_used, disk_soft, disk_hard, inodes_used, inodes_soft, inodes_hard
}
END {
    printf "\n  ]\n}\n"
}
' > "$TMP_FILE"

mv -f "$TMP_FILE" "$OUTPUT_FILE"

if [[ -n "$FILTER_USER" ]]; then
    awk -v u="$FILTER_USER" '
        /"username"/ && index($0, "\"" u "\"") {
            # Print from this line until closing brace
            found=1
        }
        found { print }
        found && /}/ { exit }
    ' "$OUTPUT_FILE"
else
    cat "$OUTPUT_FILE"
fi
