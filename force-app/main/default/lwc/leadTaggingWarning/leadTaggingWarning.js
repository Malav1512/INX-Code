import { LightningElement, api, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';

const FIELDS = [
    'Lead.Status',
    'Lead.Opportunity_Tagging__c'
];

export default class LeadWarningBanner extends LightningElement {
    @api recordId;

    showWarning = false;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredLead({ data, error }) {
        if (data) {
            const leadStatus = data.fields.Status.value;
            const oppTagging = data.fields.Opportunity_Tagging__c.value;

            // Show warning when:
            // Lead Status = Strategic Focus
            // AND Opportunity_Tagging__c is empty
            if (
                leadStatus === "Strategic Focus" &&
                (!oppTagging || oppTagging === '')
            ) {
                this.showWarning = true;
            } else {
                this.showWarning = false;
            }
        }
    }
}