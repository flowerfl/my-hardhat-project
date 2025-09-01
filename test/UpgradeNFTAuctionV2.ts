
import {before, describe, it} from "node:test";
import {decodeEventLog, getAddress, keccak256, parseAbi, parseEther, toHex} from "viem";
import {expect} from "chai";
import {network} from "hardhat";

describe("Upgrade to V2", async function () {
    let deployer: `0x${string}`;
    let seller: `0x${string}`;
    let bidder: `0x${string}`;

    // 合约实例
    let nftContract: any;
    let erc20Contract: any;
    let nftAuctionImpl: any;
    let beacon: any;
    let factory: any;
    let nftAuctionV2: any;

    const tokenId = 1n;
    const startPrice = parseEther("1");
    const startTime = Math.floor(Date.now() / 1000);
    const endTime = startTime + 60; // 1 分钟 模拟时间短一点
    console.log("startTime:", startTime);
    console.log("endTime:", endTime);

    const zeroAddress = getAddress("0x0000000000000000000000000000000000000000");
    const { viem } = await network.connect();
    const publicClient = await viem.getPublicClient();

    const accounts = await viem.getWalletClients();
    [deployer, seller, bidder] = accounts.map((a) => getAddress(a.account.address));
    console.log("deployer:", deployer);
    console.log("seller:", seller);
    console.log("bidder:", bidder);
    const sellerBalanceBefore = await publicClient.getBalance({ address: seller });
    console.log("sellerBalance before:", sellerBalanceBefore);
    before(async function () {
        // 部署ERC721
        const NFT = await viem.deployContract("MyNFT", []);
        nftContract = await viem.getContractAt("MyNFT", NFT.address);

        // 部署 ERC20
        const ERC20 = await viem.deployContract("MyERC20", []);
        erc20Contract = await viem.getContractAt("MyERC20", ERC20.address);

        // 部署 NFTAuctionV1 逻辑合约
        nftAuctionImpl = await viem.deployContract("NFTAuction", []);

        // 部署 UpgradeableBeacon，指向 V1
        beacon = await viem.deployContract("UpgradeableBeacon", [nftAuctionImpl.address, deployer]);

        // 部署 NFTAuctionFactory
        factory = await viem.deployContract("NFTAuctionFactory", []);

        // 初始化 Factory，传入 Beacon 地址
        await factory.write.initialize([beacon.address], { account: deployer });

        //部署 V2
        nftAuctionV2 = await viem.deployContract("NFTAuctionV2", []);

        // 卖家铸造 NFT
        await nftContract.write.mint([seller, tokenId], { account: deployer });

        // 卖家授权 Factory 可以转移 NFT
        await nftContract.write.approve([factory.address, tokenId], { account: seller });

        console.log("✅ All contracts deployed and initialized");
        console.log("Beacon:", beacon.address);
        console.log("Factory:", factory.address);
        console.log("NFT:", nftContract.address);
        console.log("NFTAuctionV2:", nftAuctionV2.address);
    });

    it("Should upgrade to V2", async function () {
        // 升级 beacon指向V2
        beacon = await viem.deployContract("UpgradeableBeacon", [nftAuctionV2.address, deployer]);

        //调用factory.updateBeacon函数
        await factory.write.updateBeacon([beacon.address], { account: deployer });
        console.log("✅ Beacon updated to V2");
        //读取下factory中beacon地址是否是升级后的 地址
        const  beaconAddress =await factory.read.beacon() as `0x${string}` ;
        console.log("beaconAddress:", beaconAddress);

        // 创建代理合约
        const createAuctionHash = await factory.write.createAuction(
            [
                tokenId,
                nftContract.address,
                seller,
                startTime,
                endTime,
                startPrice,
                zeroAddress
            ],
            { account: deployer }
        );
        const receipt = await publicClient.getTransactionReceipt({ hash: createAuctionHash });
        const abi = parseAbi([
            "event AuctionCreated(uint256 indexed auctionId, address indexed auctionAddress)"
        ]);
        let auctionProxyAddress: `0x${string}` | undefined;
        const AUCCTION_CREATED_SIGNATURE = keccak256(
            toHex("AuctionCreated(uint256,address)")
        );
        for (const log of receipt.logs) {
            if (log.topics[0] === AUCCTION_CREATED_SIGNATURE) {
                try {
                    const event = decodeEventLog({ abi, data: log.data, topics: log.topics });
                    auctionProxyAddress = event.args.auctionAddress;
                    break;
                } catch (e) {
                    console.log("❌ Failed to decode event log:", e);
                }
            }
        }

        expect(auctionProxyAddress).to.not.be.undefined;
        console.log("✅ Auction created at:", auctionProxyAddress);

        //测试代理合约的testUpgrade函数
        const proxyContract = await viem.getContractAt("NFTAuctionV2", auctionProxyAddress!);
        const result = await proxyContract.read.testUpgrade();

        // ✅ 所有流程通过
        console.log("🎉 Full auction flow passed!");
    });
});