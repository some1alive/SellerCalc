#!/bin/sh
# Compiles the fee and receipt logic with the checks in main.swift and runs them on the Mac.
set -e
cd "$(dirname "$0")/.."
out="$(mktemp -d)/checks"
xcrun swiftc -o "$out" SellerCalc/Fees/FeeModels.swift SellerCalc/Fees/CategoryCatalog.swift \
  SellerCalc/Fees/FeeCalculator.swift SellerCalc/Shared/Formatting.swift \
  SellerCalc/Expenses/ExpenseCategory.swift SellerCalc/Expenses/ReceiptParser.swift Tests/main.swift
"$out"
