#!/usr/bin/env bash
set -euo pipefail
root=$(mktemp -d)
cd "$root"
package=melkeydev-npm-build-demo-804155d3
fetch_tool() {
  local tool=$1 digest=$2 url=$3
  mkdir "$tool"
  curl -fsSL --retry 3 "$url" -o "$tool.tgz"
  echo "$digest  $tool.tgz" | sha256sum -c -
  tar -xzf "$tool.tgz" -C "$tool"
  find "$root/$tool" -type f -name "$tool" -executable -print -quit > "$tool.path"
  test -s "$tool.path"
  "$(cat "$tool.path")" --version
}
fetch_tool pnpm a53b536f534d100d1b1d7e7409495910bd52b2014a73156ae1dd463db8b61eaf https://github.com/pnpm/pnpm/releases/download/v12.29.0/pnpm-linux-x64.tar.gz
fetch_tool aube b80a5bffd0a53805705832b274745b07c5d073a981f29d0c0f3118166afc559e https://github.com/aubepkg/aube/releases/download/v2.11.3/aube-v2.11.3-x86_64-unknown-linux-gnu.tar.gz
status=$(curl -sS -o record.json -H 'Accept: application/json' -w '%{http_code}' "https://registry.npmjs.org/$package")
if [[ "$status" == 404 ]]; then
  echo 'Name available. No published version to test.'
  exit 0
fi
test "$status" = 200
jq -r '.versions|keys' record.json
versions=$(jq -r '.versions|keys[]|select(.=="1.0.0" or .=="1.0.1")' record.json)
for version in $versions; do
  jq --arg v "$version" '.versions[$v]|{name,version,trusted:(._npmUser.trustedPublisher.id!=null),approved:(._npmUser.approver!=null),provenance:.dist.attestations.provenance.predicateType}' record.json
  for tool in pnpm aube; do
    (
      binary=$(cat "$tool.path")
      folder="$root/$tool-$version"
      mkdir -p "$folder/home"
      cd "$folder"
      export HOME="$folder/home"
      export XDG_CONFIG_HOME="$HOME/.config" XDG_CACHE_HOME="$HOME/.cache"
      printf '{"private":true,"dependencies":{"%s":"%s"}}\n' "$package" "$version" > package.json
      printf 'trustPolicy: no-downgrade\nminimumReleaseAge: 0\n' > pnpm-workspace.yaml
      "$binary" install --ignore-scripts --no-frozen-lockfile
      "$binary" install --ignore-scripts --frozen-lockfile
      test "$(jq -r .version "node_modules/$package/package.json")" = "$version"
      echo "$tool installed and rechecked $package@$version"
    )
  done
done
