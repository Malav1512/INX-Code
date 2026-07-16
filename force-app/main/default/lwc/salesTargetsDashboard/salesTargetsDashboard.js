import { LightningElement, wire, track } from 'lwc';
import getSalesTargets from '@salesforce/apex/SalesTargetsController.getSalesTargets';

const METRICS = [
    { key: 'Quarter_1__c',       label: 'Quarter 1',       targetKey: 'Quarter_1__c',  achievedKey: 'Q1_Achievement__c'  },
    { key: 'Q1_Achievement__c',  label: 'Q1 Achievement',  targetKey: null,             achievedKey: null                 },
    { key: 'Quarter_2__c',       label: 'Quarter 2',       targetKey: 'Quarter_2__c',  achievedKey: 'Q2_Achievement__c'  },
    { key: 'Q2_Achievement__c',  label: 'Q2 Achievement',  targetKey: null,             achievedKey: null                 },
    { key: 'Quarter_3__c',       label: 'Quarter 3',       targetKey: 'Quarter_3__c',  achievedKey: 'Q3_Achievement__c'  },
    { key: 'Q3_Achievement__c',  label: 'Q3 Achievement',  targetKey: null,             achievedKey: null                 },
    { key: 'Quarter_4__c',       label: 'Quarter 4',       targetKey: 'Quarter_4__c',  achievedKey: 'Q4_Achievement__c'  },
    { key: 'Q4_Achievement__c',  label: 'Q4 Achievement',  targetKey: null,             achievedKey: null                 },
    { key: 'Annual_Target__c',   label: 'Annual Target',   targetKey: null,             achievedKey: null                 },
    { key: 'Annual_Achieved__c', label: 'Annual Achieved', targetKey: null,             achievedKey: null                 },
];

// Quarter rows shown in the restructured filtered view
const QUARTER_ROWS = [
    { label: 'Q1', targetKey: 'Quarter_1__c', achievedKey: 'Q1_Achievement__c' },
    { label: 'Q2', targetKey: 'Quarter_2__c', achievedKey: 'Q2_Achievement__c' },
    { label: 'Q3', targetKey: 'Quarter_3__c', achievedKey: 'Q3_Achievement__c' },
    { label: 'Q4', targetKey: 'Quarter_4__c', achievedKey: 'Q4_Achievement__c' },
];

export default class SalesTargetsTable extends LightningElement {
    @track allColumns = [];
    @track allMetricRows = [];
    @track repOptions = [];
    @track selectedRep = '';
    @track isLoading = true;
    @track error = null;

    _records = [];

    @wire(getSalesTargets)
    wiredData({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.error = null;
            this._records = data;
            this.buildTable(data);
        } else if (error) {
            this.error = error && error.body ? error.body.message : 'Error loading data.';
        }
    }

    buildTable(records) {
        this.allColumns = records.map(rec => ({
            id: rec.Id,
            name: rec.Sales_Reps__r ? rec.Sales_Reps__r.Name : 'Unknown'
        }));

        this.repOptions = this.allColumns
            .slice()
            .sort((a, b) => a.name.localeCompare(b.name))
            .map(col => ({ value: col.id, label: 'equals ' + col.name }));

        this.allMetricRows = METRICS.map((metric, mIdx) => {
            const cells = records.map((rec, rIdx) => ({
                key: 'c-' + mIdx + '-' + rIdx,
                colId: rec.Id,
                formatted: this.formatCurrency(rec[metric.key] || 0)
            }));
            return {
                key: 'r-' + mIdx,
                label: metric.label,
                targetKey: metric.targetKey,
                achievedKey: metric.achievedKey,
                cells: cells
            };
        });
    }

    handleRepFilter(event) {
        this.selectedRep = event.target.value;
    }

    get visibleColumns() {
        if (!this.selectedRep) return this.allColumns;
        return this.allColumns.filter(col => col.id === this.selectedRep);
    }

