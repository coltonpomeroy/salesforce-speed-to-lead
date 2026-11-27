/**
 * Test data builders. Every record is fictional.
 */
@IsTest
public class SpeedToLeadTestFactory {
    public static Agent__c agent(String name, String team) {
        return new Agent__c(Name = name, Team__c = team, Active__c = true, Email__c = name.deleteWhitespace().toLowerCase() + '@example.com');
    }

    public static List<Agent__c> insertTeamAgents() {
        List<Agent__c> agents = new List<Agent__c>{
            agent('Test Buyer One', 'Buyers'),
            agent('Test Buyer Two', 'Buyers'),
            agent('Test Lister', 'Listings'),
            agent('Test Renter', 'Rentals')
        };
        insert agents;
        return agents;
    }

    public static Lead lead(String lastName, String channel, String intent) {
        return new Lead(
            LastName = lastName,
            Company = 'Fictional Test Co',
            Lead_Channel__c = channel,
            Lead_Intent__c = intent,
            Status = SpeedToLeadSettings.unworkedStatus()
        );
    }

    public static Lead_Routing_Rule__mdt rule(String devName, String channel, String intent, String prefix, String team, Integer sortOrder) {
        return new Lead_Routing_Rule__mdt(
            DeveloperName = devName,
            Channel__c = channel,
            Intent__c = intent,
            Postal_Code_Prefix__c = prefix,
            Team__c = team,
            Sort_Order__c = sortOrder,
            Active__c = true
        );
    }

    public static void useStandardRules() {
        LeadRoutingService.testRules = new List<Lead_Routing_Rule__mdt>{
            rule('Sellers', null, 'Sell', null, 'Listings', 20),
            rule('Renters', null, 'Rent', null, 'Rentals', 30),
            rule('Portal_Buyers', 'Portal', 'Buy', null, 'Buyers', 40),
            rule('Luxury_Zip', null, 'Buy', '73116', 'Luxury', 10)
        };
    }

    public static void useSettings(Integer escalationMinutes, Boolean routing, Boolean escalation) {
        SpeedToLeadSettings.testOverride = new Speed_To_Lead_Setting__mdt(
            Escalation_Minutes__c = escalationMinutes,
            Fast_Response_Minutes__c = 5,
            Routing_Enabled__c = routing,
            Escalation_Enabled__c = escalation,
            Unworked_Status__c = 'Open - Not Contacted'
        );
    }

    /** Gives the running user the app permission set (field level security for USER_MODE queries). */
    public static void grantAppPermissions() {
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Speed_To_Lead_Admin' LIMIT 1];
        Integer existing = [SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :ps.Id];
        if (existing == 0) {
            System.runAs(new User(Id = UserInfo.getUserId())) {
                insert new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = ps.Id);
            }
        }
    }
}
