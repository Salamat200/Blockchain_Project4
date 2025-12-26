#!/bin/bash

echo "=================================================="
echo "   CSCE-5575 Project 4 Testing Report Generator"
echo "=================================================="
echo ""
echo "Generated: $(date)"
echo ""

# Create report directory
REPORT_DIR="project4_report_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$REPORT_DIR"

echo "📁 Report will be saved in: $REPORT_DIR"
echo ""

# Function to run test and save output
capture_output() {
    local test_name=$1
    local command=$2
    echo "Running: $test_name..."
    echo "Command: $command" > "$REPORT_DIR/$test_name.txt"
    echo "==========================================" >> "$REPORT_DIR/$test_name.txt"
    eval "$command" >> "$REPORT_DIR/$test_name.txt" 2>&1
    echo "✅ Saved to: $REPORT_DIR/$test_name.txt"
    echo ""
}

# 1. Compile and get basic info
capture_output "1_compilation" "forge build"

# 2. Basic test output
capture_output "2_basic_tests" "forge test"

# 3. Detailed test output
capture_output "3_detailed_tests" "forge test -vv"

# 4. Very detailed output
capture_output "4_very_detailed" "forge test -vvv"

# 5. Fuzz tests only
capture_output "5_fuzz_tests" "forge test --match-test testFuzz -vv"

# 6. Gas report
capture_output "6_gas_report" "forge test --gas-report"

# 7. List all tests
capture_output "7_test_list" "forge test --list"

# 8. Specific bug tests
capture_output "8_bug_mint_access" "forge test --match-test test_Mint_AccessControlBug -vvvv"
capture_output "9_bug_division_zero" "forge test --match-test test_CalculateTax_DivisionByZeroBug -vvvv"
capture_output "10_bug_underflow" "forge test --match-test test_TransferWithTax_UnderflowBug -vvvv"
capture_output "11_bug_array_bounds" "forge test --match-test test_GetUserBalanceAt_OutOfBoundsBug -vvvv"
capture_output "12_bug_decrease_balance" "forge test --match-test test_DecreaseBalance_UnderflowBug -vvvv"

# 9. Create summary file
echo "Creating summary report..."
cat > "$REPORT_DIR/SUMMARY.md" << SUMMARY
# CSCE-5575 Project 4: Smart Contract Testing Report
## Generated: $(date)

## Project Overview
- **Project**: CSCE-5575-Project-4-Template
- **Instructor**: Beddhu Murali
- **Objective**: Perform unit testing and fuzz testing on Counter.sol ERC-20 contract
- **Testing Framework**: Foundry

## Test Results Summary
\`\`\`
$(forge test 2>&1 | grep -A5 "Suite result:" || echo "No test results found")
\`\`\`

## Bugs Identified
1. **Missing Access Control in mint()** - Anyone can mint tokens (CRITICAL)
2. **Division by Zero in calculateTax()** - When taxRate = 0 (HIGH)
3. **Integer Underflow in transferWithTax()** - Potential arithmetic underflow (HIGH)
4. **Array Out of Bounds in getUserBalanceAt()** - No bounds checking (MEDIUM)
5. **Integer Underflow in decreaseBalance()** - Burning more than balance (HIGH)

## Files Generated
$(ls -la "$REPORT_DIR"/*.txt | awk '{print "- " $9}')

## How to View Results
All test outputs are saved as text files. Key files:
- \`3_detailed_tests.txt\`: Complete test results with verbosity
- \`5_fuzz_tests.txt\`: Fuzz testing results
- \`6_gas_report.txt\`: Gas usage analysis
- Bug-specific files (8-12): Individual bug demonstrations

## Screenshots for PDF Report
Take screenshots of:
1. \`forge test -vv\` output showing failing tests
2. \`forge test --match-test testFuzz -vv\` showing fuzz test results
3. Individual bug test outputs

SUMMARY

echo ""
echo "=================================================="
echo "✅ REPORT GENERATION COMPLETE!"
echo "=================================================="
echo ""
echo "📋 Summary saved to: $REPORT_DIR/SUMMARY.md"
echo ""
echo "📄 Files generated:"
ls -la "$REPORT_DIR"/*.txt | awk '{print "  " $9}'
echo ""
echo "📸 For your PDF report, take screenshots of:"
echo "   1. forge test -vv output"
echo "   2. forge test --match-test testFuzz -vv"
echo "   3. Individual bug test outputs"
echo ""
echo "📝 Copy the SUMMARY.md content into your PDF report"
echo "=================================================="
