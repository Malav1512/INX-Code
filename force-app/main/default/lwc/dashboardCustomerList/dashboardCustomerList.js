import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getPortalCustomers from '@salesforce/apex/PartnerPortalController.getPortalCustomers';

export default class DashboardCustomerList extends NavigationMixin(LightningElement) {
    customers = [];
    wiredCustomersResult;

    @wire(getPortalCustomers)
    wiredCustomers(result) {
        this.wiredCustomersResult = result;
        if (result.data) {
            this.customers = result.data;
        } else if (result.error) {
            console.error('Error fetching customers:', result.error);
        }
    }

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (this.wiredCustomersResult) {
            refreshApex(this.wiredCustomersResult)
                .catch(err => {
                    console.error('Error refreshing customers:', err);
                });
        }
    }

    get displayedCustomers() {
        return this.customers ? this.customers.slice(0, 4) : [];
    }

    get hasCustomers() {
        return this.displayedCustomers && this.displayedCustomers.length > 0;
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