#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h}"
destination="${1:-${project_dir}/dist}"
app_name="RightClickGuard.app"
app_dir="${destination}/${app_name}"
sdk_path="$(xcrun --sdk macosx --show-sdk-path)"

cd "${project_dir}"
export CLANG_MODULE_CACHE_PATH="${project_dir}/.build/module-cache"
export SDKROOT="${sdk_path}"
mkdir -p "${CLANG_MODULE_CACHE_PATH}"

swiftc \
    -sdk "${sdk_path}" \
    -module-cache-path "${CLANG_MODULE_CACHE_PATH}" \
    -target "$(uname -m)-apple-macosx13.0" \
    "${project_dir}/Sources/ClickGuardCore/RightClickDebouncer.swift" \
    "${project_dir}/Tests/SelfTest/main.swift" \
    -o "${project_dir}/.build/RightClickDebouncerSelfTest"
"${project_dir}/.build/RightClickDebouncerSelfTest"

if ! swift build -c release --cache-path "${project_dir}/.build/cache"; then
    swift build -c release --build-system native --cache-path "${project_dir}/.build/cache"
fi

mkdir -p "${app_dir}/Contents/MacOS"
cp "${project_dir}/.build/release/RightClickGuard" "${app_dir}/Contents/MacOS/RightClickGuard"
cp "${project_dir}/Info.plist" "${app_dir}/Contents/Info.plist"

codesign --force --sign - --timestamp=none "${app_dir}"
codesign --verify --deep --strict "${app_dir}"

echo "Application créée : ${app_dir}"
