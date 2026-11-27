/**
 * Finds leads that nobody has answered inside the configured window and
 * escalates them: flags the lead, creates a high priority task, and sends a
 * bell notification to the assigned agent (or the lead owner).
 * Schedule with SpeedToLeadEscalationJob.scheduleEveryFiveMinutes().
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class SpeedToLeadEscalationJob implements Schedulable, Database.Batchable<SObject> {
    public static final String TASK_SUBJECT_PREFIX = 'Speed to Lead escalation';
    public static final Integer MAX_NOTIFICATIONS_PER_RUN = 100;
    public static final String JOB_NAME_PREFIX = 'Speed to Lead escalation ';
    @TestVisible
    private static String jobNamePrefix = JOB_NAME_PREFIX;

    public void execute(SchedulableContext ctx) {
        Database.executeBatch(new SpeedToLeadEscalationJob(), 200);
    }

    public Database.QueryLocator start(Database.BatchableContext ctx) {
        Datetime cutoff = Datetime.now().addMinutes(-SpeedToLeadSettings.escalationMinutes());
        if (!SpeedToLeadSettings.escalationEnabled()) {
            cutoff = Datetime.newInstance(1900, 1, 1);
        }
        return Database.getQueryLocator(
            [
                SELECT Id, Name, OwnerId, Inbound_At__c, Lead_Channel__c, Assigned_Agent__r.Name, Assigned_Agent__r.User__c
                FROM Lead
                WHERE IsConverted = FALSE AND First_Response_At__c = NULL AND Escalated__c = FALSE AND Inbound_At__c <= :cutoff
            ]
        );
    }

    public void execute(Database.BatchableContext ctx, List<Lead> scope) {
        escalate(scope);
    }

    public void finish(Database.BatchableContext ctx) {
    }

    public static void escalate(List<Lead> leads) {
        if (leads.isEmpty()) {
            return;
        }
        Datetime now = Datetime.now();
        List<Lead> leadUpdates = new List<Lead>();
        List<Task> tasks = new List<Task>();
        Map<Id, Id> recipientByLead = new Map<Id, Id>();

        for (Lead l : leads) {
            Id recipient = l.Assigned_Agent__r != null && l.Assigned_Agent__r.User__c != null ? l.Assigned_Agent__r.User__c : l.OwnerId;
            if (recipient == null || recipient.getSObjectType() != User.SObjectType) {
                recipient = UserInfo.getUserId();
            }
            recipientByLead.put(l.Id, recipient);
            Integer waited = l.Inbound_At__c == null ? null : ((now.getTime() - l.Inbound_At__c.getTime()) / 60000).intValue();
            leadUpdates.add(new Lead(Id = l.Id, Escalated__c = true, Escalated_At__c = now));
            tasks.add(
                new Task(
                    WhoId = l.Id,
                    OwnerId = recipient,
                    Subject = TASK_SUBJECT_PREFIX + ': ' + l.Name,
                    Description = 'No response after ' + waited + ' minutes. Channel: ' + l.Lead_Channel__c + '. Call this lead now.',
                    Priority = 'High',
                    Status = 'Not Started',
                    ActivityDate = Date.today()
                )
            );
        }
        update leadUpdates;
        insert tasks;
        notify(leads, recipientByLead);
    }

    private static void notify(List<Lead> leads, Map<Id, Id> recipientByLead) {
        List<CustomNotificationType> types = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Speed_To_Lead_Escalation' LIMIT 1];
        if (types.isEmpty()) {
            return;
        }
        Integer sent = 0;
        for (Lead l : leads) {
            if (sent >= MAX_NOTIFICATIONS_PER_RUN) {
                break;
            }
            sent++;
            Messaging.CustomNotification n = new Messaging.CustomNotification();
            n.setNotificationTypeId(types[0].Id);
            n.setTargetId(l.Id);
            n.setTitle('Lead waiting: ' + l.Name);
            n.setBody('Nobody has responded yet. Open the lead and call now.');
            try {
                n.send(new Set<String>{ String.valueOf(recipientByLead.get(l.Id)) });
            } catch (Exception e) {
                System.debug(LoggingLevel.WARN, 'Notification failed: ' + e.getMessage());
            }
        }
    }

    /** Schedules the job every five minutes (12 cron entries). Returns job ids. */
    public static List<Id> scheduleEveryFiveMinutes() {
        List<Id> ids = new List<Id>();
        for (Integer minute = 0; minute < 60; minute += 5) {
            String suffix = String.valueOf(minute).leftPad(2, '0');
            ids.add(System.schedule(jobNamePrefix + ':' + suffix, '0 ' + minute + ' * * * ?', new SpeedToLeadEscalationJob()));
        }
        return ids;
    }
}
