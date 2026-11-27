/**
 * The first call, email or other activity logged against a lead counts as the
 * first response. Escalation tasks created by this app are ignored.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class TaskTriggerHandler {
    public static void afterInsert(List<Task> tasks) {
        Map<Id, Datetime> earliest = new Map<Id, Datetime>();
        for (Task t : tasks) {
            if (t.WhoId == null || t.WhoId.getSObjectType() != Lead.SObjectType) {
                continue;
            }
            if (t.Subject != null && t.Subject.startsWith(SpeedToLeadEscalationJob.TASK_SUBJECT_PREFIX)) {
                continue;
            }
            Datetime stamp = t.CreatedDate == null ? Datetime.now() : t.CreatedDate;
            if (!earliest.containsKey(t.WhoId) || stamp < earliest.get(t.WhoId)) {
                earliest.put(t.WhoId, stamp);
            }
        }
        if (earliest.isEmpty()) {
            return;
        }
        List<Lead> updates = new List<Lead>();
        for (Lead l : [SELECT Id FROM Lead WHERE Id IN :earliest.keySet() AND First_Response_At__c = NULL AND IsConverted = FALSE]) {
            updates.add(new Lead(Id = l.Id, First_Response_At__c = earliest.get(l.Id)));
        }
        if (!updates.isEmpty()) {
            update updates;
        }
    }
}
