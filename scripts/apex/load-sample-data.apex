// FICTIONAL SAMPLE DATA. Every agent and lead below is made up for the demo.
// No real people, clients, or results. Run:
//   sf apex run --file scripts/apex/load-sample-data.apex --target-org speed-to-lead
// Safe to re-run: it removes earlier sample records first.

delete [SELECT Id FROM Lead WHERE Company = 'Fictional Sample Data'];
delete [SELECT Id FROM Agent__c WHERE Name LIKE 'Sample Agent%'];

List<Agent__c> agents = new List<Agent__c>{
    new Agent__c(Name = 'Sample Agent Avery', Team__c = 'Buyers', Active__c = true, Email__c = 'avery@example.com'),
    new Agent__c(Name = 'Sample Agent Blake', Team__c = 'Buyers', Active__c = true, Email__c = 'blake@example.com'),
    new Agent__c(Name = 'Sample Agent Casey', Team__c = 'Listings', Active__c = true, Email__c = 'casey@example.com'),
    new Agent__c(Name = 'Sample Agent Devon', Team__c = 'Listings', Active__c = true, Email__c = 'devon@example.com'),
    new Agent__c(Name = 'Sample Agent Emery', Team__c = 'Rentals', Active__c = true, Email__c = 'emery@example.com'),
    new Agent__c(Name = 'Sample Agent Finley', Team__c = 'Luxury', Active__c = true, Email__c = 'finley@example.com')
};
insert agents;

List<String> channels = new List<String>{ 'Web Form', 'Portal', 'Phone Call', 'Portal', 'Referral', 'Open House', 'Portal', 'Web Form' };
List<String> intents = new List<String>{ 'Buy', 'Buy', 'Sell', 'Rent', 'Buy', 'Invest', 'Sell', 'Buy' };
List<String> zips = new List<String>{ '73116', '73120', '73013', '73034', '73099', '73162', '73112', '73118' };
// Response minutes by channel, so the dashboard has a realistic looking spread.
Map<String, List<Integer>> minutesByChannel = new Map<String, List<Integer>>{
    'Phone Call' => new List<Integer>{ 1, 2, 1, 3 },
    'Web Form' => new List<Integer>{ 4, 9, 3, 22, 6 },
    'Portal' => new List<Integer>{ 7, 18, 41, 12, 95, 5 },
    'Referral' => new List<Integer>{ 30, 60, 15 },
    'Open House' => new List<Integer>{ 120, 45, 240 }
};

Datetime now = Datetime.now();
List<Lead> leads = new List<Lead>();
for (Integer i = 1; i <= 72; i++) {
    Integer k = Math.mod(i, channels.size());
    String channel = channels[k];
    List<Integer> spread = minutesByChannel.get(channel);
    Datetime inbound = now.addMinutes(-1 * (i * 271 + Math.mod(i * 37, 180)));
    Lead l = new Lead(
        FirstName = 'Sample',
        LastName = 'Lead ' + String.valueOf(i).leftPad(2, '0'),
        Company = 'Fictional Sample Data',
        Description = 'Fictional sample data for the Speed to Lead demo.',
        Email = 'sample.lead' + i + '@example.com',
        LeadSource = channel == 'Portal' ? 'Web' : (channel == 'Phone Call' ? 'Phone Inquiry' : 'Other'),
        Lead_Channel__c = channel,
        Lead_Intent__c = intents[Math.mod(i * 3, intents.size())],
        PostalCode = zips[Math.mod(i * 5, zips.size())],
        Inbound_At__c = inbound,
        Status = 'Open - Not Contacted'
    );
    // The newest few stay unanswered so the "waiting" list and escalations have data.
    if (i > 4) {
        l.First_Response_At__c = inbound.addMinutes(spread[Math.mod(i, spread.size())]);
        l.Status = 'Working - Contacted';
    }
    leads.add(l);
}
insert leads; // LeadTrigger routes every lead with the rules plus round robin.

// Escalate the unanswered ones that are past the window, like the scheduled job would.
SpeedToLeadEscalationJob.escalate([
    SELECT Id, Name, OwnerId, Inbound_At__c, Lead_Channel__c, Assigned_Agent__r.Name, Assigned_Agent__r.User__c
    FROM Lead
    WHERE Company = 'Fictional Sample Data' AND First_Response_At__c = NULL AND Escalated__c = FALSE
    AND Inbound_At__c <= :now.addMinutes(-SpeedToLeadSettings.escalationMinutes())
    LIMIT 2
]);
System.debug('Loaded ' + agents.size() + ' sample agents and ' + leads.size() + ' sample leads (all fictional).');
