// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract Counter is ERC20 {
    address public owner;
    uint256 public taxRate;
    mapping(address => bool) public blacklisted;
    uint256[] public userBalances;
    
    constructor() ERC20("Counter", "CTR") {
        owner = msg.sender;
        _mint(msg.sender, 1000 * 10**decimals());
        taxRate = 10; // 10% tax
    }
    
    // BUG 1: Missing access control - anyone can mint
    function mint(address to, uint256 amount) public {
        _mint(to, amount);
    }
    
    // BUG 2: Doesn't check if amount > balance
    function burn(uint256 amount) public {
        _burn(msg.sender, amount);
    }
    
    // BUG 3: Division by zero possibility
    function calculateTax(uint256 amount) public view returns (uint256) {
        return amount / taxRate; // Could divide by zero if taxRate is 0
    }
    
    // BUG 4: Incorrect transfer with potential overflow
    function transferWithTax(address to, uint256 amount) public returns (bool) {
        require(!blacklisted[msg.sender], "Sender blacklisted");
        
        uint256 tax = amount / taxRate;
        uint256 netAmount = amount - tax;
        
        // BUG: Potential underflow if tax > amount
        _transfer(msg.sender, to, netAmount);
        _transfer(msg.sender, owner, tax);
        
        return true;
    }
    
    // BUG 5: No input validation
    function setTaxRate(uint256 newRate) public {
        taxRate = newRate; // Could set to 0 causing division issues
    }
    
    // BUG 6: Blacklist without proper access control
    function blacklist(address account) public {
        blacklisted[account] = true;
    }
    
    // BUG 7: Unbounded loop with potential DoS
    function batchTransfer(address[] memory recipients, uint256 amount) public returns (bool) {
        for (uint256 i = 0; i < recipients.length; i++) {
            transfer(recipients[i], amount);
        }
        return true;
    }
    
    // BUG 8: Incorrect balance calculation with potential overflow
    function getBalancePercentage(address account, uint256 percentage) public view returns (uint256) {
        return (balanceOf(account) * percentage) / 100;
    }
    
    // BUG 9: Integer underflow
    function decreaseBalance(address account, uint256 amount) public {
        // This would underflow if amount > balance
        _burn(account, amount);
    }
    
    // BUG 10: Array out of bounds access
    function getUserBalanceAt(uint256 index) public view returns (uint256) {
        return userBalances[index]; // Could access out of bounds
    }
    
    // BUG 11: Add to array without bounds
    function addUserBalance(uint256 balance) public {
        userBalances.push(balance);
    }
    
    // BUG 12: No reentrancy guard pattern
    function unsafeExternalCall(address target, bytes memory data) public {
        (bool success, ) = target.call(data);
        require(success, "Call failed");
        // State changes after external call - reentrancy risk
    }
}
