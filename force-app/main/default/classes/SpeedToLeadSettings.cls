/**
 * Reads the Default Speed_To_Lead_Setting__mdt record and falls back to safe
 * defaults when it is missing. Tests can inject values through the override.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class SpeedToLeadSettings {
    public static final Integer DEFAULT_ESCALATION_MINUTES = 10;
    public static final Integer DEFAULT_FAST_MINUTES = 5;
    public static final String DEFAULT_UNWORKED_STATUS = 'Open - Not Contacted';

    @TestVisible
    private static Speed_To_Lead_Setting__mdt testOverride;
    private static Speed_To_Lead_Setting__mdt cached;

    public static Speed_To_Lead_Setting__mdt get() {
        if (testOverride != null) {
            return testOverride;
        }
        if (cached == null) {
            cached = Speed_To_Lead_Setting__mdt.getInstance('Default');
            if (cached == null) {
                cached = new Speed_To_Lead_Setting__mdt(
                    Escalation_Minutes__c = DEFAULT_ESCALATION_MINUTES,
                    Fast_Response_Minutes__c = DEFAULT_FAST_MINUTES,
                    Routing_Enabled__c = true,
                    Escalation_Enabled__c = true,
                    Unworked_Status__c = DEFAULT_UNWORKED_STATUS
                );
            }
        }
        return cached;
    }

    public static Integer escalationMinutes() {
        Decimal value = get().Escalation_Minutes__c;
        return value == null || value <= 0 ? DEFAULT_ESCALATION_MINUTES : value.intValue();
    }

    public static Integer fastResponseMinutes() {
        Decimal value = get().Fast_Response_Minutes__c;
        return value == null || value <= 0 ? DEFAULT_FAST_MINUTES : value.intValue();
    }

    public static Boolean routingEnabled() {
        return get().Routing_Enabled__c == true;
    }

    public static Boolean escalationEnabled() {
        return get().Escalation_Enabled__c == true;
    }

    public static String unworkedStatus() {
        String value = get().Unworked_Status__c;
        return String.isBlank(value) ? DEFAULT_UNWORKED_STATUS : value;
    }
}
