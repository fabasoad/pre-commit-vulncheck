#!/usr/bin/env sh

_fetch_latest_version() {
  curl -s "https://api.github.com/repos/${_UPSTREAM_FULL_REPO_NAME}/releases/latest" \
    | grep '"tag_name":' \
    | sed -E 's/.*"([^"]+)".*/\1/' \
    | sed 's/v//'
}

download_vulncheck() {
  version="${1}"
  os="$(uname -s)"
  arch="$(uname -m)"
  ext=$([ "${os}" = "Linux" ] && echo "tar.gz" || echo "zip")
  if [ "${os}" = "Darwin" ]; then
    os="macOS"
    arch="${arch}"
  else
    os=$([ "${os}" = "Linux" ] && echo "linux" || echo "windows")
    arch=$([ "${arch}" = "aarch64" ] && echo "arm64" || echo "amd64")
  fi
  filename="vulncheck_${version}_${os}_${arch}"
  url="https://github.com/${_UPSTREAM_FULL_REPO_NAME}/releases/download/v${version}/${filename}.${ext}"
  output_filename="vulncheck.${ext}"
  curl -qsL "${url}" -o "${CONFIG_CACHE_APP_BIN_DIR}/${output_filename}"
  if [ "${ext}" = "zip" ]; then
    unzip -qq "${CONFIG_CACHE_APP_BIN_DIR}/${output_filename}" -d "${CONFIG_CACHE_APP_BIN_DIR}"
    mv "${CONFIG_CACHE_APP_BIN_DIR}/${filename}/bin/vulncheck" "${CONFIG_CACHE_APP_BIN_DIR}"
    rm -rf "${CONFIG_CACHE_APP_BIN_DIR}/${filename}"
  else
    tar -xzf "${CONFIG_CACHE_APP_BIN_DIR}/${output_filename}" -C "${CONFIG_CACHE_APP_BIN_DIR}" --strip-components 2
  fi
  rm -f "${CONFIG_CACHE_APP_BIN_DIR}/${output_filename}"
}

install() {
  fabasoad_log "debug" "Verifying Vulncheck installation"
  if command -v vulncheck &> /dev/null; then
    vulncheck_path="$(which vulncheck)"
    fabasoad_log "debug" "Vulncheck is found at ${vulncheck_path}. Installation skipped"
  else
    if [ -f "${CONFIG_CACHE_APP_BIN_DIR}" ]; then
      err_msg="${CONFIG_CACHE_APP_BIN_DIR} existing file prevents from creating"
      err_msg="${err_msg} a cache directory with the same name. Please either"
      err_msg="${err_msg} remove this file or install vulncheck globally manually."
      fabasoad_log "error" "${err_msg}"
      exit 1
    fi
    version="${PRE_COMMIT_VULNCHECK_VULNCHECK_VERSION}"
    if [ "${version}" = "latest" ]; then
      version="$(_fetch_latest_version)"
    fi
    if [ -z "${version}" ]; then
      fabasoad_log "error" "Failed to fetch the latest Vulncheck version."
      exit 1
    fi
    # Cache file name is keyed by version, so that a binary cached for one
    # Vulncheck version is never reused when another version is requested
    vulncheck_path="${CONFIG_CACHE_APP_BIN_DIR}/vulncheck-${version}"
    mkdir -p "${CONFIG_CACHE_APP_BIN_DIR}"
    if [ -f "${vulncheck_path}" ]; then
      fabasoad_log "debug" "Vulncheck is found at ${vulncheck_path}. Installation skipped"
    else
      fabasoad_log "debug" "Vulncheck is not found. Downloading ${version} version..."
      # The release archive contains the binary as "vulncheck", so remove
      # any stale copy first and rename the extracted binary to the
      # version-keyed cache path afterwards
      rm -f "${CONFIG_CACHE_APP_BIN_DIR}/vulncheck"
      download_vulncheck "${version}"
      if [ ! -f "${CONFIG_CACHE_APP_BIN_DIR}/vulncheck" ]; then
        fabasoad_log "error" "Failed to download Vulncheck ${version} version."
        exit 1
      fi
      mv "${CONFIG_CACHE_APP_BIN_DIR}/vulncheck" "${vulncheck_path}"
      fabasoad_log "debug" "Downloading completed"
    fi
  fi
  echo "${vulncheck_path}"
}
