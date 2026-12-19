#!/usr/bin/env bash
# Run the real provisioner against a disposable local RustFS.
set -euo pipefail
umask 077
tmp=$(mktemp -d)
export HOME=$tmp CREDENTIALS_DIRECTORY=$tmp
export RUSTFS_ACCESS_KEY RUSTFS_SECRET_KEY RUSTFS_ADDRESS SITES_ADDRESS
RUSTFS_ACCESS_KEY=$(openssl rand -hex 10)
RUSTFS_SECRET_KEY=$(openssl rand -hex 20)
RUSTFS_ADDRESS="127.0.0.1:$(shuf -i 20000-49999 -n 1)"
SITES_ADDRESS=$RUSTFS_ADDRESS
url=http://$RUSTFS_ADDRESS
mkdir "$tmp/data" "$tmp/public"
RUSTFS_VOLUMES=$tmp/data RUSTFS_CONSOLE_ENABLE=false rustfs >"$tmp/log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true; rm -rf "$tmp"' EXIT
for _ in {1..100}; do
    kill -0 "$pid"
    if curl -qfs --noproxy '*' "$url/health/ready" >/dev/null; then break; fi
    sleep .1
done
kill -0 "$pid"
curl -qfsS --noproxy '*' "$url/health/ready" >/dev/null

# Use a separate client for each assertion, including stale keys after rotation.
expect() {
    local wanted=$1 identity=$2 method=$3 path=$4 status
    shift 4
    local -a auth=()
    if [[ $identity != anonymous ]]; then
        if [[ $identity == root ]]; then
            identity=$RUSTFS_ACCESS_KEY
        else
            local RUSTFS_SECRET_KEY
            RUSTFS_SECRET_KEY=$(<"$tmp/$identity")
            export RUSTFS_SECRET_KEY
            identity=${identity%.old}
        fi
        auth=(--aws-sigv4 aws:amz:us-east-1:s3 --variable %RUSTFS_SECRET_KEY --expand-user "$identity:{{RUSTFS_SECRET_KEY}}")
    fi
    status=$(curl -qsS --noproxy '*' "${auth[@]}" -X "$method" -o "$tmp/reply" -w '%{http_code}' "$url/$path" "$@")
    if [[ $status != "$wanted" ]]; then
        echo "$identity $method $path returned $status, expected $wanted" >&2
        exit 1
    fi
}

provision() { "${PROVISION:?}" "$tmp/$1.json"; }
jq '.[0]' "$1" >"$tmp/full.json"
jq '.[1]' "$1" >"$tmp/reduced.json"
jq '.[2]' "$1" >"$tmp/empty.json"
for key in caddy-sites forgejo-pages forgejo-docs; do openssl rand -hex 20 >"$tmp/$key"; done
provision full >"$tmp/output" 2>&1
provision full >>"$tmp/output" 2>&1
for key in caddy-sites forgejo-pages forgejo-docs; do
    if grep -qF -f "$tmp/$key" "$tmp/output"; then echo "Leaked $key in output" >&2; exit 1; fi
done
expect 200 root PUT unrelated
expect 403 caddy-sites GET unrelated/
expect 403 caddy-sites PUT sites-pages/index.html -d x
expect 403 caddy-sites DELETE sites-pages/index.html
expect 403 forgejo-pages PUT another
expect 403 forgejo-pages DELETE sites-pages
expect 403 forgejo-pages GET sites-docs/
expect 403 forgejo-pages PUT sites-docs/index.html -d x
expect 200 forgejo-docs PUT sites-docs/index.html -d docs
expect 403 forgejo-pages GET sites-docs/index.html
expect 403 forgejo-pages DELETE sites-docs/index.html
expect 403 forgejo-docs GET sites-pages/
for bucket in sites-docs sites-other sites-pages; do expect 200 caddy-sites GET "$bucket/"; done

