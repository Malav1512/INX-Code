import { LightningElement, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDetailedRenewals from '@salesforce/apex/PartnerPortalLicenseController.getDetailedRenewals';
import createRenewalOpportunityAndCase from '@salesforce/apex/PartnerPortalLicenseController.createRenewalOpportunityAndCase';
import renewalCriticalIcon from '@salesforce/resourceUrl/renewalCriticalIcon';
import renewalTotalIcon from '@salesforce/resourceUrl/renewalTotalIcon';
import renewalUpcomingIcon from '@salesforce/resourceUrl/renewalUpcomingIcon';

export default class RenewalManagement extends NavigationMixin(LightningElement) {
    @track stats = [];
    @track renewals = [];
    @track isLoading = true;
    _wiredRenewalsResult; // stored to allow refreshApex after mutations

    // Modal controls
    @track isModalOpen = false;
    @track selectedRenewal = {};
    @track isSaving = false;

    // Inline notification (works in Experience Cloud where ShowToastEvent doesn't)
    @track showNotification = false;
    @track notificationMessage = '';
    @track notificationVariant = 'success'; // 'success' | 'error'
    _notificationTimer;

    @wire(getDetailedRenewals)
    wiredRenewals(result) {
        this._wiredRenewalsResult = result;
        this.isLoading = false;
        const { data, error } = result;
        if (data) {
            this.renewals = data.renewals || [];
            this.stats = (data.stats || []).map(stat => {
                let iconUrl = '';
                let iconBgClass = 'stat-icon-box-detail';
                if (stat.label === 'Critical') {
                    iconUrl = renewalCriticalIcon;
                    iconBgClass += ' red-bg';
                } else if (stat.label === 'Upcoming') {
                    iconUrl = renewalUpcomingIcon;
                    iconBgClass += ' orange-bg';
                } else if (stat.label === 'Total') {
                    iconUrl = renewalTotalIcon;
                    iconBgClass += ' blue-bg';
                }
                return { ...stat, iconUrl, iconBgClass };
            });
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
        if (!this.selectedRenewal || !this.selectedRenewal.licenseId) return;
        this.isSaving = true;
        createRenewalOpportunityAndCase({ licenseId: this.selectedRenewal.licenseId })
            .then(res => {
                this.isSaving = false;
                this.isModalOpen = false;
                if (res && res.success) {
                    // Refresh wire so hasOpportunity updates on the list
                    refreshApex(this._wiredRenewalsResult);
                    let msg = res.isNewOpportunity 
                        ? 'A new Renewal Opportunity has been created successfully.' 
                        : 'An Opportunity already exists - a new Renewal Case has been created.';
                    this.showInlineNotification(msg, 'success');
                    // Also fire ShowToastEvent for internal Salesforce (no-op on portal)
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
        // Clear any existing timer
        if (this._notificationTimer) {
            clearTimeout(this._notificationTimer);
        }
        this.notificationMessage = message;
        this.notificationVariant = variant;
        this.showNotification = true;
        // Auto-dismiss after 6 seconds
        this._notificationTimer = setTimeout(() => {
            this.showNotification = false;
        }, 6000);
    }

    handleDismissNotification() {
        this.showNotification = false;
        if (this._notificationTimer) {
            clearTimeout(this._notificationTimer);
        }
    }

    get notificationClass() {
        return this.notificationVariant === 'success'
            ? 'inline-notification inline-notification_success'
            : 'inline-notification inline-notification_error';
    }

    get notificationIcon() {
        return this.notificationVariant === 'success' ? 'utility:success' : 'utility:error';
    }
}