#!/bin/sh
# Offline integration test of launcher environment/argument handling. Makes no provider calls.
set -eu
launcher_source=$1
launcher_step=$2
launcher_tmp=$(mktemp -d "${TMPDIR:-/tmp}/sdde-e2e-launcher.XXXXXX")
launcher_tmp=$(CDPATH= cd -- "$launcher_tmp" && pwd -P)
trap 'rm -rf -- "$launcher_tmp"' EXIT HUP INT TERM
mkdir -p "$launcher_tmp/project/scripts" "$launcher_tmp/bin" "$launcher_tmp/outside"
cp "$launcher_source" "$launcher_tmp/project/scripts/$launcher_step.sh"
cat > "$launcher_tmp/bin/zig" <<'PROBE'
#!/bin/sh
set -eu
[ "$1" = build ] && [ "$2" = "$LAUNCHER_EXPECT_STEP" ] && [ "$3" = -- ]
shift 3
if [ "$#" -eq 0 ]; then
    exit 2
fi
if [ "$1" = --help ]; then
    [ "${LAUNCHER_ENV_LOADED:-no}" = no ]
else
    [ "$1" = --case ] && [ "$#" -eq 2 ]
    [ "$TEST_AWS_BEARER_TOKEN_BEDROCK" = "$LAUNCHER_EXPECT_TOKEN" ]
    [ "$PWD" = "$LAUNCHER_EXPECT_ROOT" ]
    [ "$2" = "$LAUNCHER_EXPECT_CASE" ]
fi
exit "${LAUNCHER_EXIT:-0}"
PROBE
chmod +x "$launcher_tmp/bin/zig"
export PATH="$launcher_tmp/bin:$PATH"
export LAUNCHER_EXPECT_STEP="$launcher_step"
export LAUNCHER_EXPECT_ROOT="$launcher_tmp/project"
export LAUNCHER_EXPECT_CASE=another/workflow.case.json
export LAUNCHER_EXPECT_TOKEN=from-local-file
export TEST_AWS_BEARER_TOKEN_BEDROCK=from-caller
cat > "$launcher_tmp/project/.env.e2e" <<'ENV'
export TEST_AWS_BEARER_TOKEN_BEDROCK=from-local-file
export LAUNCHER_ENV_LOADED=yes
ENV
cd "$launcher_tmp/outside"
if sh "$launcher_tmp/project/scripts/$launcher_step.sh"; then
    exit 1
else
    [ "$?" -eq 2 ]
fi
sh "$launcher_tmp/project/scripts/$launcher_step.sh" --help
sh "$launcher_tmp/project/scripts/$launcher_step.sh" --case another/workflow.case.json
export LAUNCHER_EXIT=7
if sh "$launcher_tmp/project/scripts/$launcher_step.sh" --case another/workflow.case.json; then
    exit 1
else
    [ "$?" -eq 7 ]
fi
unset LAUNCHER_EXIT
mv "$launcher_tmp/project/.env.e2e" "$launcher_tmp/local-env-saved"
export TEST_AWS_BEARER_TOKEN_BEDROCK=from-caller
export LAUNCHER_EXPECT_TOKEN=from-caller
sh "$launcher_tmp/project/scripts/$launcher_step.sh" --case another/workflow.case.json
