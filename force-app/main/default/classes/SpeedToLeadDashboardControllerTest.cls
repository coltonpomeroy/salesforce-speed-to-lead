@IsTest
private class SpeedToLeadDashboardControllerTest {
    @IsTest
    static void buildsStatsByAgentAndChannel() {
        SpeedToLeadTestFactory.grantAppPermissions();
        SpeedToLeadTestFactory.useSettings(10, false, true);
        List<Agent__c> agents = new List<Agent__c>{
            SpeedToLeadTestFactory.agent('Fast Agent', 'Buyers'),
            SpeedToLeadTestFactory.agent('Slow Agent', 'Buyers')
        };
        insert agents;
        Datetime base = Datetime.now().addHours(-5);

        List<Lead> leads = new List<Lead>();
        Integer[] fastMinutes = new List<Integer>{ 2, 4, 6 };
        for (Integer m : fastMinutes) {
            Lead l = SpeedToLeadTestFactory.lead('Fast ' + m, 'Web Form', 'Buy');
            l.Assigned_Agent__c = agents[0].Id;
            l.Inbound_At__c = base;
            l.First_Response_At__c = base.addMinutes(m);
            leads.add(l);
        }
        Lead slow = SpeedToLeadTestFactory.lead('Slow', 'Portal', 'Buy');
        slow.Assigned_Agent__c = agents[1].Id;
        slow.Inbound_At__c = base;
        slow.First_Response_At__c = base.addMinutes(44);
        leads.add(slow);
        Lead waiting = SpeedToLeadTestFactory.lead('Waiting', 'Portal', 'Buy');
        waiting.Inbound_At__c = Datetime.now().addMinutes(-20);
        waiting.Escalated__c = true;
        leads.add(waiting);
        Lead noChannel = SpeedToLeadTestFactory.lead('No Channel', null, 'Buy');
        noChannel.Inbound_At__c = Datetime.now().addMinutes(-1);
        leads.add(noChannel);
        insert leads;

        SpeedToLeadDashboardController.Dashboard d;
        Test.startTest();
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = SpeedToLeadDashboardController.getDashboard(7);
        }
        Test.stopTest();

        Assert.areEqual(7, d.days);
        Assert.areEqual(6, d.summary.leads);
        Assert.areEqual(4, d.summary.responded);
        Assert.areEqual(1, d.summary.escalated);
        Assert.areEqual(5.0, d.summary.medianMinutes, 'median of 2,4,6,44');
        Assert.areEqual(14.0, d.summary.avgMinutes);

        Assert.areEqual('Fast Agent', d.byAgent[0].label, 'fastest median first');
        Assert.areEqual(4, d.byAgent[0].medianMinutes);
        Assert.areEqual(66.7, d.byAgent[0].pctFast);
        Assert.areEqual(SpeedToLeadDashboardController.UNASSIGNED, d.byAgent[d.byAgent.size() - 1].label, 'no responses sorts last');

        Set<String> channels = new Set<String>();
        for (SpeedToLeadDashboardController.Stat s : d.byChannel) {
            channels.add(s.label);
        }
        Assert.isTrue(channels.containsAll(new Set<String>{ 'Web Form', 'Portal', SpeedToLeadDashboardController.UNKNOWN_CHANNEL }));

        Assert.areEqual(2, d.waiting.size());
        Assert.areEqual('Waiting', d.waiting[0].name);
        Assert.isTrue(d.waiting[0].minutesWaiting >= 19);
        Assert.isTrue(d.waiting[0].escalated);
    }

    @IsTest
    static void defaultsWindowWhenBlank() {
        SpeedToLeadTestFactory.grantAppPermissions();
        SpeedToLeadDashboardController.Dashboard d;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = SpeedToLeadDashboardController.getDashboard(null);
        }
        Assert.areEqual(30, d.days);
        Assert.areEqual(0, d.summary.leads);
        Assert.isNull(d.summary.medianMinutes);
        Assert.areEqual(0, d.summary.pctFast);
    }
}
