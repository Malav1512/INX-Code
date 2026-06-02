import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDetailedRenewals from '@salesforce/apex/PartnerPortalLicenseController.getDetailedRenewals';

export default class RenewalManagement extends NavigationMixin(LightningElement) {
    @track stats = [];
    @track renewals = [];
    @track isLoading = true;
    
    // Modal controls
    @track isModalOpen = false;
    @track selectedRenewal = {};

    @wire(getDetailedRenewals)
    wiredRenewals({ error, data }) {
        this.isLoading = false;
        if (data) {
            this.renewals = data.renewals;
            this.stats = data.stats;
        } else if (error) {
            console.error('Error fetching renewals:', error);
        }
    }

    get hasRenewals() {
        return this.renewals && this.renewals.length > 0;
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Home'
            }
        });
    }

    handleCardClick(event) {
        const ascId = event.currentTarget.dataset.id;
        const match = this.renewals.find(r => r.ascId === ascId);
        if (match) {
            this.selectedRenewal = match;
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
}
