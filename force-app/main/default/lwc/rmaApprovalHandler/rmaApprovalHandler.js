import { LightningElement, api, wire, track } from 'lwc';
import { getRecord, updateRecord, getFieldValue, getRecordNotifyChange } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import approveRMA from '@salesforce/apex/RMAIntegrationService.approveRMAWithReason';

import APPROVAL_STATUS_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Approval_Status__c';
import CASE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Case__c';
import ORIGIN_FLAG_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Salesforce_Origin_Flag__c';
import REASON_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Reason__c';
import SOURCE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Source__c';

import CASE_RMA_CATEGORY from '@salesforce/schema/Case.custom_rma_category__c';
import CASE_RMA_DEVICES_SENT_TO from '@salesforce/schema/Case.custom_rma_devices_sent_to__c';
import CASE_RMA_BUSINESS_CATEGORY from '@salesforce/schema/Case.RMA_by_Business_Category__c';
import CASE_RMA_INITIATE_DATE from '@salesforce/schema/Case.custom_rma_initiate_date__c';

const RMA_FIELDS = [APPROVAL_STATUS_FIELD, CASE_FIELD, ORIGIN_FLAG_FIELD, REASON_FIELD, SOURCE_FIELD];
const CASE_FIELDS = [CASE_RMA_CATEGORY, CASE_RMA_DEVICES_SENT_TO, CASE_RMA_BUSINESS_CATEGORY, CASE_RMA_INITIATE_DATE];

export default class RmaApprovalHandler extends LightningElement {
    @api recordId;

    @track showModal = false;
    @track isSaving = false;
    @track defaultInitiateDate;
    @track renderApprovalField = true;
    @track approvalStatusValue = 'In Review';

    caseId;
    initialStatus;
    previousApprovalStatus;
    hasInitialized = false;
    isSalesforceOrigin = true;
    rmaSource;

    get isApprovalDisabled() {
        return this.approvalStatusValue === 'Approve';
    }

    // Track Case data
    caseData;

    rmaReason;

    @wire(getRecord, { recordId: '$recordId', fields: RMA_FIELDS })
    wiredRma({ error, data }) {
        if (data) {
            const status = getFieldValue(data, APPROVAL_STATUS_FIELD);
            this.caseId = getFieldValue(data, CASE_FIELD);
            this.approvalStatusValue = status;
            this.isSalesforceOrigin = getFieldValue(data, ORIGIN_FLAG_FIELD) !== false;
            this.rmaReason = getFieldValue(data, REASON_FIELD);
            this.rmaSource = getFieldValue(data, SOURCE_FIELD);

            if (!this.hasInitialized) {
                this.initialStatus = status;
                this.previousApprovalStatus = status;
                this.hasInitialized = true;
                this.checkShowModal();
            } else {
                // If status changed manually to Approve via standard edit layout
                if (status === 'Approve' && this.initialStatus !== 'Approve') {
                    if (this.rmaSource === 'Salesforce') {
                        this.handleStatusTransitionToApprove();
                    } else {
                        // ERP-originated: bypass modal, mark approved locally
                        this.initialStatus = 'Approve';
                        this.previousApprovalStatus = 'Approve';
                    }
                }
            }
        } else if (error) {
            console.error('Error loading RMA record:', error);
        }
    }

    @wire(getRecord, { recordId: '$caseId', fields: CASE_FIELDS })
    wiredCase({ error, data }) {
        if (data) {
            this.caseData = data;
            this.checkShowModal();
        } else if (error) {
            console.error('Error loading Case record:', error);
        }
    }

    checkShowModal() {
        if (this.rmaSource === 'Salesforce') {
            const status = this.initialStatus;
            if (status === 'Approve' && !this.showModal && this.caseData) {
                const category = getFieldValue(this.caseData, CASE_RMA_CATEGORY);
                const devices = getFieldValue(this.caseData, CASE_RMA_DEVICES_SENT_TO);
                const bizCategory = getFieldValue(this.caseData, CASE_RMA_BUSINESS_CATEGORY);
                const initDate = getFieldValue(this.caseData, CASE_RMA_INITIATE_DATE);

                if (!category || !devices || !bizCategory || !initDate || !this.rmaReason) {
                    this.showModal = true;
                }
            }
        }
    }

