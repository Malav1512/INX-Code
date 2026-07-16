import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class SalesTargetForm extends LightningElement {

    handleSuccess() {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Sales Target created successfully',
                variant: 'success'
            })
        );

        // Dispatch event to parent to refresh data and close form
        this.dispatchEvent(new CustomEvent('save'));
    }

    handleCancel() {
        // Dispatch event to parent to hide form
        this.dispatchEvent(new CustomEvent('close'));
    }
}