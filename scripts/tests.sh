#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# 单独运行时先按当前配置构建, 由构建脚本传回本轮候选文件, 不测试旧产物.
if [ "$#" -eq 0 ]; then
    exec sh scripts/build.sh
fi
if [ "$#" -ne 3 ]; then
    printf '[ERROR] Usage: scripts/tests.sh\n' >&2
    exit 1
fi

if [ "$2" = y ]; then
    "$3" || { printf '[ERROR] Help white-box tests failed.\n' >&2; exit 1; }
    printf '[INFO] Help white-box tests passed.\n'
fi
sh tests/help_test.sh "$1" "$2"
printf '[INFO] CLI black-box tests passed.\n'
