// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.23;

import "./NFTAuction.sol";

contract NFTAuctionV2 is NFTAuction{
    function testUpgrade() public pure returns (string memory){
        return "test upgrade";
    }
}