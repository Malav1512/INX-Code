import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDetailedRenewals from '@salesforce/apex/PartnerPortalLicenseController.getDetailedRenewals';

export default class DashboardRenewals extends NavigationMixin(LightningElement) {
    @track renewals = [];
    @track isLoading = true;
    @track isModalOpen = false;
    @track selectedRenewal = {};

    @wire(getDetailedRenewals)
    wiredRenewals({ error, data }) {
        this.isLoading = false;
        if (data && data.renewals) {
            const list = data.renewals;
            this.renewals = list.slice(0, 3).map(ren => ({
                id: ren.ascId,
                customer: ren.customer,
                expiryDate: ren.expiryDate,
                daysLeft: ren.daysLeft,
                badgeClass: ren.badgeClass,
                raw: ren
            }));
        } else if (error) {
            console.error('Error fetching renewals:', error);
            this.renewals = [];
        }
    }

    get hasRenewals() {
        return this.renewals && this.renewals.length > 0;
    }

    handleCardClick(event) {
        const id = event.currentTarget.dataset.id;
        const match = this.renewals.find(r => r.id === id);
        if (match) {
            this.selectedRenewal = match.raw;
            this.isModalOpen = true;
        }
    }

    handleCloseModal() {
        this.isModalOpen = false;
    }

    handleInitiateRenewal() {
        this.isModalOpen = false;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Process Initiated',
                message: `The renewal process for License ${this.selectedRenewal.ascId} has been successfully initiated.`,
                variant: 'success'
            })
        );
    }

    handleViewAll() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'ASC_Renewals__c'
            }
        });
    }
}
