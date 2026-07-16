// quoteRefresh.js
import { LightningElement, wire, api } from 'lwc';
import { getRecord, getFieldValue, updateRecord } from 'lightning/uiRecordApi';
import CLONE_QUOTE_REFRESH_FIELD from '@salesforce/schema/Quote.Clone_Quote_Refresh__c'; // Adjust field API name if needed

export default class QuoteRefresh extends LightningElement {
    @api recordId;

    @wire(getRecord, { recordId: '$recordId', fields: [CLONE_QUOTE_REFRESH_FIELD] })
    wiredRecord({ error, data }) {
        if (data) {
            const isRefreshNeeded = getFieldValue(data, CLONE_QUOTE_REFRESH_FIELD);
            console.log('isRefreshNeeded', isRefreshNeeded);
            if (isRefreshNeeded) {
                // Prepare fields for update
                const fields = {};
                fields.Id = this.recordId;
                fields[CLONE_QUOTE_REFRESH_FIELD.fieldApiName] = false;

                console.log('fields', fields);
                // Update the record
                updateRecord({ fields })
                    .then(() => {
                        // Refresh the entire page after update
                        window.location.reload();
                    })
                    .catch(updateError => {
                        console.error('Error updating record:', updateError);
                        // Optionally handle error, but still attempt refresh if needed
                        window.location.reload();
                    });
            }
        } else if (error) {
            console.error('Error loading record:', error);
        }
    }
}