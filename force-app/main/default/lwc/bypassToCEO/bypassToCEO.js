import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import handleBypass from '@salesforce/apex/IPQProcessHandler.processBypass';
import { CloseActionScreenEvent } from 'lightning/actions'; // <--- MANDATORY FOR QUICK ACTIONS

export default class BypassToCEO extends LightningElement {
    @api recordId;

    // THIS IS THE CANCEL LOGIC
    handleCancel() {
        console.log('Cancel clicked'); // Check your browser console to see if this fires
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleConfirm() {
        handleBypass({ quoteId: this.recordId })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Stage changed successfully: Executive Review.',
                    variant: 'success'
                }));
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
                this.dispatchEvent(new CloseActionScreenEvent());
                // ✅ Reload page after short delay to allow toast to display
                setTimeout(() => {
                window.location.reload();
            }, 2000);
            })
            .catch(error => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error'
                }));
            });
    }
}