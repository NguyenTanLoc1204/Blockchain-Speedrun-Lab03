// SPDX-License-Identifier: MIT
pragma solidity 0.8.20; //Do not change the solidity version as it negatively impacts submission grading

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DEX {
    /////////////////
    /// Errors //////
    /////////////////

    // Errors go here
    error DexAlreadyInitialized();
    error TokenTransferFailed();
    error InvalidEthAmount();
    error InvalidTokenAmount();
    error InsufficientTokenBalance(uint256 available, uint256 required);
    error InsufficientTokenAllowance(uint256 available, uint256 required);
    error EthTransferFailed(address to, uint256 amount);
    error InsufficientLiquidity(uint256 available, uint256 required);
    //////////////////////
    /// State Variables //
    //////////////////////
    uint256 public totalLiquidity;
    mapping(address => uint256) private liquidity;

    IERC20 public immutable token;

    ////////////////
    /// Events /////
    ////////////////

    event EthToTokenSwap(address swapper, uint256 tokenOutput, uint256 ethInput);
    event TokenToEthSwap(address swapper, uint256 tokensInput, uint256 ethOutput);
    event LiquidityProvided(address liquidityProvider, uint256 liquidityMinted, uint256 ethInput, uint256 tokensInput);
    event LiquidityRemoved(address liquidityRemover, uint256 liquidityWithdrawn, uint256 tokensOutput, uint256 ethOutput);
    // Events go here...

    ///////////////////
    /// Constructor ///
    ///////////////////

    constructor(address tokenAddr) {
        token = IERC20(tokenAddr);
    }

    ///////////////////
    /// Functions /////
    ///////////////////

    function init(uint256 tokens) public payable returns (uint256 initialLiquidity) {
        if (totalLiquidity != 0) revert DexAlreadyInitialized();

        totalLiquidity = address(this).balance;
        liquidity[msg.sender] = totalLiquidity;

        bool success = token.transferFrom(msg.sender, address(this), tokens);
        if(!success) revert TokenTransferFailed();

        return totalLiquidity;
    }

    function price(uint256 xInput, uint256 xReserves, uint256 yReserves) public pure returns (uint256 yOutput) {
        uint256 xInputWithFee = xInput * 997;
        return ((xInputWithFee * yReserves) / (xReserves * 1000 + xInputWithFee));
    }

    function getLiquidity(address lp) public view returns (uint256 lpLiquidity) {
        return liquidity[lp];
    }

    function ethToToken() public payable returns (uint256 tokenOutput) {
        if(msg.value == 0) revert InvalidEthAmount();
        uint256 ethReserves = address(this).balance - msg.value;
        uint256 tokenReserves = token.balanceOf(address(this));

        tokenOutput = price(msg.value, ethReserves, tokenReserves);
        if (!token.transfer(msg.sender, tokenOutput)) revert TokenTransferFailed();
        emit EthToTokenSwap(msg.sender, tokenOutput, msg.value);
        return tokenOutput;
    }

    function tokenToEth(uint256 tokenInput) public returns (uint256 ethOutput) {
        if (tokenInput == 0 ) revert InvalidTokenAmount();
        if (token.balanceOf(msg.sender) < tokenInput) revert InsufficientTokenBalance(token.balanceOf(msg.sender), tokenInput);
        if (token.allowance(msg.sender, address(this)) < tokenInput) revert InsufficientTokenAllowance(token.allowance(msg.sender, address(this)), tokenInput );

        uint256 tokenReserves = token.balanceOf(address(this));
        ethOutput = price(tokenInput, tokenReserves, address(this).balance);

        if (!token.transferFrom(msg.sender, address(this), tokenInput)) revert TokenTransferFailed();
        (bool success ,) = msg.sender.call{value: ethOutput}("");
        if (!success) revert EthTransferFailed(msg.sender, ethOutput);
        emit TokenToEthSwap(msg.sender, tokenInput, ethOutput);
        return ethOutput;
    }

    function deposit() public payable returns (uint256 tokensDeposited) {
        if (msg.value == 0) revert InvalidEthAmount();
        uint256 ethReserve = address(this).balance - msg.value;
        uint256 tokenReserve = token.balanceOf(address(this));
        uint256 tokenDeposit = (msg.value * tokenReserve / ethReserve) + 1;

        uint256 balance = token.balanceOf(msg.sender);
        if (balance < tokenDeposit) revert InsufficientTokenBalance(balance, tokenDeposit);

        uint256 tokenAllow = token.allowance(msg.sender, address(this));
        if (tokenAllow < tokenDeposit) revert InsufficientTokenAllowance(tokenAllow, tokenDeposit);

        uint256 liquidityMinted = msg.value * totalLiquidity / ethReserve;
        liquidity[msg.sender] += liquidityMinted;
        totalLiquidity += liquidityMinted;

        if (!token.transferFrom(msg.sender, address(this), tokenDeposit)) revert TokenTransferFailed();
        emit LiquidityProvided(msg.sender, liquidityMinted, msg.value, tokenDeposit);
        return tokenDeposit;
    }

    function withdraw(uint256 amount) public returns (uint256 ethAmount, uint256 tokenAmount) {
        uint256 available = liquidity[msg.sender];
        if (available < amount) revert InsufficientLiquidity(available, amount);

        uint256 ethReserve = address(this).balance;
        uint256 tokenReserve = token.balanceOf(address(this));
        uint256 ethOut = amount * ethReserve / totalLiquidity;
        uint256 tokenOut = amount * tokenReserve / totalLiquidity;

        liquidity[msg.sender] -= amount;
        totalLiquidity -= amount;

        (bool success, ) = payable(msg.sender).call{value: ethOut}("");
        if (!success) revert EthTransferFailed(msg.sender, ethOut);
        if (!token.transfer(msg.sender, tokenOut)) revert TokenTransferFailed();

        emit LiquidityRemoved(msg.sender, amount, tokenOut, ethOut);
        return (ethOut, tokenOut);
    }
}
