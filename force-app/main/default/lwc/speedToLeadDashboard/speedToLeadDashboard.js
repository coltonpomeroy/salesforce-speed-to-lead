import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getDashboard from '@salesforce/apex/SpeedToLeadDashboardController.getDashboard';

const RANGE_OPTIONS = [
    { label: 'Last 7 days', value: '7' },
    { label: 'Last 30 days', value: '30' },
    { label: 'Last 90 days', value: '90' }
];

function fmtMinutes(value) {
    if (value === null || value === undefined) {
        return 'n/a';
    }
    if (value >= 120) {
        return `${(value / 60).toFixed(1)} h`;
    }
    return `${Number(value).toFixed(1)} min`;
}

function toRows(stats, fastMinutes) {
    const list = stats || [];
    const worst = Math.max(1, ...list.map((s) => s.medianMinutes || 0));
    return list.map((s) => {
        const median = s.medianMinutes;
        const width = median === null || median === undefined ? 0 : Math.max(3, Math.round((median / worst) * 100));
        let tone = 'bar bar_slow';
        if (median !== null && median !== undefined && median <= fastMinutes) {
            tone = 'bar bar_fast';
        } else if (median !== null && median !== undefined && median <= fastMinutes * 3) {
            tone = 'bar bar_ok';
        }
        return {
            ...s,
            key: s.label,
            medianText: fmtMinutes(median),
            avgText: fmtMinutes(s.avgMinutes),
            pctFastText: `${s.pctFast || 0}%`,
            barClass: tone,
            barStyle: `width:${width}%`
        };
    });
}

export default class SpeedToLeadDashboard extends NavigationMixin(LightningElement) {
    rangeOptions = RANGE_OPTIONS;
    range = '30';
    data;
    error;
    wiredResult;

    @wire(getDashboard, { days: '$days' })
    wiredDashboard(result) {
        this.wiredResult = result;
        if (result.data) {
            this.data = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.error = result.error;
            this.data = undefined;
        }
    }

    get days() {
        return parseInt(this.range, 10);
    }

    get loading() {
        return !this.data && !this.error;
    }

    get errorMessage() {
        const body = this.error && this.error.body;
        return (body && body.message) || 'Could not load the dashboard.';
    }

    get fastMinutes() {
        return this.data ? this.data.fastMinutes : 5;
    }

    get kpis() {
        if (!this.data) {
            return [];
        }
        const s = this.data.summary;
        return [
            { key: 'median', label: 'Median first response', value: fmtMinutes(s.medianMinutes) },
            { key: 'fast', label: `Answered in ${this.data.fastMinutes} min or less`, value: `${s.pctFast || 0}%` },
            { key: 'leads', label: 'Inbound leads', value: String(s.leads) },
            { key: 'responded', label: 'Responded', value: `${s.pctResponded || 0}%` },
            { key: 'escalated', label: `Escalated after ${this.data.escalationMinutes} min`, value: String(s.escalated) }
        ];
    }

    get agentRows() {
        return this.data ? toRows(this.data.byAgent, this.fastMinutes) : [];
    }

    get channelRows() {
        return this.data ? toRows(this.data.byChannel, this.fastMinutes) : [];
    }

    get hasLeads() {
        return this.data && this.data.summary.leads > 0;
    }

    get waitingRows() {
        if (!this.data) {
            return [];
        }
        return this.data.waiting.map((w) => ({
            ...w,
            waitText: fmtMinutes(w.minutesWaiting),
            badgeClass: w.escalated ? 'slds-badge slds-theme_error' : 'slds-badge slds-theme_warning',
            badgeText: w.escalated ? 'Escalated' : 'Waiting'
        }));
    }

    get hasWaiting() {
        return this.waitingRows.length > 0;
    }

    handleRange(event) {
        this.range = event.detail.value;
    }

    handleRefresh() {
        return refreshApex(this.wiredResult);
    }

    handleOpenLead(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.currentTarget.dataset.id, objectApiName: 'Lead', actionName: 'view' }
        });
    }
}
