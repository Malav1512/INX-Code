import { LightningElement, wire, track } from 'lwc';
import getSalesTargets from '@salesforce/apex/SalesTargetsController.getSalesTargets';

const METRICS = [
    { key: 'Quarter_1__c',       label: 'Quarter 1',      isTarget: true  },
    { key: 'Q1_Achievement__c',  label: 'Q1 Achievement', isTarget: false },
    { key: 'Quarter_2__c',       label: 'Quarter 2',      isTarget: true  },
    { key: 'Q2_Achievement__c',  label: 'Q2 Achievement', isTarget: false },
    { key: 'Quarter_3__c',       label: 'Quarter 3',      isTarget: true  },
    { key: 'Q3_Achievement__c',  label: 'Q3 Achievement', isTarget: false },
    { key: 'Quarter_4__c',       label: 'Quarter 4',      isTarget: true  },
    { key: 'Q4_Achievement__c',  label: 'Q4 Achievement', isTarget: false },
    { key: 'Annual_Target__c',   label: 'Annual Target',  isTarget: true  },
    { key: 'Annual_Achieved__c', label: 'Annual Achieved',isTarget: false },
];

export default class SalesTargetsTable extends LightningElement {
    @track repColumns = [];
    @track metricRows = [];
    @track isLoading = true;
    @track error = null;
    @track lastRefreshed = '';

    @wire(getSalesTargets)
    wiredData({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.error = null;
            this.buildTable(data);
            this.lastRefreshed = 'Last refreshed: ' + new Date().toLocaleString('en-US', {
                day: '2-digit', month: 'short', year: 'numeric',
                hour: '2-digit', minute: '2-digit'
            });
        } else if (error) {
            this.error = error && error.body ? error.body.message : 'Error loading data.';
        }
    }

    buildTable(records) {
        this.repColumns = records.map(rec => ({
            id: rec.Id,
            name: rec.Sales_Reps__r ? rec.Sales_Reps__r.Name : 'Unknown'
        }));

        this.metricRows = METRICS.map((metric, mIdx) => {
            const cells = records.map((rec, rIdx) => {
                const raw = rec[metric.key] || 0;
                return {
                    key: 'c-' + mIdx + '-' + rIdx,
                    formatted: this.formatCurrency(raw),
                    cellClass: metric.isTarget ? 'td-data td-target' : 'td-data td-achievement'
                };
            });

            const total = records.reduce((sum, rec) => sum + (rec[metric.key] || 0), 0);

            return {
                key: 'r-' + mIdx,
                totalKey: 't-' + mIdx,
                label: metric.label,
                rowClass: metric.isTarget ? 'row-target' : 'row-achievement',
                labelClass: metric.isTarget ? 'td-label td-label-target' : 'td-label td-label-achievement',
                totalClass: metric.isTarget ? 'td-total td-total-target' : 'td-total td-total-achievement',
                cells: cells,
                total: this.formatCurrency(total)
            };
        });
    }

    formatCurrency(value) {
        if (!value || value === 0) return '-';
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            minimumFractionDigits: 0,
            maximumFractionDigits: 0
        }).format(value);
    }

    get hasData() {
        return !this.isLoading && !this.error && this.repColumns.length > 0;
    }

    get hasError() {
        return !this.isLoading && !!this.error;
    }
}