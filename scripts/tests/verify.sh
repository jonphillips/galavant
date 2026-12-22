#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
git init -q
git config user.name Fixture
git config user.email fixture@example.com
mkdir -p scripts Galavant GalavantMCP GalavantLibrary/Sources GalavantUITests
cp "$root/scripts/verify" "$root/scripts/app-tests" "$root/scripts/ensure-config" scripts/
echo base > base
git add .
git commit -qm base
git update-ref refs/remotes/origin/main HEAD
check() {
  actual="$(scripts/verify "$@")"
  if [[ "$actual" != "$expected" ]]; then
    printf 'expected:\n%s\nactual:\n%s\n' "$expected" "$actual" >&2
    exit 1
  fi
}
expected='scripts/check-drift.sh'
echo docs > notes.md
check --list
rm notes.md
echo mcp > GalavantMCP/file.swift
check --list
rm GalavantMCP/file.swift
echo app > Galavant/App.swift
expected=$'scripts/check-drift.sh\nscripts/app-tests'
check --list
rm Galavant/App.swift
echo library > GalavantLibrary/Sources/file.swift
check --list
rm GalavantLibrary/Sources/file.swift
echo test > GalavantUITests/PoolMapUITests.swift
git add GalavantUITests/PoolMapUITests.swift
echo test > GalavantUITests/PoolFlowUITests.swift
expected=$'scripts/check-drift.sh\nscripts/app-tests PoolFlowUITests PoolMapUITests'
check --list
echo helper > GalavantUITests/GalavantUITestCase.swift
expected=$'scripts/check-drift.sh\nscripts/app-tests --all'
check --list
rm GalavantUITests/GalavantUITestCase.swift
echo helper > GalavantUITests/Helpers.swift
check --list
rm GalavantUITests/Helpers.swift
echo project > project.yml
expected=$'scripts/check-drift.sh\nscripts/app-tests --all'
check --list
check --full --list
rm project.yml
git reset -q
rm GalavantUITests/PoolMapUITests.swift GalavantUITests/PoolFlowUITests.swift
expected='scripts/check-drift.sh'
check --list
expected=$'scripts/check-drift.sh\nscripts/app-tests --all'
check --full --list
mkdir bin
cat > bin/xcodebuild <<'STUB'
#!/usr/bin/env bash
touch xcodebuild-started
STUB
chmod +x bin/xcodebuild
export PATH="$fixture/bin:$PATH"
if scripts/app-tests NoSuchTests > error.log 2>&1; then
  echo 'app-tests accepted an unknown class' >&2; exit 1
fi
grep -q NoSuchTests error.log
[[ ! -e xcodebuild-started ]]
echo app > Galavant/App.swift
git add Galavant/App.swift
git commit -qm app
git mv Galavant/App.swift App.swift
expected=$'scripts/check-drift.sh\nscripts/app-tests'
check --list HEAD
git reset -q --hard HEAD
rm -f App.swift
echo test > GalavantUITests/PoolMapUITests.swift
git add GalavantUITests/PoolMapUITests.swift
git commit -qm ui
git rm -q GalavantUITests/PoolMapUITests.swift
check --list HEAD
if scripts/verify --list definitely-not-a-ref > /dev/null 2>&1; then
  echo 'verify accepted an invalid base' >&2; exit 1
fi
mkdir Config
printf 'example\n' > Config/Secrets.xcconfig.example
scripts/ensure-config
cmp Config/Secrets.xcconfig.example Config/Secrets.xcconfig
printf 'existing\n' > Config/Secrets.xcconfig
scripts/ensure-config
[[ "$(cat Config/Secrets.xcconfig)" == existing ]]
echo 'verify fixtures passed'