echo hello >"$tmp/public/index.html"
expect 200 forgejo-pages PUT sites-pages/old.html -d stale
RCLONE_CONFIG_SITE_TYPE=s3 RCLONE_CONFIG_SITE_PROVIDER=Other \
RCLONE_CONFIG_SITE_ACCESS_KEY_ID=forgejo-pages RCLONE_CONFIG_SITE_SECRET_ACCESS_KEY=$(<"$tmp/forgejo-pages") \
RCLONE_CONFIG_SITE_ENDPOINT=$url RCLONE_CONFIG_SITE_REGION=us-east-1 \
    rclone sync --config /dev/null "$tmp/public" site:sites-pages --s3-no-check-bucket
expect 200 caddy-sites GET sites-pages/index.html
cmp "$tmp/reply" "$tmp/public/index.html"
expect 404 caddy-sites GET sites-pages/old.html
expect 403 anonymous GET sites-pages/index.html

rotate() {
    mv "$tmp/forgejo-pages" "$tmp/forgejo-pages.old"
    openssl rand -hex 20 >"$tmp/forgejo-pages"
    provision full
    expect 403 forgejo-pages.old GET sites-pages/
    expect 200 forgejo-pages GET sites-pages/
}
rotate
provision reduced
expect 403 forgejo-pages GET sites-pages/
expect 403 caddy-sites GET sites-pages/
expect 200 forgejo-docs GET sites-docs/

# Re-adding a site must not revive the retired credential, whether reading
# the replacement fails locally or RustFS rejects the update.
mv "$tmp/forgejo-pages" "$tmp/forgejo-pages.old"
for replacement in "" x; do
    printf '%s' "$replacement" >"$tmp/forgejo-pages"
    if provision full 2>"$tmp/error"; then echo "Restored site with invalid key" >&2; exit 1; fi
    expect 403 forgejo-pages.old PUT sites-pages/retired.html -d stale
    expect 403 caddy-sites GET sites-pages/
    expect 200 forgejo-docs GET sites-docs/
done
mv "$tmp/forgejo-pages.old" "$tmp/forgejo-pages"

(unset CREDENTIALS_DIRECTORY; provision empty; provision empty)
expect 403 forgejo-docs GET sites-docs/
expect 403 caddy-sites GET sites-docs/
expect 200 root GET sites-pages/index.html
rotate

# Reject an existing bucket policy, even one that grants no public access.
expect 204 root PUT 'sites-pages?policy=' --json \
    '{"Version":"2012-10-17","Statement":[{"Effect":"Deny","Principal":"*","Action":"s3:PutObject","Resource":"arn:aws:s3:::sites-pages/*"}]}'
if provision full 2>"$tmp/error"; then exit 1; fi
grep -q 'Review existing bucket policy on sites-pages' "$tmp/error"
expect 204 root DELETE 'sites-pages?policy='

# A scoped key with our owner marker but the wrong parent must be left
# alone. Check both its original credential and access outside the proposed scope.
openssl rand -hex 20 >"$tmp/forgejo-collision.old"
openssl rand -hex 20 >"$tmp/forgejo-collision"
jq --rawfile secret "$tmp/forgejo-collision.old" '{
    accessKey:"forgejo-collision", secretKey:($secret | rtrimstr("\n")), name:.owner,
    targetUser:.keys["caddy-sites"].parent, policy:.keys["caddy-sites"].scope
}' "$tmp/full.json" | expect 200 root PUT rustfs/admin/v3/add-service-account --json @-
jq '.keys["forgejo-collision"] = .keys["forgejo-pages"]' "$tmp/full.json" >"$tmp/conflict.json"
expect 200 forgejo-collision.old GET sites-docs/
if provision conflict 2>"$tmp/error"; then echo "Adopted another parent's key" >&2; exit 1; fi
expect 200 forgejo-collision.old GET sites-docs/
expect 403 forgejo-collision GET sites-pages/
grep -q 'refusing to replace service account forgejo-collision' "$tmp/error"

expect 200 root PUT rustfs/admin/v3/add-service-account --json \
    '{"accessKey":"unmanaged","secretKey":"dummy-unmanaged-secret","targetUser":"sites-forgejo"}'
if provision full 2>"$tmp/error"; then exit 1; fi
grep -q 'unrestricted service account' "$tmp/error"
echo "RustFS site permissions, sync, rotation, removal and ownership checks passed"
