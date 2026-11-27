@IsTest
private class LeadRoutingServiceTest {
    @IsTest
    static void rulesPickTeamAndRoundRobinRotates() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        SpeedToLeadTestFactory.useStandardRules();
        List<Agent__c> agents = SpeedToLeadTestFactory.insertTeamAgents();

        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < 4; i++) {
            leads.add(SpeedToLeadTestFactory.lead('Portal Buyer ' + i, 'Portal', 'Buy'));
        }
        leads.add(SpeedToLeadTestFactory.lead('Seller', 'Web Form', 'Sell'));
        leads.add(SpeedToLeadTestFactory.lead('Renter', 'Phone Call', 'Rent'));

        Test.startTest();
        insert leads;
        Test.stopTest();

        Map<Id, Agent__c> byId = new Map<Id, Agent__c>(agents);
        Map<String, Integer> buyerCounts = new Map<String, Integer>();
        for (Lead l : [SELECT LastName, Assigned_Agent__c, Routed_By__c, Inbound_At__c FROM Lead]) {
            Assert.isNotNull(l.Assigned_Agent__c, 'every lead is routed');
            Assert.isNotNull(l.Inbound_At__c, 'inbound time stamped');
            Agent__c a = byId.get(l.Assigned_Agent__c);
            if (l.LastName.startsWith('Portal Buyer')) {
                Assert.areEqual('Buyers', a.Team__c);
                Assert.areEqual('Portal_Buyers', l.Routed_By__c);
                Integer c = buyerCounts.get(a.Name);
                buyerCounts.put(a.Name, c == null ? 1 : c + 1);
            } else if (l.LastName == 'Seller') {
                Assert.areEqual('Listings', a.Team__c);
            } else {
                Assert.areEqual('Rentals', a.Team__c);
            }
        }
        Assert.areEqual(2, buyerCounts.get('Test Buyer One'), 'round robin splits evenly');
        Assert.areEqual(2, buyerCounts.get('Test Buyer Two'), 'round robin splits evenly');

        Agent__c lister = [SELECT Leads_Assigned__c, Last_Assignment_Seq__c, Last_Assigned_At__c FROM Agent__c WHERE Name = 'Test Lister'];
        Assert.areEqual(1, lister.Leads_Assigned__c);
        Assert.isNotNull(lister.Last_Assignment_Seq__c);
        Assert.isNotNull(lister.Last_Assigned_At__c);
    }

    @IsTest
    static void emptyTeamFallsBackToRoundRobin() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        SpeedToLeadTestFactory.useStandardRules();
        SpeedToLeadTestFactory.insertTeamAgents();
        Lead luxury = SpeedToLeadTestFactory.lead('Luxury', 'Web Form', 'Buy');
        luxury.PostalCode = '73116';

        insert luxury;

        luxury = [SELECT Assigned_Agent__c, Routed_By__c FROM Lead WHERE Id = :luxury.Id];
        Assert.isNotNull(luxury.Assigned_Agent__c, 'no Luxury agents, so any agent gets it');
        Assert.areEqual('Luxury_Zip', luxury.Routed_By__c);
    }

    @IsTest
    static void unmatchedLeadUsesRoundRobinAndSetsOwnerFromUser() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        LeadRoutingService.testRules = new List<Lead_Routing_Rule__mdt>();
        Agent__c a = SpeedToLeadTestFactory.agent('Test Solo', 'Buyers');
        a.User__c = UserInfo.getUserId();
        insert a;

        Lead l = SpeedToLeadTestFactory.lead('Referral', 'Referral', 'Invest');
        insert l;

        l = [SELECT Assigned_Agent__c, Routed_By__c, OwnerId FROM Lead WHERE Id = :l.Id];
        Assert.areEqual(a.Id, l.Assigned_Agent__c);
        Assert.areEqual(LeadRoutingService.ROUND_ROBIN, l.Routed_By__c);
        Assert.areEqual(UserInfo.getUserId(), l.OwnerId);
    }

    @IsTest
    static void bulkInsertStaysEvenAndInLimits() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        LeadRoutingService.testRules = new List<Lead_Routing_Rule__mdt>();
        List<Agent__c> agents = new List<Agent__c>();
        for (Integer i = 0; i < 5; i++) {
            agents.add(SpeedToLeadTestFactory.agent('Bulk Agent ' + i, 'Buyers'));
        }
        insert agents;

        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < 200; i++) {
            leads.add(SpeedToLeadTestFactory.lead('Bulk ' + i, 'Web Form', 'Buy'));
        }
        Test.startTest();
        insert leads;
        Test.stopTest();

        for (AggregateResult ar : [SELECT Assigned_Agent__c agentId, COUNT(Id) total FROM Lead GROUP BY Assigned_Agent__c]) {
            Assert.areEqual(40, (Integer) ar.get('total'), 'each of 5 agents gets 40 of 200');
        }
    }

    @IsTest
    static void routingDisabledOrNoAgentsLeavesLeadAlone() {
        SpeedToLeadTestFactory.useSettings(10, false, true);
        SpeedToLeadTestFactory.insertTeamAgents();
        Lead l = SpeedToLeadTestFactory.lead('Off', 'Web Form', 'Buy');
        insert l;
        Assert.isNull([SELECT Assigned_Agent__c FROM Lead WHERE Id = :l.Id].Assigned_Agent__c);

        SpeedToLeadTestFactory.useSettings(10, true, true);
        delete [SELECT Id FROM Agent__c];
        Lead l2 = SpeedToLeadTestFactory.lead('Nobody', 'Web Form', 'Buy');
        insert l2;
        Assert.isNull([SELECT Assigned_Agent__c FROM Lead WHERE Id = :l2.Id].Assigned_Agent__c);
    }

    @IsTest
    static void deployedRulesLoadWhenNoOverride() {
        SpeedToLeadTestFactory.insertTeamAgents();
        Lead l = SpeedToLeadTestFactory.lead('Deployed Rules', 'Web Form', 'Sell');
        insert l;
        Assert.isNotNull([SELECT Assigned_Agent__c FROM Lead WHERE Id = :l.Id].Assigned_Agent__c);
    }
}
