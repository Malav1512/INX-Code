import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getPortalCustomers from '@salesforce/apex/PartnerPortalController.getPortalCustomers';

// Import Static Resources for Icons
import cmOpenTicketIcon from '@salesforce/resourceUrl/cmOpenTicketIcon';
import cmTotal_managementIcon from '@salesforce/resourceUrl/cmTotal_managementIcon';
import cmTotalServerIcon from '@salesforce/resourceUrl/cmTotalServerIcon';
import cmActiveIcon from '@salesforce/resourceUrl/cmActiveIcon';
import addIcon from '@salesforce/resourceUrl/addIcon';
import customerBuildingIcon from '@salesforce/resourceUrl/customerBuildingIcon';
import customerLocationIcon from '@salesforce/resourceUrl/customerLocationIcon';
import customerLicenseIcon from '@salesforce/resourceUrl/customerLicenseIcon';
import customerServerIcon from '@salesforce/resourceUrl/customerServerIcon';

export default class CustomerManagement extends NavigationMixin(LightningElement) {
    // Expose icons to HTML template
    cmOpenTicketIcon = cmOpenTicketIcon;
    cmTotal_managementIcon = cmTotal_managementIcon;
    cmTotalServerIcon = cmTotalServerIcon;
    cmActiveIcon = cmActiveIcon;
    addIcon = addIcon;
    customerBuildingIcon = customerBuildingIcon;
    customerLocationIcon = customerLocationIcon;
    customerLicenseIcon = customerLicenseIcon;
    customerServerIcon = customerServerIcon;

    @track customers = [];
    @track searchKey = '';
    @track isLoading = true;
    wiredCustomersResult;

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (this.wiredCustomersResult) {
            this.isLoading = true;
            refreshApex(this.wiredCustomersResult)
                .catch(err => {
                    console.error('Error refreshing customers:', err);
                })
                .finally(() => {
                    this.isLoading = false;
                });
        }
    }

    @wire(getPortalCustomers)
    wiredCustomers(result) {
        this.wiredCustomersResult = result;
        if (result.data) {
            this.customers = result.data.map(cust => ({
                ...cust,
                isApproved: cust.status === 'Approved' || cust.status === 'Active',
                isActive: cust.status === 'Active' || cust.status === 'Approved'
            }));
            this.isLoading = false;
        } else if (result.error) {
            console.error('Error fetching customers:', result.error);
            this.isLoading = false;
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
        return this.customers ? this.customers.filter(c => c.status === 'Active' || c.status === 'Approved').length : 0;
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
            },
            state: {
                c__source: 'Customer_Management__c'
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
                recordId: custId,
                c__source: 'Customer_Management__c'
            }
        });
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Home'
            }
        });
    }

}