import { artifacts, deployScript } from "../rocketh/deploy.js";

export default deployScript(
  async env => {
    const diceGame = env.get("DiceGame");
    const diceGameAddress = diceGame.address;

    const riggedRoll = await env.deploy("RiggedRoll", {
      account: env.namedAccounts.deployer,
      artifact: artifacts.RiggedRoll,
      args: [diceGameAddress],
    });

    // Keep ownership on the existing deployer address from the private .env.
    await env.execute(riggedRoll, {
      functionName: "transferOwnership",
      args: [env.namedAccounts.deployer],
      account: env.namedAccounts.deployer,
    });
  },
  { tags: ["RiggedRoll"] },
);
