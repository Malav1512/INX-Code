import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import getEngineeringUsers from '@salesforce/apex/IPQProcessHandler.getEngineeringUsers';
import handleSendToEng from '@salesforce/apex/IPQProcessHandler.handleSendToEng';

export default class SendToEngAction extends LightningElement {
    @api recordId;
    @track userOptions = [];
    selectedUserId;

    @wire(getEngineeringUsers)
    wiredUsers({ error, data }) {
        if (data) {
            this.userOptions = data.map(user => ({ label: user.Name, value: user.Id }));
        }
    }

    handleUserChange(event) {
        this.selectedUserId = event.detail.value;
    }

    // Called by the Cancel button
    closeAction() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    // Called by the Submit button
    handleSubmit() {
        // 1. Validation
        if (!this.selectedUserId) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please select an owner first.',
                variant: 'error'
            }));
            return;
        }

        // 2. Call Apex
        handleSendToEng({ 
            quoteId: this.recordId, 
            selectedOwnerId: this.selectedUserId 
        })
        .then(() => {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: 'Stage changed successfully: Engineering Estimation.',
                variant: 'success'
            }));
            
            // Refresh Page
            notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            
            // Close Popup
            this.closeAction();
        })
        .catch(error => {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Submission Failed',
                message: error.body.message,
                variant: 'error'
            }));
        });
    }
}