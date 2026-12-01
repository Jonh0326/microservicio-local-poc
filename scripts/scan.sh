#!/usr/bin/env bash
set -euo pipefail
mkdir -p reports/policies
[[ -n "${SNYK_TOKEN:-}" ]] || { echo 'Missing SNYK_TOKEN'; exit 2; }
[[ -f .snyk ]] || { echo 'Missing root .snyk'; exit 2; }
empty_container="$RUNNER_TEMP/container-empty.snyk"
printf 'version: v1.25.0\nignore: {}\npatch: {}\n' > "$empty_container"
cp .snyk reports/policies/local.snyk
cp "$empty_container" reports/policies/container-empty.snyk
export IMAGE_ID=$(docker image inspect "poc-app:$GITHUB_SHA" --format '{{.Id}}')
export CLI_VERSION=$(snyk --version)
python3 - <<'META'
import os,json,hashlib,pathlib
p=pathlib.Path('reports')
keys=['GITHUB_REPOSITORY','GITHUB_SHA','GITHUB_RUN_ID','GITHUB_RUN_ATTEMPT','IMAGE_ID','CLI_VERSION']
meta={k:os.environ.get(k) for k in keys}
meta['policy_sha256']={x.name:hashlib.sha256(x.read_bytes()).hexdigest() for x in (p/'policies').glob('*.snyk')}
(p/'metadata.json').write_text(json.dumps(meta,indent=2)+'\n')
META
org=()
[[ -z "${SNYK_ORG:-}" ]] || org=("--org=$SNYK_ORG")
failed=0
scan() {
  local name=$1 rc=0; shift
  echo "::group::$name"
  if snyk "$@" "${org[@]}" --json-file-output="$PWD/reports/$name.json"; then rc=0; else rc=$?; fi
  echo "$rc" > "reports/$name.exit"
  echo "Exit code: $rc"
  echo '::endgroup::'
  if [[ "$rc" != 0 && "$rc" != 1 ]] || [[ ! -s "reports/$name.json" ]]; then failed=1; fi
}
scan sca-baseline test --file=pom.xml --ignore-policy
scan sca-local test --file=pom.xml
# Empty explicit policy is a comparison, NOT guaranteed unfiltered coverage.
scan container-baseline container test "poc-app:$GITHUB_SHA" --file=Dockerfile --policy-path="$empty_container"
scan container-local container test "poc-app:$GITHUB_SHA" --file=Dockerfile --policy-path="$PWD/.snyk"
exit "$failed"
