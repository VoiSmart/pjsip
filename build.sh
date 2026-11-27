#!/bin/sh

set -e

# environment variables
export OPENSSL_VERSION="3.5.5" # specify the openssl version to use
export PJSIP_VERSION="2.16"
export OPUS_VERSION="1.6.1"
export G729_VERSION="1.1.1"
export MACOS_MIN_SDK_VERSION="10.12"
export IOS_MIN_SDK_VERSION="15.0"

# see http://stackoverflow.com/a/3915420/318790
function realpath { echo $(cd $(dirname "$1"); pwd)/$(basename "$1"); }
__FILE__=`realpath "$0"`
__DIR__=`dirname "${__FILE__}"`

BUILD_DIR="${__DIR__}/build"
if [ ! -d ${BUILD_DIR} ]; then
    mkdir ${BUILD_DIR}
fi

# download
function download() {
    "${__DIR__}/download.sh" "$1" "$2" #--no-cache
}

# openssl
OPENSSL_DIR="${BUILD_DIR}/openssl"
OPENSSL_ENABLED=
function openssl() {
    if [ ! -f "${OPENSSL_DIR}/lib/ios/libssl.a" ] || [ ! -f "${OPENSSL_DIR}/lib/iossim/libssl.a" ]; then
        if [ ! -d "${OPENSSL_DIR}" ]; then
            mkdir -p "${OPENSSL_DIR}"
        fi
        "${__DIR__}/openssl/openssl.sh" "--version=${OPENSSL_VERSION}" "--reporoot=${OPENSSL_DIR}" "--macos-min-sdk=${MACOS_MIN_SDK_VERSION}" "--ios-min-sdk=${IOS_MIN_SDK_VERSION}"
    else
        echo "Using OpenSSL..."
    fi

    OPENSSL_ENABLED=1
}

# bcg729
G729_DIR="${BUILD_DIR}/bcg729"
G729_ENABLED=
function bcg729() {
    if [ ! -f "${G729_DIR}/lib/ios/libbcg729.a" ] || [ ! -f "${G729_DIR}/lib/iossim/libbcg729.a" ] || [ ! -d "${G729_DIR}/include/bcg729/" ]; then
        "${__DIR__}/bcg729.sh" "${G729_DIR}"
    else
        echo "Using BCG729..."
    fi

    G729_ENABLED=1
}

# opus
OPUS_DIR="${BUILD_DIR}/opus"
OPUS_ENABLED=
function opus() {
    if [ ! -f "${OPUS_DIR}/dependencies/lib/ios/libopus.a" ] || [ ! -f "${OPUS_DIR}/dependencies/lib/iossim/libopus.a" ] || [ ! -d "${OPUS_DIR}/dependencies/include/opus/" ]; then
        "${__DIR__}/opus.sh" "${OPUS_DIR}"
    else
        echo "Using OPUS..."
    fi

    OPUS_ENABLED=1
}

PJSIP_DIR="${BUILD_DIR}/pjproject"
function pjsip() {
    ARGS=
    if [[ OPENSSL_ENABLED ]]; then
        ARGS+=("--with-openssl" "${OPENSSL_DIR}")
    fi
    if [[ OPUS_ENABLED ]]; then
        ARGS+=("--with-opus" "${OPUS_DIR}/dependencies")
    fi
    if [[ G729_ENABLED ]]; then
        ARGS+=("--with-g729" "${G729_DIR}")
    fi
    echo "${ARGS[@]}"

    "${__DIR__}/pjsip.sh" "${PJSIP_DIR}" "${ARGS[@]}"
}

# xcframeworks: one device (ios) + one simulator (iossim) slice for each library
XCFRAMEWORKS_DIR="${BUILD_DIR}/xcframeworks"
function make_xcframework() {
    NAME=$1
    LIB_DIR=$2
    LIB=$3
    OUTPUT="${XCFRAMEWORKS_DIR}/${NAME}.xcframework"

    echo "Creating ${NAME}.xcframework..."
    rm -rf "${OUTPUT}"
    xcodebuild -create-xcframework \
        -library "${LIB_DIR}/ios/${LIB}" \
        -library "${LIB_DIR}/iossim/${LIB}" \
        -output "${OUTPUT}"
}

function xcframeworks() {
    mkdir -p "${XCFRAMEWORKS_DIR}"
    make_xcframework "libssl" "${OPENSSL_DIR}/lib" "libssl.a"
    make_xcframework "libcrypto" "${OPENSSL_DIR}/lib" "libcrypto.a"
    make_xcframework "libopus" "${OPUS_DIR}/dependencies/lib" "libopus.a"
    make_xcframework "libbcg729" "${G729_DIR}/lib" "libbcg729.a"
    make_xcframework "pjproject" "${PJSIP_DIR}/lib" "libpjproject.a"
}

openssl
opus
bcg729
pjsip
xcframeworks
