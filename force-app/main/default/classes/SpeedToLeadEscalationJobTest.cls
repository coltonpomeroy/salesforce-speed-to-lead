@IsTest
private class SpeedToLeadEscalationJobTest {
    @IsTest
    static void escalatesOnlyStaleUnansweredLeads() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        Agent__c a = SpeedToLeadTestFactory.agent('Test Agent', 'Buyers');
        a.User__c = UserInfo.getUserId();
        insert a;

        Lead stale = SpeedToLeadTestFactory.lead('Stale', 'Portal', 'Buy');
        stale.Inbound_At__c = Datetime.now().addMinutes(-30);
        Lead fresh = SpeedToLeadTestFactory.lead('Fresh', 'Portal', 'Buy');
        fresh.Inbound_At__c = Datetime.now().addMinutes(-2);
        Lead answered = SpeedToLeadTestFactory.lead('Answered', 'Portal', 'Buy');
        answered.Inbound_At__c = Datetime.now().addMinutes(-30);
        answered.First_Response_At__c = Datetime.now().addMinutes(-25);
        insert new List<Lead>{ stale, fresh, answered };

        Test.startTest();
        Database.executeBatch(new SpeedToLeadEscalationJob(), 200);
        Test.stopTest();

        Map<String, Lead> byName = new Map<String, Lead>();
        for (Lead l : [SELECT LastName, Escalated__c, Escalated_At__c FROM Lead]) {
            byName.put(l.LastName, l);
        }
        Assert.isTrue(byName.get('Stale').Escalated__c);
        Assert.isNotNull(byName.get('Stale').Escalated_At__c);
        Assert.isFalse(byName.get('Fresh').Escalated__c);
        Assert.isFalse(byName.get('Answered').Escalated__c);

        List<Task> tasks = [SELECT Subject, Priority, OwnerId FROM Task WHERE WhoId = :stale.Id];
        Assert.areEqual(1, tasks.size());
        Assert.areEqual('High', tasks[0].Priority);
        Assert.areEqual(UserInfo.getUserId(), tasks[0].OwnerId);
        Assert.isNull([SELECT First_Response_At__c FROM Lead WHERE Id = :stale.Id].First_Response_At__c, 'escalation task is not a response');
    }

    @IsTest
    static void disabledEscalationDoesNothing() {
        SpeedToLeadTestFactory.useSettings(10, true, false);
        Lead stale = SpeedToLeadTestFactory.lead('Stale', 'Web Form', 'Buy');
        stale.Inbound_At__c = Datetime.now().addMinutes(-30);
        insert stale;

        Test.startTest();
        Database.executeBatch(new SpeedToLeadEscalationJob(), 200);
        Test.stopTest();

        Assert.isFalse([SELECT Escalated__c FROM Lead WHERE Id = :stale.Id].Escalated__c);
    }

    @IsTest
    static void schedulerRunsAndRegistersJobs() {
        SpeedToLeadEscalationJob.jobNamePrefix = 'STL unit test ';
        Test.startTest();
        List<Id> ids = SpeedToLeadEscalationJob.scheduleEveryFiveMinutes();
        new SpeedToLeadEscalationJob().execute((SchedulableContext) null);
        Test.stopTest();
        Assert.areEqual(12, ids.size());
        Assert.areEqual(12, [SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name LIKE 'STL unit test%']);
    }

    @IsTest
    static void escalateHandlesEmptyList() {
        SpeedToLeadEscalationJob.escalate(new List<Lead>());
        Assert.areEqual(0, [SELECT COUNT() FROM Task]);
    }
}
