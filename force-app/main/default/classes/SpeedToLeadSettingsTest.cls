@IsTest
private class SpeedToLeadSettingsTest {
    @IsTest
    static void readsDeployedDefaultOrFallback() {
        Assert.isTrue(SpeedToLeadSettings.escalationMinutes() > 0);
        Assert.isTrue(SpeedToLeadSettings.fastResponseMinutes() > 0);
        Assert.isNotNull(SpeedToLeadSettings.unworkedStatus());
        Assert.isNotNull(SpeedToLeadSettings.routingEnabled());
        Assert.isNotNull(SpeedToLeadSettings.escalationEnabled());
    }

    @IsTest
    static void invalidValuesFallBackToDefaults() {
        SpeedToLeadSettings.testOverride = new Speed_To_Lead_Setting__mdt(
            Escalation_Minutes__c = 0,
            Fast_Response_Minutes__c = null,
            Unworked_Status__c = null
        );
        Assert.areEqual(SpeedToLeadSettings.DEFAULT_ESCALATION_MINUTES, SpeedToLeadSettings.escalationMinutes());
        Assert.areEqual(SpeedToLeadSettings.DEFAULT_FAST_MINUTES, SpeedToLeadSettings.fastResponseMinutes());
        Assert.areEqual(SpeedToLeadSettings.DEFAULT_UNWORKED_STATUS, SpeedToLeadSettings.unworkedStatus());
        Assert.isFalse(SpeedToLeadSettings.routingEnabled());
        Assert.isFalse(SpeedToLeadSettings.escalationEnabled());
    }
}
