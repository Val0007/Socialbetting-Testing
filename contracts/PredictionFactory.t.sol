// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "./PredictionFactory.sol";
import "./Prediction.sol";

// Helper contract to act as different users
contract FactoryUser {
    function createPredictionAs(
        PredictionFactory factory,
        string memory title,
        string[] memory options
    ) public returns (address) {
        return factory.createPrediction(title, options);
    }
}

contract PredictionFactoryTest {
    PredictionFactory factory;
    FactoryUser user1;
    FactoryUser user2;

    function setUp() public {
        factory = new PredictionFactory();
        user1 = new FactoryUser();
        user2 = new FactoryUser();
    }

    function test_FactoryDeployment() public view {
        require(address(factory) != address(0), "Factory should be deployed");
    }

    function test_CreatePrediction() public {
        string memory title = "Will it rain?";
        string[] memory options = new string[](2);
        options[0] = "Yes";
        options[1] = "No";
        //SEEING IF DEPLOYMENT OF CONTRACT WORKS 
        address predAddr = factory.createPrediction(title, options);
        
        address[] memory predictions = factory.getDeployedPredictions();
        require(predictions.length == 1, "Should have 1 prediction");
        require(predictions[0] == predAddr, "Should match returned address");
    }

    function test_PredictionHasCorrectOwner() public {
        string[] memory opts = new string[](2);
        opts[0] = "A";
        opts[1] = "B";

        address predAddr = factory.createPrediction("Test", opts);
        Prediction pred = Prediction(predAddr);
        
        require(pred.owner() == address(this), "Owner should be creator");
    }


    function test_MultipleCreations() public {
        string[] memory opts = new string[](2);
        opts[0] = "A";
        opts[1] = "B";

        factory.createPrediction("Pred1", opts);
        factory.createPrediction("Pred2", opts);
        factory.createPrediction("Pred3", opts);

        address[] memory predictions = factory.getDeployedPredictions();
        require(predictions.length == 3, "Should have 3 predictions");
    }

    function test_TrackByCreator() public {
        string[] memory opts = new string[](2);
        opts[0] = "A";
        opts[1] = "B";

        factory.createPrediction("Pred1", opts);
        factory.createPrediction("Pred2", opts);

        address[] memory myPredictions = factory.getPredictionsByCreator(address(this));
        require(myPredictions.length == 2, "Should track 2 predictions for this creator");
    }

    //test number of creations and deployed creations
    function test_DifferentCreatorsTrackedSeparately() public {
        string[] memory opts = new string[](2);
        opts[0] = "A";
        opts[1] = "B";

        // This test contract creates one
        factory.createPrediction("Mine", opts);

        // User1 creates one through helper
        user1.createPredictionAs(factory, "User1s", opts);

        address[] memory myPreds = factory.getPredictionsByCreator(address(this));
        address[] memory user1Preds = factory.getPredictionsByCreator(address(user1));

        require(myPreds.length == 1, "This contract should have 1");
        require(user1Preds.length == 1, "User1 should have 1");
        
        address[] memory allPreds = factory.getDeployedPredictions();
        require(allPreds.length == 2, "Total should be 2");
    }

    function test_FourOptions() public {
        string[] memory opts = new string[](4);
        opts[0] = "A";
        opts[1] = "B";
        opts[2] = "C";
        opts[3] = "D";

        address predAddr = factory.createPrediction("Four", opts);
        Prediction pred = Prediction(predAddr);
        string[] memory retrievedOpts = pred.getOptions();
        
        require(retrievedOpts.length == 4, "Should have 4 options");
        require(
            keccak256(bytes(retrievedOpts[0])) == keccak256(bytes("A")),
            "First option should be A"
        );
        require(
            keccak256(bytes(retrievedOpts[3])) == keccak256(bytes("D")),
            "Last option should be D"
        );
    }
}