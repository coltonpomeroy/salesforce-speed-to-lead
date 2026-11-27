/**
 * Bulk safe lead router.
 *  1. Rule based: the first active Lead_Routing_Rule__mdt (by Sort Order) whose
 *     channel, intent and postal prefix match picks a team.
 *  2. Round robin: inside that team (or across all active agents when no rule
 *     matches or the team is empty) the agent with the lowest assignment
 *     sequence gets the lead. Sequences are persisted so rotation survives
 *     across transactions, and agents are locked with FOR UPDATE.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadRoutingService {
    public static final String ROUND_ROBIN = 'Round Robin';

    @TestVisible
    private static List<Lead_Routing_Rule__mdt> testRules;

    public static void route(List<Lead> leads) {
        List<Lead> toRoute = new List<Lead>();
        for (Lead l : leads) {
            if (l.Assigned_Agent__c == null) {
                toRoute.add(l);
            }
        }
        if (toRoute.isEmpty()) {
            return;
        }

        List<Agent__c> agents = [
            SELECT Id, Name, Team__c, User__c, User__r.IsActive, Last_Assignment_Seq__c, Leads_Assigned__c
            FROM Agent__c
            WHERE Active__c = TRUE
            LIMIT 1000
            FOR UPDATE
        ];
        if (agents.isEmpty()) {
            return;
        }
        // FOR UPDATE does not allow ORDER BY, so sort the line in memory:
        // lowest sequence (blank first), then name.
        List<AgentSort> line = new List<AgentSort>();
        for (Agent__c a : agents) {
            line.add(new AgentSort(a));
        }
        line.sort();
        agents = new List<Agent__c>();
        for (AgentSort s : line) {
            agents.add(s.agent);
        }

        Decimal seq = 0;
        for (Agent__c a : agents) {
            if (a.Last_Assignment_Seq__c != null && a.Last_Assignment_Seq__c > seq) {
                seq = a.Last_Assignment_Seq__c;
            }
        }

        List<Lead_Routing_Rule__mdt> rules = loadRules();
        Map<Id, Agent__c> touched = new Map<Id, Agent__c>();
        Datetime now = Datetime.now();

        for (Lead l : toRoute) {
            Lead_Routing_Rule__mdt rule = findRule(l, rules);
            Agent__c pick = nextAgent(agents, rule == null ? null : rule.Team__c);
            if (rule != null && pick == null) {
                pick = nextAgent(agents, null);
            }
            seq += 1;
            pick.Last_Assignment_Seq__c = seq;
            pick.Last_Assigned_At__c = now;
            pick.Leads_Assigned__c = (pick.Leads_Assigned__c == null ? 0 : pick.Leads_Assigned__c) + 1;
            touched.put(pick.Id, pick);

            l.Assigned_Agent__c = pick.Id;
            l.Routed_By__c = rule == null ? ROUND_ROBIN : rule.DeveloperName;
            if (pick.User__c != null && pick.User__r != null && pick.User__r.IsActive) {
                l.OwnerId = pick.User__c;
            }
            // Move the agent to the back of the line for the rest of this batch.
            agents.remove(agents.indexOf(pick));
            agents.add(pick);
        }

        List<Agent__c> updates = new List<Agent__c>();
        for (Agent__c a : touched.values()) {
            updates.add(
                new Agent__c(
                    Id = a.Id,
                    Last_Assignment_Seq__c = a.Last_Assignment_Seq__c,
                    Last_Assigned_At__c = a.Last_Assigned_At__c,
                    Leads_Assigned__c = a.Leads_Assigned__c
                )
            );
        }
        update updates;
    }

    @TestVisible
    private static Agent__c nextAgent(List<Agent__c> orderedAgents, String team) {
        for (Agent__c a : orderedAgents) {
            if (team == null || a.Team__c == team) {
                return a;
            }
        }
        return null;
    }

    @TestVisible
    private static Lead_Routing_Rule__mdt findRule(Lead l, List<Lead_Routing_Rule__mdt> rules) {
        for (Lead_Routing_Rule__mdt r : rules) {
            if (matches(r.Channel__c, l.Lead_Channel__c) && matches(r.Intent__c, l.Lead_Intent__c) && prefixMatches(r.Postal_Code_Prefix__c, l.PostalCode)) {
                return r;
            }
        }
        return null;
    }

    private static Boolean matches(String criterion, String value) {
        return String.isBlank(criterion) || (value != null && criterion.equalsIgnoreCase(value));
    }

    private static Boolean prefixMatches(String prefix, String postalCode) {
        return String.isBlank(prefix) || (postalCode != null && postalCode.trim().startsWith(prefix.trim()));
    }

    private static List<Lead_Routing_Rule__mdt> loadRules() {
        List<Lead_Routing_Rule__mdt> source = testRules != null ? testRules : Lead_Routing_Rule__mdt.getAll().values();
        List<RuleSort> sortable = new List<RuleSort>();
        for (Lead_Routing_Rule__mdt r : source) {
            if (r.Active__c == true && String.isNotBlank(r.Team__c)) {
                sortable.add(new RuleSort(r));
            }
        }
        sortable.sort();
        List<Lead_Routing_Rule__mdt> result = new List<Lead_Routing_Rule__mdt>();
        for (RuleSort s : sortable) {
            result.add(s.rule);
        }
        return result;
    }

    private class RuleSort implements Comparable {
        Lead_Routing_Rule__mdt rule;
        public RuleSort(Lead_Routing_Rule__mdt rule) {
            this.rule = rule;
        }
        public Integer compareTo(Object other) {
            Decimal mine = rule.Sort_Order__c == null ? 9999 : rule.Sort_Order__c;
            Lead_Routing_Rule__mdt o = ((RuleSort) other).rule;
            Decimal theirs = o.Sort_Order__c == null ? 9999 : o.Sort_Order__c;
            if (mine == theirs) {
                return (rule.DeveloperName == null ? '' : rule.DeveloperName).compareTo(o.DeveloperName == null ? '' : o.DeveloperName);
            }
            return mine < theirs ? -1 : 1;
        }
    }

    private class AgentSort implements Comparable {
        Agent__c agent;
        public AgentSort(Agent__c agent) {
            this.agent = agent;
        }
        public Integer compareTo(Object other) {
            Agent__c o = ((AgentSort) other).agent;
            if (agent.Last_Assignment_Seq__c != o.Last_Assignment_Seq__c) {
                if (agent.Last_Assignment_Seq__c == null) {
                    return -1;
                }
                if (o.Last_Assignment_Seq__c == null) {
                    return 1;
                }
                return agent.Last_Assignment_Seq__c < o.Last_Assignment_Seq__c ? -1 : 1;
            }
            return agent.Name.compareTo(o.Name);
        }
    }
}
