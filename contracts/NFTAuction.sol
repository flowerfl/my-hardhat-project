// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.23;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";


contract NFTAuction is Initializable, UUPSUpgradeable{

    struct Auction {
        address seller;
        uint256 tokenId;
        address nftContract;
        uint256 startTime; //秒数的时间戳
        uint256 endTime;
        uint256 startPrice;
        //当前最高出价
        uint256 currentPrice;
        //成交价
        uint256 bidPrice;
        address buyer;
        bool isSold;
        //出价资产类型 0x地址代表ETH
        address ntfType;
    }

    Auction public auction;
    address public owner;

    //管理不同的nft的价格转换
    mapping(address => AggregatorV3Interface) public dataFeeds;
    event AuctionCreated(uint256 indexed auctionId, address indexed auctionAddress);

    function initialize(
        uint256 _tokenId,
        address _nftContract,
        address _nftOwner,
        uint256 _startTime,
        uint256 _endTime,
        uint256 _startPrice,
        address _ntfType) external initializer {
        owner = msg.sender;
        auction = Auction(
            _nftOwner,
            _tokenId,
            _nftContract,
            _startTime,
            _endTime,
            _startPrice,
            0,
            0,
            address(0),
            false,
            _ntfType
        );
        emit AuctionCreated(_tokenId, address(this));
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "only admin can call this function");
        _;
    }

    function setDataFeed(address _token, address _dataFeed) public onlyOwner {
        dataFeeds[_token] = AggregatorV3Interface(_dataFeed);
    }

    function getChainlinkDataFeedLatestAnswer(address _token) public view returns (int) {
        // prettier-ignore
        (
        /* uint80 roundId */,
            int256 answer,
        /*uint256 startedAt*/,
        /*uint256 updatedAt*/,
        /*uint80 answeredInRound*/
        ) = dataFeeds[_token].latestRoundData();
        return answer;
    }


    // function createAuction(
    //     uint256 _tokenId,
    //     address _nftContract,
    //     address _nftOwner,
    //     uint256 _startTime,
    //     uint256 _endTime,
    //     uint256 _startPrice,
    //     address _ntfType
    // ) public {
    //     require(msg.sender == owner, "only admin can create auction");
    //     //现将拍卖品转移给当前合约
    //     IERC721(_nftContract).transferFrom(_nftOwner, address(this), _tokenId);
    //     //创建拍卖
    //     Auction memory _auction = Auction(
    //         msg.sender,
    //         _tokenId,
    //         _nftContract,
    //         _startTime,
    //         _endTime,
    //         _startPrice,
    //         0,
    //         0,
    //         address(0),
    //         false,
    //         _ntfType
    //     );
    //     auction = _auction;
    // }

    function bid(uint256 amount, address _ntfType) external payable {
        require(auction.isSold == false, "auction is sold");
        require(block.timestamp > auction.startTime, "auction not start");
        require(block.timestamp < auction.endTime, "auction is end");

        //需要把不同的资产类型转换成USD
        //计算出价者的价值
        uint bidPrice = 0;
        if (auction.ntfType == address(0)){
            bidPrice = uint(getChainlinkDataFeedLatestAnswer(address(0))) * msg.value;
        }else {
            bidPrice = uint(getChainlinkDataFeedLatestAnswer(auction.ntfType)) * amount;
        }
        if (auction.currentPrice == 0){
            //计算起拍价值
            uint startPrice = uint(getChainlinkDataFeedLatestAnswer(auction.ntfType)) * auction.startPrice;
            require(bidPrice > startPrice, "bid price must greater than start price");
        } else {
            //计算当前的价格的价值
            uint currentPic = uint(getChainlinkDataFeedLatestAnswer(auction.ntfType)) * auction.currentPrice;
            require(bidPrice > currentPic, "bid price must greater than current price");
        }

        //退回当前拍卖者的资产
        if (auction.currentPrice > 0){
            if (auction.ntfType == address(0)){
                payable(auction.buyer).transfer(auction.currentPrice);
            } else {
                IERC20(auction.ntfType).transfer(auction.buyer, auction.currentPrice);
            }
        }
        //拍卖者ERC20资产转移到合约
        if (_ntfType != address(0)){
            IERC20(_ntfType).transferFrom(msg.sender, address(this), amount);
        }
        //更新最新拍卖信息
        auction.buyer = msg.sender;
        if (auction.ntfType == address(0)){
            auction.currentPrice = msg.value;
        }else {
            auction.currentPrice = amount;
        }
        auction.ntfType = _ntfType;
    }

    function closeAuction() external payable {
        //判断当前时间是否已经大于结束时间
        require(block.timestamp > auction.endTime, "auction is not end");
        //如果没人拍卖退回给卖家
        if (auction.currentPrice == 0){
            if (auction.ntfType == address(0)){
                payable(auction.seller).transfer(auction.startPrice);
            } else {
                IERC721(auction.nftContract).transferFrom(address (this), auction.seller, auction.tokenId);
            }
        }//有人拍卖则拍卖品转给拍卖者，资产转给卖家
        else{
            IERC721(auction.nftContract).transferFrom(address (this), auction.buyer, auction.tokenId);
            if (auction.ntfType == address(0)){
                payable(auction.seller).transfer(address(this).balance);
            } else {
                IERC20(auction.ntfType).transfer(auction.seller, auction.currentPrice);
            }
        }
        auction.isSold = true;
    }

    function _authorizeUpgrade(address) internal view override {
        // 只有管理员可以升级合约
        require(msg.sender == owner, "Only admin can upgrade");
    }

    function onERC721Received(
        address operator,
        address from,
        uint256 tokenId,
        bytes calldata data
    ) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }
}
