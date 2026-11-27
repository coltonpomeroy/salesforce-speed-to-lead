import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import MINUTES from '@salesforce/schema/Lead.Minutes_To_Respond__c';
import ESCALATED from '@salesforce/schema/Lead.Escalated__c';
import FIRST_RESPONSE from '@salesforce/schema/Lead.First_Response_At__c';

export default class SpeedToLeadPanel extends LightningElement {
    @api recordId;
    fields = [
        'Lead_Channel__c',
        'Lead_Intent__c',
        'Assigned_Agent__c',
        'Routed_By__c',
        'Inbound_At__c',
        'First_Response_At__c',
        'Minutes_To_Respond__c',
        'Escalated__c',
        'Escalated_At__c'
    ];

    @wire(getRecord, { recordId: '$recordId', fields: [MINUTES, ESCALATED, FIRST_RESPONSE] })
    record;

    get badge() {
        const data = this.record && this.record.data;
        if (!data) {
            return null;
        }
        const minutes = getFieldValue(data, MINUTES);
        if (getFieldValue(data, ESCALATED) && !getFieldValue(data, FIRST_RESPONSE)) {
            return { text: 'Escalated, still waiting', cls: 'slds-badge slds-theme_error' };
        }
        if (minutes === null || minutes === undefined) {
            return { text: 'Waiting for first response', cls: 'slds-badge slds-theme_warning' };
        }
        if (minutes <= 5) {
            return { text: `Answered in ${minutes} min`, cls: 'slds-badge slds-theme_success' };
        }
        return { text: `Answered in ${minutes} min`, cls: 'slds-badge' };
    }
}
