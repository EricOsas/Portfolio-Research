#!/bin/sh
# Clock standard test suite. Compiles the canonical blocks against a C++ mock of the MT5 API (NOT a MetaEditor compile).
set -e; cd "$(dirname "$0")"
python3 gen_truth.py && python3 build.py
for t in core_test adapter_test inference_test; do g++ -std=c++17 -O2 -w -o $t $t.cpp && ./$t; done
