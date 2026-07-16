import { LightningElement, api, track, wire } from 'lwc';
import { getRecord, getFieldValue, updateRecord } from 'lightning/uiRecordApi';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';

import QUOTE_OBJECT from '@salesforce/schema/Quote';
import IPQ_STAGE_FIELD from '@salesforce/schema/Quote.IPQ_Sub_Stage__c';
import getUserAccess from '@salesforce/apex/CustomizationLineItemController.getUserAccess';

export default class Ipqpathway extends LightningElement {
    @api recordId;

    @track stages = [];
    @track currentStage;
    @track pendingStage;
    @track userAccess = {};

    get isSalesUser() { return this.userAccess?.hasSalesPS === true; }
    get canChangeToClosed() { return this.isSalesUser && this.currentStage === 'Proposal sent'; }
    get showSaveButton() { return !!this.pendingStage && this.pendingStage !== this.currentStage; }
    get isStagePopulated() { return this.stages.length > 0 && !!this.currentStage; }

    @wire(getUserAccess) wiredUserAccess({ data }) { if (data) this.userAccess = data; }

    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT }) quoteObjectInfo;

    @wire(getRecord, { recordId: '$recordId', fields: [IPQ_STAGE_FIELD] })
    wiredRecord({ data }) {
        if (data) {
            this.currentStage = getFieldValue(data, IPQ_STAGE_FIELD);
            if (this.pendingStage === this.currentStage) this.pendingStage = null;
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$quoteObjectInfo.data.defaultRecordTypeId',
        fieldApiName: IPQ_STAGE_FIELD
    })
    wiredPicklist({ data }) {
        if (data) this.stages = data.values.map(item => item.label);
    }

    handleStageChange(event) {
        this.pendingStage = event.detail.value;   // only Closed stages reach here
    }

    async handleSave() {
        const fields = { Id: this.recordId, [IPQ_STAGE_FIELD.fieldApiName]: this.pendingStage };
        await updateRecord({ fields });
        this.pendingStage = null;   // wire will refresh currentStage
    }

    handleCancel() {
        this.pendingStage = null;
    }
}