    // True only when a single rep is selected — switches to restructured view
    get showFilteredView() {
        return !!this.selectedRep;
    }

    // Rep name for the filtered view header
    get selectedRepName() {
        if (!this.selectedRep) return '';
        const col = this.allColumns.find(c => c.id === this.selectedRep);
        return col ? col.name : '';
    }

    // Quarter rows for the restructured filtered view
    get quarterRows() {
        if (!this.selectedRep) return [];
        const rec = this._records.find(r => r.Id === this.selectedRep);
        if (!rec) return [];

        return QUARTER_ROWS.map((q, idx) => {
            const target = rec[q.targetKey] || 0;
            const achieved = rec[q.achievedKey] || 0;

            let pctValue, pctClass;
            if (target === 0) {
                pctValue = '0%';
                pctClass = 'td-pct td-pct-zero';
            } else {
                const val = (achieved / target) * 100;
                pctValue = (val % 1 === 0 ? val.toFixed(0) : val.toFixed(2)) + '%';
                pctClass = val >= 100 ? 'td-pct td-pct-full' : 'td-pct td-pct-partial';
            }

            return {
                key: 'qr-' + idx,
                label: q.label,
                target: this.formatCurrency(target),
                achievement: this.formatCurrency(achieved),
                pct: pctValue,
                pctClass: pctClass
            };
        });
    }

    // Annual summary row for the filtered view (Option A — appended below Q4)
    get annualRow() {
        if (!this.selectedRep) return null;
        const rec = this._records.find(r => r.Id === this.selectedRep);
        if (!rec) return null;

        const target = rec.Annual_Target__c || 0;
        const achieved = rec.Annual_Achieved__c || 0;

        let pctValue, pctClass;
        if (target === 0) {
            pctValue = '0%';
            pctClass = 'td-pct td-pct-zero';
        } else {
            const val = (achieved / target) * 100;
            pctValue = (val % 1 === 0 ? val.toFixed(0) : val.toFixed(2)) + '%';
            pctClass = val >= 100 ? 'td-pct td-pct-full' : 'td-pct td-pct-partial';
        }

        return {
            target: this.formatCurrency(target),
            achievement: this.formatCurrency(achieved),
            pct: pctValue,
            pctClass: pctClass
        };
    }

    // Annual percentage row — one cell per visible rep (used in the "All" view)
    get percentageRow() {
        const visibleIds = new Set(this.visibleColumns.map(c => c.id));
        return this._records
            .filter(rec => visibleIds.has(rec.Id))
            .map((rec, rIdx) => {
                const target = rec.Annual_Target__c || 0;
                const achieved = rec.Annual_Achieved__c || 0;
                let pct, cssClass;
                if (target === 0) {
                    pct = '0%';
                    cssClass = 'td-pct td-pct-zero';
                } else {
                    const val = (achieved / target) * 100;
                    pct = (val % 1 === 0 ? val.toFixed(0) : val.toFixed(1)) + '%';
                    cssClass = val >= 100 ? 'td-pct td-pct-full' : 'td-pct td-pct-partial';
                }
                return { key: 'pct-' + rIdx, value: pct, cellClass: cssClass };
            });
    }

    get metricRows() {
        const visibleIds = new Set(this.visibleColumns.map(c => c.id));
        return this.allMetricRows.map((row) => ({
            key: row.key,
            label: row.label,
            visibleCells: row.cells.filter(cell => visibleIds.has(cell.colId))
        }));
    }

    get filteredCount() {
        return this.visibleColumns.length;
    }

    get hasData() {
        return !this.isLoading && !this.error && this.allColumns.length > 0;
    }

    get hasError() {
        return !this.isLoading && !!this.error;
    }

    formatCurrency(value) {
        if (!value || value === 0) return 'USD 0.00';
        return 'USD ' + new Intl.NumberFormat('en-US', {
            minimumFractionDigits: 2,
            maximumFractionDigits: 2
        }).format(value);
    }
}