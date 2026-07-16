import { LightningElement, api, track } from 'lwc'; // Added api and track
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import handleRejection from '@salesforce/apex/IPQProcessHandler.handleRejection'; 
import { CloseActionScreenEvent } from 'lightning/actions'; // <--- MANDATORY FOR QUICK ACTIONS

export default class ipqRejectAction extends LightningElement {
    @api recordId;
    @track rejectionComment = '';

    handleCommentChange(event) {
        this.rejectionComment = event.detail.value;
    }

    // THIS IS THE CANCEL LOGIC
    handleCancel() {
        console.log('Cancel clicked'); // Check your browser console to see if this fires
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleReject() {
        // 1. Validation
        if (!this.rejectionComment || this.rejectionComment.trim() === '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'A rejection comment is mandatory.',
                variant: 'error'
            }));
            return;
        }

        // 2. Apex Call - Passing BOTH the ID and the Comment
        handleRejection({ 
            quoteId: this.recordId, 
            comment: this.rejectionComment 
        })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Stage changed successfully: IPQ Rejected.',
                        variant: 'success'
                    })
                );
                
                // Refresh the UI
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
                
                // Tell parent to close the modal
                 this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body ? error.body.message : 'An error occurred',
                        variant: 'error'
                    })
                );
            });
    }
}