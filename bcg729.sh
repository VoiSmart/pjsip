#!/bin/sh

set -e

function realpath { echo $(cd $(dirname "$1"); pwd)/$(basename "$1"); }
__FILE__=`realpath "$0"`
__DIR__=`dirname "${__FILE__}"`

BASEDIR_PATH="$1"
VERSION=${G729_VERSION:-"1.1.1"}
TARGET_URL="https://github.com/BelledonneCommunications/bcg729/archive/refs/tags/${VERSION}.zip"
TARGET_PATH="${BASEDIR_PATH}/src"
IOS_MIN=${IOS_MIN_SDK_VERSION:-"15.0"}

# download
function download() {
    "${__DIR__}/download.sh" "$1" "$2" #--no-cache
}

# build one platform: TYPE (ios|iossim) SYSROOT ARCHS
function build_type() {
    TYPE=$1
    SYSROOT=$2
    ARCHS=$3
    PREFIX="${BASEDIR_PATH}"
    BUILD_PATH="${BASEDIR_PATH}/build-${TYPE}"
    STAGE_PATH="${BASEDIR_PATH}/stage-${TYPE}"
    LOG="${PREFIX}/build-${TYPE}.log"

    rm -rf "${BUILD_PATH}" "${STAGE_PATH}"
    mkdir -p "${BUILD_PATH}"

    echo "Building for ${TYPE} (${ARCHS})..."

    cmake -S "${TARGET_PATH}" -B "${BUILD_PATH}" \
      -DCMAKE_INSTALL_PREFIX="${STAGE_PATH}" \
      -DCMAKE_SYSTEM_NAME=iOS \
      -DCMAKE_OSX_SYSROOT=${SYSROOT} \
      -DCMAKE_OSX_ARCHITECTURES="${ARCHS}" \
      -DCMAKE_OSX_DEPLOYMENT_TARGET=${IOS_MIN} \
      -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      -DENABLE_SHARED=NO > "${LOG}"

    cmake --build "${BUILD_PATH}" >> "${LOG}"
    cmake --install "${BUILD_PATH}" >> "${LOG}"

    mkdir -p "${PREFIX}/lib/${TYPE}" "${PREFIX}/include"
    cp "${STAGE_PATH}/lib/libbcg729.a" "${PREFIX}/lib/${TYPE}/libbcg729.a"
    cp -R "${STAGE_PATH}/include/"* "${PREFIX}/include/"

    rm -rf "${BUILD_PATH}" "${STAGE_PATH}"
}

download ${TARGET_URL} ${TARGET_PATH}
# remove the old universal library (device + simulator), it would shadow lib/<type>
rm -f "${BASEDIR_PATH}/lib/libbcg729.a"
build_type ios iphoneos "arm64"
build_type iossim iphonesimulator "arm64;x86_64"
