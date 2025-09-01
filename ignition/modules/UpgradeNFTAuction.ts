import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export const UpgradeNFTAuction = buildModule("UpgradeNFTAuction", (m) => {
  //部署逻辑合约NFTAuctionV1
  const nftAuctionImpl = m.contract("NFTAuction", [], {
    after: []
  });
  const deployer = m.getAccount(0);
  //部署 部署 UpgradeableBeacon，指向 v1 逻辑合约
  const beacon = m.contract("UpgradeableBeacon", [nftAuctionImpl, deployer], {
    id: "beacon1",
    after: [nftAuctionImpl],
  });
  //部署 NFTAuctionFactory
  const nftAuctionFactory = m.contract("NFTAuctionFactory", [], {
    after: [beacon]
  });
  //调用NFTAuctionFactory initialize函数 传入beacon
  m.call(nftAuctionFactory, "initialize", [beacon], {
    id: "initializeNFTAuctionFactory",
    from: deployer,
  });
  //升级逻辑合约NFTAuction
  const nftAuctionImplV2 = m.contract("NFTAuctionV2", [], {
    after: [nftAuctionFactory]
  });

  //调用NFTAuctionFactory updateBeacon 升级逻辑合约NFTAuction
  m.call(nftAuctionFactory, "updateBeacon", [nftAuctionImplV2], {
      id: "updateBeacon",
      from: deployer,
  })

  return {
    nftAuctionImplV2,
  };
})