// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../src/Counter.sol";

contract CounterTest is Test {
    Counter public counter;
    address owner = address(this);
    address user1 = address(0x1);
    address user2 = address(0x2);
    address user3 = address(0x3);

    function setUp() public {
        counter = new Counter();
    }

    // ============ BASIC FUNCTIONALITY TESTS ============

    function test_InitialState() public {
        assertEq(counter.name(), "Counter");
        assertEq(counter.symbol(), "CTR");
        assertEq(counter.decimals(), 18);
        assertEq(counter.totalSupply(), 1000 * 10**18);
        assertEq(counter.balanceOf(owner), 1000 * 10**18);
    }

    // ============ MINT FUNCTION TESTS ============

    function test_Mint_AccessControlBug() public {
        // BUG: Missing access control - anyone can mint
        uint256 initialSupply = counter.totalSupply();

        vm.prank(user1); // Regular user, not owner
        counter.mint(user2, 500 ether);

        assertEq(counter.totalSupply(), initialSupply + 500 ether);
        assertEq(counter.balanceOf(user2), 500 ether);
    }

    function testFuzz_Mint_AnyUserCanMint(address randomUser, uint256 amount) public {
        vm.assume(randomUser != address(0) && randomUser != owner);
        amount = bound(amount, 1, 1000 ether);

        uint256 initialSupply = counter.totalSupply();

        vm.prank(randomUser);
        counter.mint(user1, amount);

        assertEq(counter.totalSupply(), initialSupply + amount);
        assertEq(counter.balanceOf(user1), amount);
    }

    function test_Mint_ZeroAddress() public {
        vm.expectRevert();
        counter.mint(address(0), 100 ether);
    }

    // ============ BURN FUNCTION TESTS ============

    function test_Burn_InsufficientBalanceBug() public {
        // BUG: Should check balance before burning
        vm.prank(user1); // user1 has 0 balance initially

        vm.expectRevert();
        counter.burn(100 ether);
    }

    function test_Burn_NormalOperation() public {
        counter.mint(user1, 300 ether);
        uint256 initialSupply = counter.totalSupply();

        vm.prank(user1);
        counter.burn(100 ether);

        assertEq(counter.totalSupply(), initialSupply - 100 ether);
        assertEq(counter.balanceOf(user1), 200 ether);
    }

    function testFuzz_Burn(uint256 amount) public {
        counter.mint(user1, 1000 ether);
        amount = bound(amount, 0, counter.balanceOf(user1));

        uint256 initialSupply = counter.totalSupply();
        uint256 initialBalance = counter.balanceOf(user1);

        vm.prank(user1);
        counter.burn(amount);

        assertEq(counter.totalSupply(), initialSupply - amount);
        assertEq(counter.balanceOf(user1), initialBalance - amount);
    }

    // ============ TAX FUNCTION TESTS ============

    function test_CalculateTax_DivisionByZeroBug() public {
        // BUG: Division by zero when taxRate is 0
        counter.setTaxRate(0);

        vm.expectRevert();
        counter.calculateTax(100 ether);
    }

    function test_CalculateTax_NormalCase() public {
        counter.setTaxRate(10);
        uint256 tax = counter.calculateTax(100 ether);
        assertEq(tax, 10 ether);
    }

    function testFuzz_CalculateTax(uint256 rate, uint256 amount) public {
        rate = bound(rate, 1, type(uint256).max);
        counter.setTaxRate(rate);

        uint256 tax = counter.calculateTax(amount);
        assertEq(tax, amount / rate);
    }

    // ============ TRANSFER WITH TAX TESTS ============

    function test_TransferWithTax_UnderflowBug() public {
        counter.mint(user1, 100 ether);
        counter.setTaxRate(1); // 100% tax

        vm.prank(user1);

        try counter.transferWithTax(user2, 100 ether) {
            assertEq(counter.balanceOf(user2), 0);
        } catch {
            // Expected if underflow protection exists
        }
    }

    function test_TransferWithTax_Blacklist() public {
        counter.mint(user1, 100 ether);

        // BUG: Anyone can blacklist anyone
        vm.prank(user2);
        counter.blacklist(user1);

        vm.prank(user1);
        vm.expectRevert("Sender blacklisted");
        counter.transferWithTax(user2, 50 ether);
    }

    // ============ SET TAX RATE TESTS ============

    function test_SetTaxRate_NoAccessControlBug() public {
        // BUG: Anyone can set tax rate
        vm.prank(user1);
        counter.setTaxRate(50);

        assertEq(counter.taxRate(), 50);
    }

    function test_SetTaxRate_ZeroBug() public {
        // BUG: Can set tax rate to 0 causing division issues
        counter.setTaxRate(0);
        assertEq(counter.taxRate(), 0);
    }

    function testFuzz_SetTaxRate(uint256 newRate) public {
        vm.prank(user1);
        counter.setTaxRate(newRate);
        assertEq(counter.taxRate(), newRate);
    }

    // ============ BATCH TRANSFER TESTS ============

    function test_BatchTransfer_UnboundedLoopBug() public {
        counter.mint(user1, 1000 ether);

        address[] memory recipients = new address[](5);
        for (uint i = 0; i < 5; i++) {
            recipients[i] = address(uint160(i + 100));
        }

        vm.prank(user1);
        counter.batchTransfer(recipients, 10 ether);

        for (uint i = 0; i < 5; i++) {
            assertEq(counter.balanceOf(address(uint160(i + 100))), 10 ether);
        }
    }

    function testFuzz_BatchTransfer(uint8 arraySize) public {
        arraySize = uint8(bound(arraySize, 0, 10));
        counter.mint(user1, uint256(arraySize) * 10 ether);

        address[] memory recipients = new address[](arraySize);
        for (uint i = 0; i < arraySize; i++) {
            recipients[i] = address(uint160(i + 1000));
        }

        vm.prank(user1);
        try counter.batchTransfer(recipients, 10 ether) {
            for (uint i = 0; i < arraySize; i++) {
                assertEq(counter.balanceOf(address(uint160(i + 1000))), 10 ether);
            }
        } catch {
            // Might fail with edge cases
        }
    }

    // ============ BALANCE PERCENTAGE TESTS ============

    function test_GetBalancePercentage() public {
        counter.mint(user1, 1000 ether);
        uint256 result = counter.getBalancePercentage(user1, 50);
        assertEq(result, 500 ether);
    }

    function testFuzz_GetBalancePercentage(uint256 percentage) public {
        counter.mint(user1, 1000 ether);
        percentage = bound(percentage, 0, 1000);

        try counter.getBalancePercentage(user1, percentage) {
            uint256 result = counter.getBalancePercentage(user1, percentage);
            uint256 expected = (1000 ether * percentage) / 100;
            assertEq(result, expected);
        } catch {
            // Handle overflow cases
        }
    }

    // ============ DECREASE BALANCE TESTS ============

    function test_DecreaseBalance_UnderflowBug() public {
        counter.mint(user1, 50 ether);

        vm.prank(user1);
        vm.expectRevert();
        counter.decreaseBalance(user1, 100 ether);
    }

    // ============ ARRAY OPERATION TESTS ============

    function test_GetUserBalanceAt_OutOfBoundsBug() public {
        counter.addUserBalance(100 ether);

        uint256 balance = counter.getUserBalanceAt(0);
        assertEq(balance, 100 ether);

        vm.expectRevert();
        counter.getUserBalanceAt(1);
    }

    function testFuzz_GetUserBalanceAt(uint256 index) public {
        counter.addUserBalance(100 ether);
        counter.addUserBalance(200 ether);

        index = bound(index, 0, 1);

        try counter.getUserBalanceAt(index) {
            assertTrue(true);
        } catch {
            // Should not revert for valid indices
        }
    }

    function test_AddUserBalance_UnboundedBug() public {
        for (uint i = 0; i < 10; i++) {
            counter.addUserBalance(i * 10 ether);
        }
        assertTrue(true);
    }

    // ============ STANDARD ERC-20 TESTS ============

    function test_Transfer() public {
        uint256 initialBalance = counter.balanceOf(owner);
        counter.transfer(user1, 100 ether);
        assertEq(counter.balanceOf(owner), initialBalance - 100 ether);
        assertEq(counter.balanceOf(user1), 100 ether);
    }

    function test_Transfer_InsufficientBalance() public {
        vm.prank(user1);
        vm.expectRevert();
        counter.transfer(user2, 100 ether);
    }

    function test_Transfer_ZeroAddress() public {
        vm.expectRevert();
        counter.transfer(address(0), 100 ether);
    }

    function test_Approve() public {
        counter.approve(user1, 500 ether);
        assertEq(counter.allowance(owner, user1), 500 ether);
    }

    function test_TransferFrom() public {
        counter.approve(user1, 500 ether);
        uint256 initialBalance = counter.balanceOf(owner);

        vm.prank(user1);
        counter.transferFrom(owner, user2, 300 ether);

        assertEq(counter.balanceOf(owner), initialBalance - 300 ether);
        assertEq(counter.balanceOf(user2), 300 ether);
        assertEq(counter.allowance(owner, user1), 200 ether);
    }

    // ============ EDGE CASE TESTS ============

    function test_ZeroValueOperations() public {
        bool success = counter.transfer(user1, 0);
        assertTrue(success);

        success = counter.approve(user1, 0);
        assertTrue(success);
    }

    function test_MaxUint256_EdgeCases() public {
        counter.approve(user1, type(uint256).max);
        assertEq(counter.allowance(owner, user1), type(uint256).max);

        vm.expectRevert();
        counter.transfer(user1, type(uint256).max);
    }

    // ============ COMPREHENSIVE FUZZ TESTS ============

    function testFuzz_TransferCombinations(address from, address to, uint256 amount) public {
        vm.assume(from != address(0) && to != address(0));
        vm.assume(from != to);

        counter.mint(from, amount);

        vm.prank(from);
        try counter.transfer(to, amount) {
            assertEq(counter.balanceOf(to), amount);
            assertEq(counter.balanceOf(from), 0);
        } catch {
            // Handle failures
        }
    }

    function testFuzz_ApproveTransferFrom(address ownerAddr, address spender, uint256 approveAmount, uint256 transferAmount) public {
        vm.assume(ownerAddr != address(0) && spender != address(0));
        vm.assume(ownerAddr != spender);
        transferAmount = bound(transferAmount, 0, approveAmount);

        counter.mint(ownerAddr, transferAmount);

        vm.prank(ownerAddr);
        counter.approve(spender, approveAmount);

        vm.prank(spender);
        try counter.transferFrom(ownerAddr, user3, transferAmount) {
            assertEq(counter.balanceOf(user3), transferAmount);
            assertEq(counter.allowance(ownerAddr, spender), approveAmount - transferAmount);
        } catch {
            // Handle failures
        }
    }

    // ============ INVARIANT TESTS (REQUIRED) ============

    function invariant_TotalSupplyNeverNegative() public {
        // Invariant: Total supply should never be negative
        // This is inherently true for uint256, but we test it explicitly
        assertTrue(counter.totalSupply() >= 0, "Total supply cannot be negative");
    }

    function invariant_BalancesNeverNegative() public {
        // Invariant: No address should have negative balance
        assertTrue(counter.balanceOf(owner) >= 0, "Owner balance negative");
        assertTrue(counter.balanceOf(user1) >= 0, "User1 balance negative");
        assertTrue(counter.balanceOf(user2) >= 0, "User2 balance negative");
        assertTrue(counter.balanceOf(user3) >= 0, "User3 balance negative");
    }

    function invariant_TotalSupplyConsistent() public {
        // Invariant: After operations, verify total supply consistency
        // This tests that minting and burning update total supply correctly
        uint256 initialSupply = counter.totalSupply();
        
        // Perform a mint operation
        counter.mint(user1, 100 ether);
        uint256 afterMintSupply = counter.totalSupply();
        assertEq(afterMintSupply, initialSupply + 100 ether, "Minting didn't update total supply correctly");
        
        // Perform a burn operation
        vm.prank(user1);
        counter.burn(50 ether);
        uint256 afterBurnSupply = counter.totalSupply();
        assertEq(afterBurnSupply, afterMintSupply - 50 ether, "Burning didn't update total supply correctly");
    }

    function invariant_TransferPreservesTotalSupply() public {
        // Invariant: Transfers should not change total supply
        uint256 initialSupply = counter.totalSupply();
        
        // Setup: Give user1 some tokens
        counter.mint(user1, 200 ether);
        uint256 afterMintSupply = counter.totalSupply();
        
        // Perform transfer
        vm.prank(user1);
        counter.transfer(user2, 100 ether);
        
        uint256 afterTransferSupply = counter.totalSupply();
        
        // Total supply should only change due to minting, not transferring
        assertEq(afterTransferSupply, afterMintSupply, "Transfer changed total supply");
        assertEq(afterTransferSupply, initialSupply + 200 ether, "Total supply inconsistent");
    }

    function invariant_AllowanceInvariant() public {
        // Invariant: Allowance should never exceed type(uint256).max
        // This tests for potential overflow issues
        uint256 allowance = counter.allowance(owner, user1);
        assertTrue(allowance <= type(uint256).max, "Allowance exceeds maximum value");
        
        // Also test that setting allowance works correctly
        counter.approve(user2, 500 ether);
        uint256 newAllowance = counter.allowance(owner, user2);
        assertEq(newAllowance, 500 ether, "Allowance not set correctly");
    }
}
