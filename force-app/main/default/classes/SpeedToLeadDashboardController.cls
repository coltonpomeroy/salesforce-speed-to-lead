/**
 * Data for the speedToLeadDashboard LWC: headline numbers, response times by
 * agent and by channel (average and median), and the leads waiting right now.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class SpeedToLeadDashboardController {
    public static final Integer MAX_ROWS = 20000;
    public static final String UNASSIGNED = 'Unassigned';
    public static final String UNKNOWN_CHANNEL = 'Unknown';

    public class Dashboard {
        @AuraEnabled
        public Integer days;
        @AuraEnabled
        public Integer fastMinutes;
        @AuraEnabled
        public Integer escalationMinutes;
        @AuraEnabled
        public Stat summary;
        @AuraEnabled
        public List<Stat> byAgent = new List<Stat>();
        @AuraEnabled
        public List<Stat> byChannel = new List<Stat>();
        @AuraEnabled
        public List<WaitingLead> waiting = new List<WaitingLead>();
    }

    public class Stat {
        @AuraEnabled
        public String label;
        @AuraEnabled
        public Integer leads = 0;
        @AuraEnabled
        public Integer responded = 0;
        @AuraEnabled
        public Integer fast = 0;
        @AuraEnabled
        public Integer escalated = 0;
        @AuraEnabled
        public Decimal avgMinutes;
        @AuraEnabled
        public Decimal medianMinutes;
        @AuraEnabled
        public Decimal pctFast;
        @AuraEnabled
        public Decimal pctResponded;
        List<Decimal> samples = new List<Decimal>();

        public Stat(String label) {
            this.label = label;
        }

        public void add(Lead l, Integer fastMinutes) {
            leads++;
            if (l.Escalated__c) {
                escalated++;
            }
            if (l.Minutes_To_Respond__c != null) {
                responded++;
                samples.add(l.Minutes_To_Respond__c);
                if (l.Minutes_To_Respond__c <= fastMinutes) {
                    fast++;
                }
            }
        }

        public void finish() {
            pctResponded = leads == 0 ? 0 : (100.0 * responded / leads).setScale(1);
            pctFast = responded == 0 ? 0 : (100.0 * fast / responded).setScale(1);
            if (samples.isEmpty()) {
                return;
            }
            samples.sort();
            Decimal total = 0;
            for (Decimal d : samples) {
                total += d;
            }
            avgMinutes = (total / samples.size()).setScale(1);
            Integer mid = samples.size() / 2;
            medianMinutes = Math.mod(samples.size(), 2) == 1 ? samples[mid] : ((samples[mid - 1] + samples[mid]) / 2).setScale(1);
        }
    }

    public class WaitingLead {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String channel;
        @AuraEnabled
        public String agent;
        @AuraEnabled
        public Integer minutesWaiting;
        @AuraEnabled
        public Boolean escalated;
    }

    @AuraEnabled(cacheable=true)
    public static Dashboard getDashboard(Integer days) {
        Integer window = days == null || days <= 0 ? 30 : Math.min(days, 365);
        Datetime since = Datetime.now().addDays(-window);
        Integer fastMinutes = SpeedToLeadSettings.fastResponseMinutes();

        Dashboard d = new Dashboard();
        d.days = window;
        d.fastMinutes = fastMinutes;
        d.escalationMinutes = SpeedToLeadSettings.escalationMinutes();
        d.summary = new Stat('All leads');

        Integer maxRows = MAX_ROWS;
        Map<String, Stat> agents = new Map<String, Stat>();
        Map<String, Stat> channels = new Map<String, Stat>();
        Map<String, Object> binds = new Map<String, Object>{ 'sinceTime' => since, 'maxRows' => maxRows };
        List<Lead> recent = Database.queryWithBinds(
            'SELECT Id, Lead_Channel__c, Minutes_To_Respond__c, Escalated__c, Assigned_Agent__r.Name FROM Lead ' +
            'WHERE Inbound_At__c >= :sinceTime ORDER BY Inbound_At__c DESC LIMIT :maxRows',
            binds,
            AccessLevel.USER_MODE
        );
        for (Lead l : recent) {
            d.summary.add(l, fastMinutes);
            String agent = l.Assigned_Agent__r == null ? UNASSIGNED : l.Assigned_Agent__r.Name;
            String channel = String.isBlank(l.Lead_Channel__c) ? UNKNOWN_CHANNEL : l.Lead_Channel__c;
            if (!agents.containsKey(agent)) {
                agents.put(agent, new Stat(agent));
            }
            if (!channels.containsKey(channel)) {
                channels.put(channel, new Stat(channel));
            }
            agents.get(agent).add(l, fastMinutes);
            channels.get(channel).add(l, fastMinutes);
        }
        d.summary.finish();
        d.byAgent = finishAll(agents.values());
        d.byChannel = finishAll(channels.values());

        Datetime now = Datetime.now();
        List<Lead> waitingLeads = Database.queryWithBinds(
            'SELECT Id, Name, Lead_Channel__c, Inbound_At__c, Escalated__c, Assigned_Agent__r.Name FROM Lead ' +
            'WHERE First_Response_At__c = NULL AND IsConverted = FALSE AND Inbound_At__c >= :sinceTime ORDER BY Inbound_At__c ASC LIMIT 10',
            binds,
            AccessLevel.USER_MODE
        );
        for (Lead l : waitingLeads) {
            WaitingLead w = new WaitingLead();
            w.id = l.Id;
            w.name = l.Name;
            w.channel = l.Lead_Channel__c;
            w.agent = l.Assigned_Agent__r == null ? UNASSIGNED : l.Assigned_Agent__r.Name;
            w.minutesWaiting = ((now.getTime() - l.Inbound_At__c.getTime()) / 60000).intValue();
            w.escalated = l.Escalated__c;
            d.waiting.add(w);
        }
        return d;
    }

    private static List<Stat> finishAll(List<Stat> stats) {
        List<StatSort> sortable = new List<StatSort>();
        for (Stat s : stats) {
            s.finish();
            sortable.add(new StatSort(s));
        }
        sortable.sort();
        List<Stat> result = new List<Stat>();
        for (StatSort s : sortable) {
            result.add(s.stat);
        }
        return result;
    }

    /** Fastest median first; groups with no responses go last. */
    private class StatSort implements Comparable {
        Stat stat;
        public StatSort(Stat stat) {
            this.stat = stat;
        }
        public Integer compareTo(Object other) {
            Stat o = ((StatSort) other).stat;
            if (stat.medianMinutes == o.medianMinutes) {
                return stat.label.compareTo(o.label);
            }
            if (stat.medianMinutes == null) {
                return 1;
            }
            if (o.medianMinutes == null) {
                return -1;
            }
            return stat.medianMinutes < o.medianMinutes ? -1 : 1;
        }
    }
}
