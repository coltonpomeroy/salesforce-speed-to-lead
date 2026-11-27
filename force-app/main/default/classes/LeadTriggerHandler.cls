/**
 * Lead trigger logic: stamp the inbound time, route new leads, and record the
 * first response when a rep moves the lead out of the unworked status.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadTriggerHandler {
    public static void beforeInsert(List<Lead> leads) {
        Datetime now = Datetime.now();
        for (Lead l : leads) {
            if (l.Inbound_At__c == null) {
                l.Inbound_At__c = now;
            }
        }
        if (SpeedToLeadSettings.routingEnabled()) {
            LeadRoutingService.route(leads);
        }
    }

    public static void beforeUpdate(List<Lead> leads, Map<Id, Lead> oldMap) {
        String unworked = SpeedToLeadSettings.unworkedStatus();
        Datetime now = Datetime.now();
        for (Lead l : leads) {
            Lead old = oldMap.get(l.Id);
            Boolean statusMoved = l.Status != old.Status && l.Status != unworked;
            if (statusMoved && l.First_Response_At__c == null) {
                l.First_Response_At__c = now;
            }
        }
    }
}
