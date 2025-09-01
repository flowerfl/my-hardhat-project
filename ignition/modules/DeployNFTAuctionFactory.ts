import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const DeployFactoryOnlyModule = buildModule("DeployFactoryOnlyModule", (m) => {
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

  return {
    nftAuctionImpl,
    nftAuctionFactory,
  };
});

export default DeployFactoryOnlyModule;