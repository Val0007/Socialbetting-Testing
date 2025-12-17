// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "./Prediction.sol";

// Helper contract to act as a bettor
contract Bettor {
    receive() external payable {}
    
    function placeBetOn(Prediction pred, uint256 index, uint256 amount) public payable returns (bool) {
        try pred.placeBet{value: msg.value}(index, amount) {
            return true;
        } catch {
            return false;
        }
    }
    
    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}

contract PredictionTest {
    Prediction prediction;
    Bettor bettor1;
    Bettor bettor2;
    Bettor bettor3;

    function setUp() public {
        string[] memory options = new string[](4);
        options[0] = "Team A";
        options[1] = "Team B";
        options[2] = "Team C";
        options[3] = "Draw";
        
        prediction = new Prediction(address(this), "Who will win?", options);
        
        bettor1 = new Bettor();
        bettor2 = new Bettor();
        bettor3 = new Bettor();
        
        // Fund bettors
        payable(address(bettor1)).transfer(100 ether);
        payable(address(bettor2)).transfer(100 ether);
        payable(address(bettor3)).transfer(100 ether);
    }

    // INITIALIZATION TESTS

    //only owner can settle bets
    function test_OwnerIsSet() public view {
        require(prediction.owner() == address(this), "Owner should be creator");
    }


    function test_InitialTotalPoolIsZero() public view {
        require(prediction.totalPool() == 0, "Total pool should start at 0");
    }

    function test_InitiallyNotSettled() public view {
        require(!prediction.settled(), "Should not be settled initially");
    }

    // PLACE BET TESTS

    function test_PlaceBet() public {
        //using prediction as contract , sending 1 ether on 0 index option
        bettor1.placeBetOn{value: 1 ether}(prediction, 0, 1 ether);

        (uint256 index, uint256 amount) = prediction.betArray(address(bettor1));
        require(index == 0, "Bet index should be 0");
        require(amount == 1 ether, "Bet amount should be 1 ether");
        require(prediction.totalPool() == 1 ether, "Total pool should be 1 ether");
    }

    //total pool is accurate
    function test_MultipleBettors() public {
        bettor1.placeBetOn{value: 1 ether}(prediction, 0, 1 ether);
        bettor2.placeBetOn{value: 2 ether}(prediction, 1, 2 ether);
        bettor3.placeBetOn{value: 0.5 ether}(prediction, 0, 0.5 ether);

        require(prediction.totalPool() == 3.5 ether, "Total pool should be 3.5 ether");
    }

    //testing - can only bet once
    function test_RevertDoubleBet() public {
        bool success1 = bettor1.placeBetOn{value: 1 ether}(prediction, 0, 1 ether);
        require(success1, "First bet should succeed");
        
        // Try to bet again - should fail
        bool success2 = bettor1.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);
        require(!success2, "Should revert on double bet");
    }

    //cannot bet using zero amount
    function test_RevertZeroAmount() public {
        bool success = bettor1.placeBetOn{value: 0}(prediction, 0, 0);
        require(!success, "Should revert on zero amount");
    }

    //both sent amount and in parameter should match
    function test_RevertValueMismatch() public {
        // Send 0.5 ether but claim amount is 1 ether - should revert
        bool success = bettor1.placeBetOn{value: 0.5 ether}(prediction, 0, 1 ether);
        
        require(!success, "Should revert on value mismatch");
        
    }

    // GET ODDS TESTS

    function test_GetOddsWithZeroAmount() public view {
        uint256 odds = prediction.getOdds(0, 0);
        require(odds == 0, "Odds should be 0 for zero amount");
    }

    function test_GetOddsNoExistingBets() public view {
        uint256 odds = prediction.getOdds(0, 1 ether);
        require(odds == 100, "Odds should be 100% when no existing bets");
    }

    function test_GetOddsWithExistingBets() public {
        bettor1.placeBetOn{value: 1 ether}(prediction, 0, 1 ether);
        bettor2.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);

        // 3/2 = 150
        uint256 odds = prediction.getOdds(0, 1 ether);
        require(odds == 150, "Odds should be 150");
    }

    // SETTLE BET TESTS

    //basic settlement criteria
    function test_SettleBet() public {
        bettor1.placeBetOn{value: 2 ether}(prediction, 0, 2 ether);
        bettor2.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);

        prediction.settleBet(0);

        require(prediction.settled(), "Should be settled");
        require(prediction.winningIndex() == 0, "Winning index should be 0");
    }



    function test_PayoutWinners() public {
        bettor1.placeBetOn{value: 9 ether}(prediction, 0, 9 ether);
        bettor2.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);

        uint256 balanceBefore = bettor1.getBalance();
        prediction.settleBet(0);
        uint256 balanceAfter = bettor1.getBalance();

        // bettor1 should receive 95% of 10 ETH = 9.5 ETH
        require(balanceAfter - balanceBefore == 9.5 ether, "Winner should receive 9.5 ETH");
    }

    function test_CreatorFee() public {
        bettor1.placeBetOn{value: 9 ether}(prediction, 0, 9 ether);
        bettor2.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);

        uint256 creatorBalanceBefore = address(this).balance;
        prediction.settleBet(0);
        uint256 creatorBalanceAfter = address(this).balance;

        // Creator should get 5% fee = 0.5 ETH
        require(
            creatorBalanceAfter - creatorBalanceBefore == 0.5 ether,
            "Creator should receive 0.5 ETH fee"
        );
    }

    //REFUND SHOULD HAPPEN HERE 
    function test_RefundWhenMultiplierTooLow() public {
        bettor1.placeBetOn{value: 100 ether}(prediction, 0, 100 ether);
        bettor2.placeBetOn{value: 1 ether}(prediction, 1, 1 ether);

        uint256 bettor1Before = bettor1.getBalance();
        uint256 bettor2Before = bettor2.getBalance();

        prediction.settleBet(0);
        //REFUND WILL HAPPEN AS TOTALONWINNER < 105 , 101/100 < 105

        uint256 bettor1After = bettor1.getBalance();
        uint256 bettor2After = bettor2.getBalance();

        require(bettor1After - bettor1Before == 100 ether, "Should refund bettor1 100 ETH");
        require(bettor2After - bettor2Before == 1 ether, "Should refund bettor2 1 ETH");
    }





    receive() external payable {}
}