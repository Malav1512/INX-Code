import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import syncAccountFromLMS from '@salesforce/apex/LMSAccountAPI.syncAccountFromLMS';

export default class LmsAccountSync extends LightningElement {
    _recordId;
    @api 
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        if (value && !this._hasRun) {
            this._hasRun = true;
            this.runSync();
        }
    }

    @track isLoading = true;
    @track status = '';
    @track messageTitle = '';
    @track messageBody = '';
    @track iconName = '';
    @track iconVariant = '';

    _hasRun = false;

    runSync() {
        try {
            this.isLoading = true;
            syncAccountFromLMS({ accountId: this.recordId })
                .then(result => {
                    this.isLoading = false;
                    if (result && typeof result === 'string' && result.startsWith('Success:')) {
                        this.status = 'success';
                        this.messageTitle = 'Sync Successful';
                        this.messageBody = result.replace('Success: ', '');
                        this.iconName = 'action:approval';
                        this.iconVariant = 'success';
                        
                        this.showToast('Success', this.messageBody, 'success');
                    } else {
                        this.status = 'error';
                        this.messageTitle = 'Sync Failed';
                        this.messageBody = result ? result.replace('Error: ', '') : 'Unknown failure';
                        this.iconName = 'action:close';
                        this.iconVariant = 'error';
                        
                        this.showToast('Error', this.messageBody, 'error');
                    }
                })
                .catch(error => {
                    this.isLoading = false;
                    this.status = 'error';
                    this.messageTitle = 'Sync Error (Exception)';
                    
                    let errorMsg = 'Unknown Error';
                    if (error) {
                        if (error.body && error.body.message) {
                            errorMsg = error.body.message;
                        } else if (error.message) {
                            errorMsg = error.message;
                        } else {
                            errorMsg = JSON.stringify(error);
                        }
                    }
                    this.messageBody = errorMsg;
                    this.iconName = 'action:close';
                    this.iconVariant = 'error';
                    
                    this.showToast('Error', errorMsg, 'error');
                });
        } catch (e) {
            this.isLoading = false;
            this.status = 'error';
            this.messageTitle = 'Critical JS Error';
            this.messageBody = e.message || JSON.stringify(e);
            this.iconName = 'action:close';
            this.iconVariant = 'error';
        }
    }

    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }
}