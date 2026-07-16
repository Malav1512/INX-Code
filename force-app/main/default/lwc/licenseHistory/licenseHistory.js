import { LightningElement, track, wire } from 'lwc';
import getLicenseHistory from '@salesforce/apex/PartnerPortalLicenseController.getLicenseHistory';

export default class LicenseHistory extends LightningElement {
    @track licenses = [];
    @track filteredLicenses = [];
    @track activeTab = 'All';
    @track isLoading = true;
    @track error;

    @wire(getLicenseHistory)
    wiredLicenses({ error, data }) {
        this.isLoading = false;
        if (data) {
            this.licenses = data.map(lic => {
                // Map status to specific UI classes/labels
                let statusLabel = lic.status;
                let statusClass = 'status-badge';
                if (lic.status === 'Active') {
                    statusLabel = 'Active';
                    statusClass += ' status-active';
                } else if (lic.status === 'Expiring') {
                    statusLabel = 'Expiring Soon';
                    statusClass += ' status-expiring';
                } else if (lic.status === 'Expired') {
                    statusLabel = 'Expired';
                    statusClass += ' status-expired';
                }

                // Boolean flags for conditional UI rendering
                const isActiveOrExpiring = lic.status === 'Active' || lic.status === 'Expiring';
                const isExpiring = lic.status === 'Expiring';
                const daysClass = isExpiring ? 'days-val text-warning' : 'days-val text-success';

                return {
                    ...lic,
                    statusLabel,
                    statusClass,
                    isActiveOrExpiring,
                    daysClass
                };
            });
            this.filterLicenses();
        } else if (error) {
            console.error('Error fetching license history:', error);
            this.error = error;
            this.licenses = [];
            this.filteredLicenses = [];
        }
    }

    get allTabClass() { return this.activeTab === 'All' ? 'tab-pill active' : 'tab-pill'; }
    get activeTabClass() { return this.activeTab === 'Active' ? 'tab-pill active' : 'tab-pill'; }
    get expiringTabClass() { return this.activeTab === 'Expiring' ? 'tab-pill active' : 'tab-pill'; }
    get expiredTabClass() { return this.activeTab === 'Expired' ? 'tab-pill active' : 'tab-pill'; }

    get hasLicenses() {
        return this.filteredLicenses && this.filteredLicenses.length > 0;
    }

    handleTabClick(event) {
        this.activeTab = event.currentTarget.dataset.tab;
        this.filterLicenses();
    }

    filterLicenses() {
        if (this.activeTab === 'All') {
            this.filteredLicenses = this.licenses;
        } else {
            this.filteredLicenses = this.licenses.filter(lic => lic.status === this.activeTab);
        }
    }
}