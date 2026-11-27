import { createElement } from 'lwc';
import SpeedToLeadPanel from 'c/speedToLeadPanel';
import { getRecord } from 'lightning/uiRecordApi';

const flush = () => Promise.resolve();
const record = (minutes, escalated, first) => ({
    fields: {
        Minutes_To_Respond__c: { value: minutes },
        Escalated__c: { value: escalated },
        First_Response_At__c: { value: first }
    }
});

describe('c-speed-to-lead-panel', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it.each([
        [record(3, false, '2026-11-26T10:00:00Z'), 'Answered in 3 min', 'slds-theme_success'],
        [record(40, false, '2026-11-26T10:00:00Z'), 'Answered in 40 min', 'slds-badge'],
        [record(null, false, null), 'Waiting for first response', 'slds-theme_warning'],
        [record(null, true, null), 'Escalated, still waiting', 'slds-theme_error']
    ])('shows the right badge', async (data, text, cls) => {
        const el = createElement('c-speed-to-lead-panel', { is: SpeedToLeadPanel });
        el.recordId = '00Q000000000001AAA';
        document.body.appendChild(el);
        getRecord.emit(data);
        await flush();
        const badge = el.shadowRoot.querySelector('.slds-badge');
        expect(badge.textContent).toBe(text);
        expect(badge.className).toContain(cls);
        expect(el.shadowRoot.querySelectorAll('lightning-output-field').length).toBe(9);
    });
});
