import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getPortalCustomers from '@salesforce/apex/PartnerPortalController.getPortalCustomers';

export default class CustomerManagement extends NavigationMixin(LightningElement) {
    @track customers = [];
    @track searchKey = '';

    @wire(getPortalCustomers)
    wiredCustomers({ error, data }) {
        if (data) {
            this.customers = data;
        } else if (error) {
            console.error('Error fetching customers:', error);
        }
    }

    handleSearch(event) {
        this.searchKey = event.target.value.toLowerCase();
    }

    get filteredCustomers() {
        if (!this.searchKey) {
            return this.customers;
        }
        return this.customers.filter(cust => 
            (cust.name && cust.name.toLowerCase().includes(this.searchKey)) ||
            (cust.custId && cust.custId.toLowerCase().includes(this.searchKey)) ||
            (cust.contact && cust.contact.toLowerCase().includes(this.searchKey)) ||
            (cust.location && cust.location.toLowerCase().includes(this.searchKey))
        );
    }

    get totalCustomersCount() {
        return this.customers ? this.customers.length : 0;
    }

    get activeCustomersCount() {
        return this.customers ? this.customers.filter(c => c.status === 'Active').length : 0;
    }

    get totalServersCount() {
        return this.customers ? this.customers.reduce((acc, c) => acc + (c.serverCount || 0), 0) : 0;
    }

    get totalOpenTicketsCount() {
        return this.customers ? this.customers.reduce((acc, c) => acc + (c.ticketCount || 0), 0) : 0;
    }

    get hasFilteredCustomers() {
        const filtered = this.filteredCustomers;
        return filtered && filtered.length > 0;
    }

    handleView(event) {
        const custId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Detail__c'
            },
            state: {
                id: custId
            }
        });
    }

    handleAddCustomer() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            }
        });
    }

    handleEdit(event) {
        const custId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            },
            state: {
                recordId: custId
            }
        });
    }

}
