import { LightningElement, wire, track } from 'lwc';
import getPortalDashboardAlerts from '@salesforce/apex/PartnerPortalDashboardController.getPortalDashboardAlerts';

export default class DashboardAlerts extends LightningElement {
    @track alerts = [];
    @track isLoading = true;

    @wire(getPortalDashboardAlerts)
    wiredAlerts({ error, data }) {
        this.isLoading = true;
        if (data) {
            this.alerts = data.map(item => ({
                id: item.id,
                title: item.title,
                time: item.timeAgo,
                severity: item.severity,
                icon: item.icon,
                containerClass: item.containerClass,
                badgeClass: item.badgeClass
            }));
            this.isLoading = false;
        } else if (error) {
            console.error('Error fetching dashboard alerts: ', error);
            this.isLoading = false;
        }
    }

    get hasAlerts() {
        return this.alerts && this.alerts.length > 0;
    }
}