    handleStatusTransitionToApprove() {
        if (!this.caseId) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Case Required',
                message: 'Please associate a Case with this RMA before approving.',
                variant: 'error'
            }));
            this.revertStatus();
            return;
        }
        this.showModal = true;
    }

    handleStatusChange(event) {
        const newValue = event.detail.value;
        if (newValue === 'Approve') {
            if (this.rmaSource === 'Salesforce') {
                if (!this.caseId) {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Case Required',
                        message: 'Please associate a Case with this RMA before approving.',
                        variant: 'error'
                    }));
                    this.resetApprovalField();
                    return;
                }
                this.showModal = true;
            } else {
                // ERP-originated: directly save status as Approve without modal or ERP callout
                this.approvalStatusValue = 'Approve';
                this.previousApprovalStatus = 'Approve';
                this.isSaving = true;
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(() => {
                    const rmaEditForm = this.refs.rmaEditForm;
                    if (rmaEditForm) {
                        rmaEditForm.submit();
                    }
                }, 100);
            }
        } else {
            this.approvalStatusValue = newValue;
            this.previousApprovalStatus = newValue;

            // If they change it to In Review or Reject, submit immediately to save the new status
            this.isSaving = true;
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                const rmaEditForm = this.refs.rmaEditForm;
                if (rmaEditForm) {
                    rmaEditForm.submit();
                }
            }, 100);
        }
    }

    resetApprovalField() {
        this.approvalStatusValue = this.previousApprovalStatus;
        this.renderApprovalField = false;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            this.renderApprovalField = true;
        }, 0);
    }

    handleCaseLoad(event) {
        const record = event.detail.records[this.caseId];
        const initiateDate = record?.fields?.custom_rma_initiate_date__c?.value;
        if (!initiateDate) {
            this.defaultInitiateDate = new Date().toISOString();
        } else {
            this.defaultInitiateDate = initiateDate;
        }
    }

    async handleConfirm() {
        const fields = this.template.querySelectorAll('.case-modal-field');
        let isValid = true;
        const fieldValues = {};

        fields.forEach(field => {
            if (!field.value || field.value === '') {
                isValid = false;
            }
            fieldValues[field.fieldName] = field.value;
        });

        const rmaFields = this.template.querySelectorAll('.rma-modal-field');
        rmaFields.forEach(field => {
            if (!field.value || field.value === '') {
                isValid = false;
            }
            fieldValues[field.fieldName] = field.value;
        });

        if (!isValid) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Required Fields Missing',
                message: 'All Case details and the RMA Reason are required to approve the RMA.',
                variant: 'error'
            }));
            return;
        }

        this.isSaving = true;

        try {
            // Call the Apex ERP API method to perform callout and sync, passing validation fields
            const result = await approveRMA({
                rmaRecordId: this.recordId,
                rmaCategory: fieldValues.custom_rma_category__c,
                rmaDevicesSentTo: fieldValues.custom_rma_devices_sent_to__c,
                rmaByBusinessCategory: fieldValues.RMA_by_Business_Category__c,
                rmaInitiateDateStr: fieldValues.custom_rma_initiate_date__c,
                rmaReason: fieldValues.Reason__c
            });

            if (result && result.success) {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Case details updated and RMA Approved successfully.',
                    variant: 'success'
                }));
                this.initialStatus = 'Approve';
                this.previousApprovalStatus = 'Approve';
                this.showModal = false;

                // Force LDS cache reload of standard layouts
                getRecordNotifyChange([{ recordId: this.recordId }, { recordId: this.caseId }]);
            } else {
                // Callout failed: show error and revert RMA status back to 'In Review' if needed
                this.dispatchEvent(new ShowToastEvent({
                    title: 'ERP Sync Failed',
                    message: result?.errorMessage || 'RMA callout failed.',
                    variant: 'error',
                    mode: 'sticky'
                }));
                this.showModal = false;
                if (this.initialStatus === 'Approve') {
                    await this.revertStatus();
                }
                this.resetApprovalField();
            }
        } catch (error) {
            console.error('Error during approval process:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Approval Failed',
                message: error?.body?.message || (error?.message ? error.message : 'An error occurred during the approval process.'),
                variant: 'error'
            }));
            this.showModal = false;
            if (this.initialStatus === 'Approve') {
                await this.revertStatus();
            }
            this.resetApprovalField();
        } finally {
            this.isSaving = false;
        }
    }

    async handleCancel() {
        this.showModal = false;
        this.resetApprovalField();

        // If it was already saved in DB as Approve (e.g. from standard edit layout), revert it
        const currentDbStatus = this.initialStatus;
        if (currentDbStatus === 'Approve') {
            this.isSaving = true;
            await this.revertStatus();
            this.isSaving = false;
        }
    }

    handleRmaSuccess() {
        this.isSaving = false;
        this.initialStatus = this.approvalStatusValue;
        this.previousApprovalStatus = this.approvalStatusValue;
        this.dispatchEvent(new ShowToastEvent({
            title: 'Success',
            message: 'RMA Approval Status updated successfully.',
            variant: 'success'
        }));
    }

    async revertStatus() {
        const revertTo = (this.initialStatus && this.initialStatus !== 'Approve') ? this.initialStatus : 'In Review';
        const recordInput = {
            fields: {
                Id: this.recordId,
                Approval_Status__c: revertTo
            }
        };

        try {
            await updateRecord(recordInput);
            this.initialStatus = revertTo;
        } catch (error) {
            console.error('Error reverting RMA Approval Status:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Reversion Failed',
                message: error?.body?.message || 'An error occurred while reverting the approval status.',
                variant: 'error'
            }));
        }
    }
}