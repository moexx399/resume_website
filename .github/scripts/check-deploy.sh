#!/usr/bin/env bash
# Run rebuild.sh the way the server does, from a clone, and check the result.
# It replaces a container named resume_website and uses port 80: CI only.
set -euo pipefail

fail() { echo "FAIL: $*" >&2; exit 1; }
container_id() { docker container inspect -f '{{.Id}}' resume_website; }

work=$(mktemp -d)
git branch -f deploy-test HEAD
git clone -q --branch deploy-test . "$work/server"
git clone -q --branch deploy-test . "$work/dev"
git -C "$work/dev" config user.name ci
git -C "$work/dev" config user.email ci@example.invalid

# Commit in the dev clone and publish it to the branch the server pulls.
publish() {
    git -C "$work/dev" commit -qam "$1"
    git -C "$work/dev" push -q origin deploy-test
}

echo "== first run, no container yet"
"$work/server/rebuild.sh"
first=$(container_id)

echo "== files in the image"
docker run --rm resume:latest find /usr/share/nginx/html -type f | sort | tee "$work/files"
if grep -vE '^/usr/share/nginx/html/(index\.html|assets/(css|js|images)/[A-Za-z0-9_.-]+\.(css|js|png))$' "$work/files"; then
    fail "unexpected file in the image"
fi

echo "== HTTP status"
curl -sS --retry 10 --retry-connrefused --retry-delay 1 -o /dev/null http://localhost/
check() {
    local got
    got=$(curl -sS --path-as-is -o /dev/null -w '%{http_code}' "http://localhost$2")
    echo "$got $2"
    [ "$got" = "$1" ] || fail "$2 returned $got, expected $1"
}
check 200 /
grep -oE '(src|href)="assets/[^"]+"' index.html | cut -d'"' -f2 | sort -u >"$work/assets"
while read -r path; do
    check 200 "/$path"
done <"$work/assets"
for path in /.git/HEAD /.git/config /.gitignore /.dockerignore /.github/workflows/ci.yml \
    /Dockerfile /nginx.conf /rebuild.sh /README.md /assets/scss/styles.scss /assets/.DS_Store /50x.html; do
    check 404 "$path"
done

echo "== headers"
for path in / /assets/js/main.js /assets/images/favicon.png /missing; do
    headers=$(curl -sS -o /dev/null -D - -H 'Accept-Encoding: gzip' "http://localhost$path" | tr -d '\r')
    printf '%s\n%s\n' "-- $path" "$headers"
    for name in Content-Security-Policy X-Content-Type-Options Referrer-Policy Permissions-Policy; do
        grep -qi "^$name: " <<<"$headers" || fail "$path has no $name"
    done
done
curl -sS --http1.0 -o /dev/null -D - -H 'Accept-Encoding: gzip' -H 'Via: 1.0 proxy' http://localhost/ |
    grep -qi '^content-encoding: gzip' || fail "no compression behind a proxy"

echo "== container settings"
settings=$(docker container inspect -f '{{.HostConfig.RestartPolicy.Name}} {{json .HostConfig.PortBindings}}' resume_website)
echo "$settings"
[[ $settings == 'unless-stopped {"80/tcp":[{"HostIp":"","HostPort":"80"}]}' ]] || fail "wrong settings"

echo "== second run, and the pull changes rebuild.sh itself"
sed -i '2i # A line that moves every later byte of this script.' "$work/dev/rebuild.sh"
sed -i 's/docker build --pull/echo "NEW SCRIPT RAN"; docker build --pull/' "$work/dev/rebuild.sh"
publish "change rebuild.sh"
"$work/server/rebuild.sh" | tee "$work/log"
grep -q '^NEW SCRIPT RAN' "$work/log" || fail "the pulled version of rebuild.sh was not used"
second=$(container_id)
[ "$first" != "$second" ] || fail "the container was not replaced"

echo "== a broken build leaves the site up"
echo 'RUN false' >>"$work/dev/Dockerfile"
publish "break the build"
if "$work/server/rebuild.sh"; then fail "rebuild.sh hid a failed build"; fi
[ "$(container_id)" = "$second" ] || fail "the container was replaced by a failed build"
check 200 /

echo "== a broken nginx config leaves the site up"
sed -i '$d' "$work/dev/Dockerfile"
echo 'nonsense;' >>"$work/dev/nginx.conf"
publish "break the nginx config"
if "$work/server/rebuild.sh"; then fail "rebuild.sh hid a broken config"; fi
[ "$(container_id)" = "$second" ] || fail "the container was replaced by a broken config"
check 200 /

echo "== a local edit stops the pull"
echo '<!-- local -->' >>"$work/server/index.html"
echo '<!-- upstream -->' >>"$work/dev/index.html"
publish "change index.html"
if "$work/server/rebuild.sh"; then fail "rebuild.sh hid a failed pull"; fi
[ "$(container_id)" = "$second" ] || fail "the container was replaced after a failed pull"

echo "All checks passed"
