#!/bin/sh
# Tests the Troubleshooter's rules, its privacy filter and the message for a
# chatbot. Needs only a Swift compiler, not a Mac.
set -e
cd "$(dirname "$0")/../.."
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
swiftc -swift-version 5 -o "$OUT/tests" \
  LiveContainerSwiftUI/Kestrel/Fix/KProblem.swift \
  LiveContainerSwiftUI/Kestrel/Fix/KProblemGuide.swift \
  LiveContainerSwiftUI/Kestrel/Fix/KRedactor.swift \
  LiveContainerSwiftUI/Kestrel/Fix/KChatbotMessage.swift \
  Scripts/troubleshooter/main.swift
"$OUT/tests"
