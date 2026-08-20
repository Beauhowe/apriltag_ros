#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="$(dirname -- "${SCRIPT_DIR}")"

clone_dependency() {
    local name="$1"
    local repository="$2"
    local version="$3"
    local target="${SOURCE_DIR}/${name}"

    if [[ -e "${target}" ]]; then
        if git -C "${target}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
            echo "[SKIP] ${name} already exists at ${target}"
            return
        fi

        echo "[ERROR] ${target} exists but is not a Git repository" >&2
        exit 1
    fi

    echo "[CLONE] ${name} ${version}"
    git clone --depth 1 --branch "${version}" "${repository}" "${target}"
}

command -v git >/dev/null 2>&1 || {
    echo "[ERROR] git is required" >&2
    exit 1
}

clone_dependency \
    "apriltag" \
    "https://github.com/AprilRobotics/apriltag.git" \
    "v3.4.5"

clone_dependency \
    "apriltag_msgs" \
    "https://github.com/christianrauch/apriltag_msgs.git" \
    "2.0.2"

clone_dependency \
    "image_pipeline" \
    "https://github.com/ros-perception/image_pipeline.git" \
    "humble"

echo "[DONE] Dependencies are available in ${SOURCE_DIR}"
