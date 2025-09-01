// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.23;

import {NFTAuction} from "./NFTAuction.sol";
import "@openzeppelin/contracts/proxy/beacon/BeaconProxy.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts/proxy/beacon/UpgradeableBeacon.sol";

contract NFTAuctionFactory is Initializable, OwnableUpgradeable, UUPSUpgradeable {

    address public beacon;
    address public admin;

    mapping(uint256 => address) public auctions;
    address[] public auctionAddresses;
    
    function initialize(address _beacon) external initializer {
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();
        require(_beacon != address(0), "Invalid beacon address");
        admin = msg.sender;
        beacon = _beacon;
    }

    //如果工厂合约后续也升级需要实现_authorizeUpgrade
    function _authorizeUpgrade(address) internal view override {
        // 只有管理员可以升级合约
        require(msg.sender == admin, "Only admin can upgrade");
    }

    event AuctionCreated(uint256 indexed auctionId, address indexed auctionAddress);
    event BeaconUpdated(address indexed newBeacon);

    function createAuction(
        uint256 _tokenId,
        address _nftContract,
        address _nftOwner,
        uint256 _startTime,
        uint256 _endTime,
        uint256 _startPrice,
        address _ntfType
    ) public returns (address){
        bytes memory _data = abi.encodeWithSelector(NFTAuction.initialize.selector,
        _tokenId,
        _nftContract,
        _nftOwner,
        _startTime,
        _endTime,
        _startPrice,
        _ntfType);
        // 创建代理
        BeaconProxy proxy = new BeaconProxy(beacon, _data);
        address proxyAddress = address(proxy);
        //拍卖品的所有权先转移到当前代理合约
        IERC721(_nftContract).transferFrom(_nftOwner, proxyAddress, _tokenId);
        // 记录tokenId 对应的代理地址
        auctions[_tokenId] = proxyAddress;
        auctionAddresses.push(proxyAddress);
        emit AuctionCreated(_tokenId, proxyAddress);
        return proxyAddress;
    }

    function getAuctionAddress(uint256 _tokenId) public view returns (address){
        return auctions[_tokenId];
    }
    function getAuctionAddresses() public view returns (address[] memory){
        return auctionAddresses;
    }

    function updateBeacon(address _beacon) public onlyOwner {
        require(_beacon != address(0), "Invalid beacon address");
        beacon = _beacon;
        emit BeaconUpdated(_beacon);
    }
}
