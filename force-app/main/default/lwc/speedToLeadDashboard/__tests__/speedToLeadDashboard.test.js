import { createElement } from 'lwc';
import SpeedToLeadDashboard from 'c/speedToLeadDashboard';
import getDashboard from '@salesforce/apex/SpeedToLeadDashboardController.getDashboard';

jest.mock(
    '@salesforce/apex/SpeedToLeadDashboardController.getDashboard',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

// Fictional sample payload.
const SAMPLE = {
    days: 30,
    fastMinutes: 5,
    escalationMinutes: 10,
    summary: { label: 'All leads', leads: 3, responded: 2, fast: 1, escalated: 1, avgMinutes: 11.5, medianMinutes: 11.5, pctFast: 50, pctResponded: 66.7 },
    byAgent: [
        { label: 'Sample Agent Avery', leads: 2, responded: 2, fast: 1, escalated: 0, avgMinutes: 11.5, medianMinutes: 11.5, pctFast: 50 },
        { label: 'Unassigned', leads: 1, responded: 0, fast: 0, escalated: 1, avgMinutes: null, medianMinutes: null, pctFast: 0 }
    ],
    byChannel: [{ label: 'Portal', leads: 3, responded: 2, fast: 1, escalated: 1, avgMinutes: 11.5, medianMinutes: 3, pctFast: 50 }],
    waiting: [{ id: '00Q000000000001AAA', name: 'Sample Lead 01', channel: 'Portal', agent: 'Unassigned', minutesWaiting: 130, escalated: true }]
};

const flush = () => Promise.resolve();

describe('c-speed-to-lead-dashboard', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders KPIs, bars and waiting leads', async () => {
        const el = createElement('c-speed-to-lead-dashboard', { is: SpeedToLeadDashboard });
        document.body.appendChild(el);
        getDashboard.emit(SAMPLE);
        await flush();

        const kpis = el.shadowRoot.querySelectorAll('.kpi_value');
        expect(kpis.length).toBe(5);
        expect(kpis[0].textContent).toBe('11.5 min');
        expect(el.shadowRoot.querySelectorAll('.row').length).toBe(3);
        expect(el.shadowRoot.querySelector('.bar_fast')).not.toBeNull();
        expect(el.shadowRoot.querySelector('.bar_ok')).not.toBeNull();
        const cells = el.shadowRoot.querySelectorAll('tbody td');
        expect(cells[0].textContent).toBe('Sample Lead 01');
        expect(cells[3].textContent).toBe('2.2 h');
        expect(cells[4].textContent).toBe('Escalated');
    });

    it('shows an empty state', async () => {
        const el = createElement('c-speed-to-lead-dashboard', { is: SpeedToLeadDashboard });
        document.body.appendChild(el);
        getDashboard.emit({ ...SAMPLE, summary: { ...SAMPLE.summary, leads: 0 }, byAgent: [], byChannel: [], waiting: [] });
        await flush();
        expect(el.shadowRoot.textContent).toContain('No inbound leads in this window yet.');
        expect(el.shadowRoot.textContent).toContain('Every lead in this window has a response.');
    });

    it('shows an error', async () => {
        const el = createElement('c-speed-to-lead-dashboard', { is: SpeedToLeadDashboard });
        document.body.appendChild(el);
        getDashboard.error({ message: 'Boom' });
        await flush();
        expect(el.shadowRoot.querySelector('.slds-text-color_error')).not.toBeNull();
    });
});
