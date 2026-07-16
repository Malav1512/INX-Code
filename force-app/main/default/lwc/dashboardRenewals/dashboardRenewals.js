import { LightningElement, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDetailedRenewals from '@salesforce/apex/PartnerPortalLicenseController.getDetailedRenewals';
import createRenewalOpportunityAndCase from '@salesforce/apex/PartnerPortalLicenseController.createRenewalOpportunityAndCase';

export default class DashboardRenewals extends NavigationMixin(LightningElement) {
    @track renewals = [];
    @track isLoading = true;
    @track isModalOpen = false;
    @track selectedRenewal = {};
    @track isSaving = false;
    _wiredRenewalsResult;

    // Inline notification (works in Experience Cloud where ShowToastEvent doesn't)
    @track showNotification = false;
    @track notificationMessage = '';
    @track notificationVariant = 'success';
    _notificationTimer;

    @wire(getDetailedRenewals)
    wiredRenewals(result) {
        this._wiredRenewalsResult = result;
        const { error, data } = result;
        this.isLoading = false;
        if (data && data.renewals) {
            const list = data.renewals;
            this.renewals = list.slice(0, 3).map(ren => ({
                id: ren.ascId,
                recordId: ren.licenseId,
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

    /**
     * Renewal Opportunities are automatically created by the Salesforce
     * "ASC Renewal Opportunity Scheduler" Scheduled Flow (runs daily at 1AM UTC).
     * This button informs the user and navigates to the ASC Renewals page
     * where they can track the auto-created opportunities.
     */
    handleInitiateRenewal() {
        if (!this.selectedRenewal || !this.selectedRenewal.licenseId) return;
        this.isSaving = true;
        createRenewalOpportunityAndCase({ licenseId: this.selectedRenewal.licenseId })
            .then(res => {
                this.isSaving = false;
                this.isModalOpen = false;
                if (res && res.success) {
                    refreshApex(this._wiredRenewalsResult);
                    let msg = res.isNewOpportunity 
                        ? 'A new Renewal Opportunity has been created successfully.' 
                        : 'An Opportunity already exists - a new Renewal Case has been created.';
                    this.showInlineNotification(msg, 'success');
                    this.dispatchEvent(new ShowToastEvent({ title: 'Done', message: msg, variant: 'success' }));
                } else {
                    let errMsg = res && res.message ? res.message : 'Failed to initiate renewal.';
                    this.showInlineNotification(errMsg, 'error');
                    this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: errMsg, variant: 'error' }));
                }
            })
            .catch(err => {
                this.isSaving = false;
                this.isModalOpen = false;
                console.error(err);
                let errMsg = err && err.body && err.body.message ? err.body.message : 'An unknown error occurred.';
                this.showInlineNotification(errMsg, 'error');
                this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: errMsg, variant: 'error' }));
            });
    }

    showInlineNotification(message, variant) {
        if (this._notificationTimer) clearTimeout(this._notificationTimer);
        this.notificationMessage = message;
        this.notificationVariant = variant;
        this.showNotification = true;
        this._notificationTimer = setTimeout(() => { this.showNotification = false; }, 6000);
    }

    handleDismissNotification() {
        this.showNotification = false;
        if (this._notificationTimer) clearTimeout(this._notificationTimer);
    }

    get notificationClass() {
        return this.notificationVariant === 'success'
            ? 'inline-notification inline-notification_success'
            : 'inline-notification inline-notification_error';
    }

    get notificationIcon() {
        return this.notificationVariant === 'success' ? 'utility:success' : 'utility:error';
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