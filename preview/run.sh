#!/bin/sh
# 맥에서 확인을 돌리고 docs/의 그림을 다시 만든다. Xcode 명령줄 도구가 필요하다.
set -e
cd "$(dirname "$0")/.."
mkdir -p build docs
swiftc -o build/preview Shared/*.swift preview/main.swift preview/checks.swift
python3 preview/fake.py build/preview Shared/Fonts docs
