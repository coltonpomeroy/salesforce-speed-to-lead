@IsTest
private class FirstResponseTrackingTest {
    @IsTest
    static void loggedCallStampsFirstResponse() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        Lead l = SpeedToLeadTestFactory.lead('Caller', 'Phone Call', 'Buy');
        l.Inbound_At__c = Datetime.now().addMinutes(-3);
        insert l;

        Test.startTest();
        insert new Task(WhoId = l.Id, Subject = 'Call', TaskSubtype = 'Call', Status = 'Completed');
        Test.stopTest();

        l = [SELECT First_Response_At__c, Minutes_To_Respond__c FROM Lead WHERE Id = :l.Id];
        Assert.isNotNull(l.First_Response_At__c);
        Assert.isTrue(l.Minutes_To_Respond__c >= 2 && l.Minutes_To_Respond__c <= 4, 'about three minutes: ' + l.Minutes_To_Respond__c);
    }

    @IsTest
    static void firstResponseIsNotOverwritten() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        Lead l = SpeedToLeadTestFactory.lead('Repeat', 'Web Form', 'Buy');
        Datetime first = Datetime.now().addMinutes(-1);
        l.First_Response_At__c = first;
        insert l;

        insert new Task(WhoId = l.Id, Subject = 'Follow up email', Status = 'Completed');
        Assert.areEqual(first, [SELECT First_Response_At__c FROM Lead WHERE Id = :l.Id].First_Response_At__c);
    }

    @IsTest
    static void statusChangeStampsFirstResponse() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        Lead l = SpeedToLeadTestFactory.lead('Status', 'Web Form', 'Buy');
        insert l;
        List<LeadStatus> worked = [SELECT ApiName FROM LeadStatus WHERE ApiName != :SpeedToLeadSettings.unworkedStatus() AND IsConverted = FALSE LIMIT 1];
        Assert.isFalse(worked.isEmpty(), 'org has a worked lead status');

        l.Status = worked[0].ApiName;
        update l;

        Assert.isNotNull([SELECT First_Response_At__c FROM Lead WHERE Id = :l.Id].First_Response_At__c);
    }

    @IsTest
    static void escalationTasksAndNonLeadTasksAreIgnored() {
        SpeedToLeadTestFactory.useSettings(10, true, true);
        Lead l = SpeedToLeadTestFactory.lead('Ignored', 'Web Form', 'Buy');
        insert l;
        insert new Task(WhoId = l.Id, Subject = SpeedToLeadEscalationJob.TASK_SUBJECT_PREFIX + ': Ignored');
        insert new Task(Subject = 'No who');
        Assert.isNull([SELECT First_Response_At__c FROM Lead WHERE Id = :l.Id].First_Response_At__c);
    }
}
