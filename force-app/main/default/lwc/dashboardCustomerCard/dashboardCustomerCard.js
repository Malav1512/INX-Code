import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import customerBuildingIcon from '@salesforce/resourceUrl/customerBuildingIcon';
import customerLocationIcon from '@salesforce/resourceUrl/customerLocationIcon';
import customerEmailIcon from '@salesforce/resourceUrl/customerEmailIcon';
import customerLicenseIcon from '@salesforce/resourceUrl/customerLicenseIcon';
import customerServerIcon from '@salesforce/resourceUrl/customerServerIcon';

export default class DashboardCustomerCard extends NavigationMixin(LightningElement) {
    customerBuildingIcon = customerBuildingIcon;
    customerLocationIcon = customerLocationIcon;
    customerEmailIcon = customerEmailIcon;
    customerLicenseIcon = customerLicenseIcon;
    customerServerIcon = customerServerIcon;
    @api customer = {
        name: 'TechCorp Industries',
        id: 'CUST-001',
        location: 'San Francisco, CA',
        email: 'michael.j@techcorp.com',
        servers: '5',
        licenses: '10',
        cases: '1'
    };

    get hasCases() {
        return this.customer.cases && parseInt(this.customer.cases, 10) > 0;
    }

    get badgeClass() {
        const status = (this.customer.status || '').toLowerCase();
        if (status === 'approved' || status === 'active') {
            return 'status-badge status-approved';
        } else if (status === 'pending review' || status === 'pending') {
            return 'status-badge status-pending';
        } else if (status === 'rejected') {
            return 'status-badge status-rejected';
        }
        return 'status-badge status-approved';
    }

    get customerStatus() {
        return this.customer.status || 'Approved';
    }

    get isApproved() {
        const status = (this.customer.status || '').toLowerCase();
        return status === 'approved' || status === 'active';
    }

    get isActive() {
        const status = (this.customer.status || '').toLowerCase();
        return status === 'approved' || status === 'active';
    }

    handleCardClick() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Detail__c'
            },
            state: {
                id: this.customer.id
            }
        });
    }
}