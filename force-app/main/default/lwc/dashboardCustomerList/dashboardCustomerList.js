import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getPortalCustomers from '@salesforce/apex/PartnerPortalController.getPortalCustomers';

export default class DashboardCustomerList extends NavigationMixin(LightningElement) {
    customers = [];

    @wire(getPortalCustomers)
    wiredCustomers({ error, data }) {
        if (data) {
            this.customers = data;
        } else if (error) {
            console.error('Error fetching customers:', error);
        }
    }

    get hasCustomers() {
        return this.customers && this.customers.length > 0;
    }

    handleViewAllCustomers() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Management__c'
            }
        });
    }
}
