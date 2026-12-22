pragma solidity 0.8.20; //Do not change the solidity version as it negatively impacts submission grading
// SPDX-License-Identifier: MIT

import "@openzeppelin/contracts/access/Ownable.sol";
import "./YourToken.sol";

contract Vendor is Ownable {
    /////////////////
    /// Errors //////
    /////////////////

    // Errors go here...
    error InvalidEthAmount();
    error InsufficientVendorTokenBalance(uint256 available, uint256 require);
    error EthTransferFailed(address to, uint256 amount);
    error InvalidTokenAmount();
    error InsufficientVendorEthBalance(uint256 available, uint256 required);

    //////////////////////
    /// State Variables //
    //////////////////////
    uint256 public constant tokensPerEth = 100;
    YourToken public immutable yourToken;

    ////////////////
    /// Events /////
    ////////////////

    // Events go here...
    event BuyTokens(address indexed buyer, uint256 amountOfETH, uint256 amountOfTokens);
    event SellTokens(address indexed seller, uint256 amountOfTokens, uint256 amountOfETH);

    ///////////////////
    /// Constructor ///
    ///////////////////

    constructor(address tokenAddress) Ownable(msg.sender) {
        yourToken = YourToken(tokenAddress);
    }

    ///////////////////
    /// Functions /////
    ///////////////////

    function buyTokens() external payable {
        if (msg.value == 0 ){
            revert InvalidEthAmount();
        }
        uint256 tokenBuy = msg.value * tokensPerEth;
        uint256 vendorBalance = yourToken.balanceOf(address(this));

        if (vendorBalance < tokenBuy) {
            revert InsufficientVendorTokenBalance(vendorBalance, tokenBuy);
        }

        yourToken.transfer(msg.sender, tokenBuy);
        emit BuyTokens(msg.sender, msg.value, tokenBuy);

    }

    function withdraw() public onlyOwner {
        uint256 value = address(this).balance;
        (bool success, ) = owner().call{value: value}("");
        if (!success) revert EthTransferFailed(owner(), value);
    }

    function sellTokens(uint256 amount) public {
        if (amount == 0 ){
            revert InvalidTokenAmount();
        }
        
        uint256 ethValue = amount / tokensPerEth;
        uint256 vendorBalance = address(this).balance;

        if (ethValue > vendorBalance) revert InsufficientVendorEthBalance(vendorBalance, ethValue);

        yourToken.transferFrom(msg.sender, address(this), amount);
        (bool success, ) = msg.sender.call{value: vendorBalance}("");
        if (!success) revert EthTransferFailed(msg.sender, vendorBalance);
        emit SellTokens(msg.sender, amount ,ethValue);

    }
}
