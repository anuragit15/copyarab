#!/usr/bin/env bash
#
# Run copybara via whichever runner is available, in priority order:
#   1. `copybara` on PATH
#   2. a built copybara_deploy.jar (set COPYBARA_JAR, or auto-detect bazel-bin)
#   3. a local Docker image named `copybara` (build once: docker build -t copybara .
#      inside a clone of https://github.com/google/copybara)
#
# Usage:
#   ./run-copybara.sh <config> <workflow> [SOURCE_REF] [-- extra copybara flags]
#   ./run-copybara.sh copy.bara.sky push_to_destination --init-history
#   ./run-copybara.sh copy.bara.sky a_to_b --ignore-noop
#
# Override the subcommand (default: migrate) with COPYBARA_SUBCOMMAND=validate.
#
set -euo pipefail

CONFIG="${1:-copy.bara.sky}"
WORKFLOW="${2:-default}"
shift "$(( $# >= 2 ? 2 : $# ))" || true

SUBCOMMAND="${COPYBARA_SUBCOMMAND:-migrate}"

# Remaining args = source ref and/or extra flags passed straight through.
EXTRA_ARGS=("$@")

if command -v copybara >/dev/null 2>&1; then
  echo ">> Using copybara on PATH"
  exec copybara "$SUBCOMMAND" "$CONFIG" "$WORKFLOW" "${EXTRA_ARGS[@]}"
fi

JAR="${COPYBARA_JAR:-bazel-bin/java/com/google/copybara/copybara_deploy.jar}"
if [ -f "$JAR" ]; then
  echo ">> Using jar: $JAR"
  exec java -jar "$JAR" "$SUBCOMMAND" "$CONFIG" "$WORKFLOW" "${EXTRA_ARGS[@]}"
fi

if command -v docker >/dev/null 2>&1 && docker image inspect copybara >/dev/null 2>&1; then
  echo ">> Using Docker image: copybara"
  exec docker run --rm \
    -v "$(pwd)":/usr/src/app \
    -v "${HOME}/.git-credentials":/root/.git-credentials:ro \
    -v "${HOME}/.gitconfig":/root/.gitconfig:ro \
    -e COPYBARA_SUBCOMMAND="$SUBCOMMAND" \
    -e COPYBARA_CONFIG="$CONFIG" \
    -e COPYBARA_WORKFLOW="$WORKFLOW" \
    -e COPYBARA_OPTIONS="${EXTRA_ARGS[*]}" \
    copybara
fi

cat >&2 <<'EOF'
ERROR: No copybara runner found. Install one of:
  - copybara on PATH, or
  - build the jar: bazel build //java/com/google/copybara:copybara_deploy.jar
  - build the Docker image: git clone https://github.com/google/copybara \
        && cd copybara && docker build --rm -t copybara .
EOF
exit 1
