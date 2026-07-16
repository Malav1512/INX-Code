import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import LightningConfirm from 'lightning/confirm';

import CASE_NUMBER from '@salesforce/schema/Case.CaseNumber';
import CASE_ACCOUNTID from '@salesforce/schema/Case.AccountId';
import CASE_CONTACTID from '@salesforce/schema/Case.ContactId';

import RMA_SERIAL_NUMBER_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Device_Serial_Number__c';
import RMA_CASE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Case__c';
import RMA_CONTACT_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Contact__c';
import RMA_WARRANTY_STATUS_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Warranty_Status__c';
import RMA_UNDER_WARRANTY_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Under_Warranty__c';
import RMA_OF_DEVICES_FIELD from '@salesforce/schema/RMA_Device_Detail__c.of_Devices__c';
import RMA_SO_NUMBER_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Original_SO_Number__c';
import RMA_CUSTOMER_ID_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Customer_ID__c';
import RMA_SITE_ID_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Site_ID__c';
import RMA_TYPE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Type__c';
import RMA_STATUS_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Status__c';
import RMA_REASON_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Reason__c';
import RMA_CONTACT_NAME_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Contact_Name__c';
import RMA_CONTACT_MOBILE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Contact_Mobile__c';
import RMA_CONTACT_EMAIL_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Contact_Email__c';
import RMA_CONTACT_ERP_ID_FIELD from '@salesforce/schema/RMA_Device_Detail__c.ERP_ContactId__c';
import RMA_CONTACT_FIRST_NAME_FIELD from '@salesforce/schema/RMA_Device_Detail__c.FirstName__c';
import RMA_CONTACT_LAST_NAME_FIELD from '@salesforce/schema/RMA_Device_Detail__c.LastName__c';
import RMA_CONTACT_SALUTATION_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Salutation__c';
import RMA_CONTACT_HONORIFIC_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Honorific__c';
import RMA_CONTACT_INITIAL_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Initial__c';
import RMA_CONTACT_POSITION_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Position__c';
import RMA_CONTACT_PHONE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Phone__c';
import RMA_CONTACT_PHONE_EXT_FIELD from '@salesforce/schema/RMA_Device_Detail__c.PhoneExt__c';
import RMA_CONTACT_FAX_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Fax__c';
import RMA_SHIPPING_DATE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Shipping_Date__c';
import RMA_WARRANTY_DATE_FIELD from '@salesforce/schema/RMA_Device_Detail__c.Warranty_Date__c';

import getOrderDetailsBySerialNumbers from '@salesforce/apex/RMADeviceDetailController.getOrderDetailsBySerialNumbers';
import getContactDetails from '@salesforce/apex/RMADeviceDetailController.getContactDetails';
import getCaseContactId from '@salesforce/apex/RMADeviceDetailController.getCaseContactId';

const CASE_FIELDS = [
    CASE_NUMBER,
    CASE_ACCOUNTID,
    CASE_CONTACTID
];

const RMA_FIELDS = [
    RMA_SERIAL_NUMBER_FIELD, RMA_CASE_FIELD, RMA_CONTACT_FIELD, RMA_WARRANTY_STATUS_FIELD,
    RMA_UNDER_WARRANTY_FIELD, RMA_OF_DEVICES_FIELD, RMA_SO_NUMBER_FIELD, RMA_CUSTOMER_ID_FIELD,
    RMA_SITE_ID_FIELD, RMA_TYPE_FIELD, RMA_STATUS_FIELD, RMA_REASON_FIELD,
    RMA_CONTACT_NAME_FIELD, RMA_CONTACT_MOBILE_FIELD, RMA_CONTACT_EMAIL_FIELD,
    RMA_CONTACT_ERP_ID_FIELD, RMA_CONTACT_FIRST_NAME_FIELD, RMA_CONTACT_LAST_NAME_FIELD,
    RMA_CONTACT_SALUTATION_FIELD, RMA_CONTACT_HONORIFIC_FIELD, RMA_CONTACT_INITIAL_FIELD,
    RMA_CONTACT_POSITION_FIELD, RMA_CONTACT_PHONE_FIELD, RMA_CONTACT_PHONE_EXT_FIELD, RMA_CONTACT_FAX_FIELD,
    RMA_SHIPPING_DATE_FIELD, RMA_WARRANTY_DATE_FIELD
];

export default class RmaDeviceDetailForm extends NavigationMixin(LightningElement) {

    @api recordId;

    _isEditMode = false;
    _hideHeader = false;

    @api
    get isEditMode() {
        // Auto-detect Edit Mode if launched directly on an RMA record (recordId doesn't start with 500)
        if (this.recordId && !String(this.recordId).startsWith('500')) {
            return true;
        }
        return this._isEditMode;
    }
    set isEditMode(value) {
        this._isEditMode = value;
    }

    @api
    get hideHeader() {
        // Auto-hide inner header if running inside an RMA record detail quick action modal
        if (this.recordId && !String(this.recordId).startsWith('500')) {
            return true;
        }
        return this._hideHeader;
    }
    set hideHeader(value) {
        this._hideHeader = value;
    }

    formKey = 0;

    get showHeader() {
        return !this.hideHeader;
    }

    connectedCallback() {
        this.rmaInitiateDate = new Date().toISOString();
    }

    // ── Serial number ─────────────────────────────────────────────────────────
    serialNumberInput = '';
    serialConfirmed = false;
    serialError = '';

    // ── Lookup ────────────────────────────────────────────────────────────────
    isLookingUp = false;
    lookupError = '';
    orderDetails = {};

    // ── Save ──────────────────────────────────────────────────────────────────
    isSaving = false;
    shippingDateValue = null;
    warrantyDateValue = null;

    // ── Case ──────────────────────────────────────────────────────────────────
    caseData;

    // ── Contact ───────────────────────────────────────────────────────────────
    selectedContactId = null;   // drives Contact__c lookup field
    contactName = '';
    contactMobile = '';
    contactEmail = '';
    contactErpId = '';    // NEW
    contactFirstName = '';    // NEW
    contactLastName = '';    // NEW
    contactSalutation = '';
    contactHonorific = '';
    contactInitial = '';
    contactPosition = '';
    contactPhone = '';
    contactPhoneExt = '';
    contactFax = '';

    // ── Defaults ──────────────────────────────────────────────────────────────
    defaultType = 'Evaluation';
    defaultStatus = 'Open';

    // ── Warranty ──────────────────────────────────────────────────────────────
    underWarrantyValue = false;
    underWarrantyFromSystem = false;
    showWarrantyOverrideWarn = false;
    hasSelectedWarrantyType = true;
    showWarrantyTable = false;
    serialWarrantyDetails = [];

    // ── Warranty Status ─────────────────────────────
    warrantyStatusValue = '';
    previousWarrantyStatusValue = '';
    totalDevicesRma = 0;
    renderWarrantyStatus = true;

    caseId;

    get caseRecordId() {
        return (!this.isEditMode && this.recordId && String(this.recordId).startsWith('500')) ? this.recordId : null;
    }

    get rmaRecordId() {
        return (this.isEditMode && this.recordId) ? this.recordId : null;
    }

    get recordIdForEditForm() {
        return this.isEditMode ? this.recordId : null;
    }

    get formHeaderTitle() {
        return this.isEditMode ? 'Edit RMA Device Detail' : 'New RMA Device Detail';
    }

    get spinnerAlternativeText() {
        return this.isEditMode ? 'Saving RMA...' : 'Creating RMA...';
    }

    get spinnerLoadingText() {
        return this.isEditMode ? 'Saving RMA, please wait...' : 'Creating RMA, please wait...';
    }

    // ── Wire: Case data ───────────────────────────────────────────────────────
    @wire(getRecord, { recordId: '$caseRecordId', fields: CASE_FIELDS })
    wiredCase({ data, error }) {
        if (data) {
            this.caseData = data;
            this.caseId = this.recordId;
            const contactId = getFieldValue(data, CASE_CONTACTID);
            if (contactId) {
                this.selectedContactId = contactId;
                this.fetchContactDetails(contactId);
            }
        } else if (error) {
            this.caseData = null;
        }
    }

    // ── Wire: RMA data (Edit Mode) ─────────────────────────────────────────────
    @wire(getRecord, { recordId: '$rmaRecordId', fields: RMA_FIELDS })
    wiredRma({ error, data }) {
        if (data) {
            const serialNumber = getFieldValue(data, RMA_SERIAL_NUMBER_FIELD);
            this.serialNumberInput = serialNumber;
            this.serialConfirmed = true;
            this.totalDevicesRma = getFieldValue(data, RMA_OF_DEVICES_FIELD);
            this.caseId = getFieldValue(data, RMA_CASE_FIELD);
            this.selectedContactId = getFieldValue(data, RMA_CONTACT_FIELD);

            this.orderDetails = {
                erpOrderId: getFieldValue(data, RMA_SO_NUMBER_FIELD),
                accountCid: getFieldValue(data, RMA_CUSTOMER_ID_FIELD),
                siteId: getFieldValue(data, RMA_SITE_ID_FIELD),
                underWarranty: getFieldValue(data, RMA_UNDER_WARRANTY_FIELD)
            };
            this.underWarrantyValue = this.orderDetails.underWarranty;
            this.underWarrantyFromSystem = this.orderDetails.underWarranty;
            this.warrantyStatusValue = getFieldValue(data, RMA_WARRANTY_STATUS_FIELD);
            this.previousWarrantyStatusValue = this.warrantyStatusValue;
            this.shippingDateValue = getFieldValue(data, RMA_SHIPPING_DATE_FIELD);
            this.warrantyDateValue = getFieldValue(data, RMA_WARRANTY_DATE_FIELD);

            // Pre-populate Type and Status fields from loaded record
            this.defaultType = getFieldValue(data, RMA_TYPE_FIELD);
            this.defaultStatus = getFieldValue(data, RMA_STATUS_FIELD);

            this.contactName = getFieldValue(data, RMA_CONTACT_NAME_FIELD);
            this.contactMobile = getFieldValue(data, RMA_CONTACT_MOBILE_FIELD);
            this.contactEmail = getFieldValue(data, RMA_CONTACT_EMAIL_FIELD);
            this.contactErpId = getFieldValue(data, RMA_CONTACT_ERP_ID_FIELD);
            this.contactFirstName = getFieldValue(data, RMA_CONTACT_FIRST_NAME_FIELD);
            this.contactLastName = getFieldValue(data, RMA_CONTACT_LAST_NAME_FIELD);
            this.contactSalutation = getFieldValue(data, RMA_CONTACT_SALUTATION_FIELD);
            this.contactHonorific = getFieldValue(data, RMA_CONTACT_HONORIFIC_FIELD);
            this.contactInitial = getFieldValue(data, RMA_CONTACT_INITIAL_FIELD);
            this.contactPosition = getFieldValue(data, RMA_CONTACT_POSITION_FIELD);
            this.contactPhone = getFieldValue(data, RMA_CONTACT_PHONE_FIELD);
            this.contactPhoneExt = getFieldValue(data, RMA_CONTACT_PHONE_EXT_FIELD);
            this.contactFax = getFieldValue(data, RMA_CONTACT_FAX_FIELD);

            if (serialNumber) {
                const serials = serialNumber.split(',').map(s => s.trim()).filter(s => s.length > 0);
                this.lookupOrderDetails(serials);
            }
        } else if (error) {
            console.error('Error loading RMA record details in edit mode:', error);
        }
    }

    // ── Fetch contact details via imperative Apex ─────────────────────────────
    // Called on initial load AND when user changes Contact__c lookup
    async fetchContactDetails(conId) {
        try {
            const result = await getContactDetails({ contactId: conId });
            if (result) {
                this.contactName = result.name ?? '';
                this.contactMobile = result.mobile ?? '';
                this.contactEmail = result.email ?? '';
                this.contactErpId = result.erpContactId ?? '';
                this.contactFirstName = result.firstName ?? '';
                this.contactLastName = result.lastName ?? '';
                // ADD THESE:
                this.contactSalutation = this.formattedSalutation;
                this.contactHonorific = result.honorific ?? '';
                this.contactInitial = result.initial ?? '';
                this.contactPosition = result.position ?? '';
                this.contactPhone = result.phone ?? '';
                this.contactPhoneExt = result.phoneExt ?? '';
                this.contactFax = result.fax ?? '';
                this.formKey++;

                // Push values into already-rendered lightning-input-fields
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(() => {
                    this.template.querySelectorAll('lightning-input-field').forEach(field => {
                        const name = field.fieldName;
                        if (name === 'Contact_Name__c') field.value = this.contactName;
                        if (name === 'Contact_Mobile__c') field.value = this.contactMobile;
                        if (name === 'Contact_Email__c') field.value = this.contactEmail;
                        if (name === 'ERP_ContactId__c') field.value = this.contactErpId;
                        if (name === 'FirstName__c') field.value = this.contactFirstName;
                        if (name === 'LastName__c') field.value = this.contactLastName;
                        // ADD THESE:
                        if (name === 'Salutation__c') field.value = this.contactSalutation;
                        if (name === 'Honorific__c') field.value = this.contactHonorific;
                        if (name === 'Initial__c') field.value = this.contactInitial;
                        if (name === 'Position__c') field.value = this.contactPosition;
                        if (name === 'Phone__c') field.value = this.contactPhone;
                        if (name === 'PhoneExt__c') field.value = this.contactPhoneExt;
                        if (name === 'Fax__c') field.value = this.contactFax;
                    });
                }, 200);
            }
        } catch (error) {
            console.error('Error fetching contact:', error);
        }
    }

    // ── Case lookup change (only from list view) ──────────────────────────────
    handleCaseChange(event) {
        const newValue = event.detail.value;
        let newCaseId = null;

        if (Array.isArray(newValue)) {
            newCaseId = newValue.length > 0 ? newValue[0] : null;
        } else {
            newCaseId = newValue ?? null;
        }

        this.caseId = newCaseId;
        if (newCaseId) {
            this.fetchCaseContact(newCaseId);
        } else {
            this.selectedContactId = null;
            this.contactName = '';
            this.contactMobile = '';
            this.contactEmail = '';
            this.contactErpId = '';
            this.contactFirstName = '';
            this.contactLastName = '';
            this.contactSalutation = '';
            this.contactHonorific = '';
            this.contactInitial = '';
            this.contactPosition = '';
            this.contactPhone = '';
            this.contactPhoneExt = '';
            this.contactFax = '';
            this.formKey++;

            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this.template.querySelectorAll('lightning-input-field').forEach(field => {
                    const name = field.fieldName;
                    if (['Contact_Name__c', 'Contact_Mobile__c', 'Contact_Email__c',
                        'ERP_ContactId__c', 'FirstName__c', 'LastName__c',
                        'Salutation__c', 'Honorific__c', 'Initial__c',
                        'Position__c', 'Phone__c', 'PhoneExt__c', 'Fax__c'].includes(name)) {
                        field.value = '';
                    }
                });
            }, 200);
        }
    }

    // ── Fetch ContactId from selected Case (list view context) ────────────────
    async fetchCaseContact(caseId) {
        try {
            // Use getRecord imperatively is not possible, so use Apex instead
            const result = await getCaseContactId({ caseId });
            if (result) {
                this.selectedContactId = result;
                this.fetchContactDetails(result);
            }
        } catch (error) {
            console.error('Error fetching case contact:', error);
        }
    }

    // ── Getters ───────────────────────────────────────────────────────────────

    get isCaseContext() {
        return this.caseData != null && this.caseData.fields != null;
    }

    get isSaveDisabled() {
        // Save is enabled only after serial confirmation
        return !this.serialConfirmed || this.isSaving;
    }

    get showHelpMessage() {
        return !this.serialConfirmed;
    }

    get formattedSalutation() {

        const parts = [];

        if (this.contactHonorific) {
            parts.push(this.contactHonorific.trim());
        }

        if (this.contactFirstName) {
            parts.push(this.contactFirstName.trim());
        }

        if (this.contactLastName) {
            parts.push(this.contactLastName.trim());
        }

        return parts.join(' ');
    }

    // ── Serial number handlers ────────────────────────────────────────────────

    handleSerialInputChange(event) {
        this.serialNumberInput = event.target.value;
        this.serialError = '';
        this.lookupError = '';
        this.serialWarrantyDetails = [];
        this.showWarrantyTable = false;
        const serials = this.serialNumberInput
            .split(',')
            .map(s => s.trim())
            .filter(s => s.length > 0);

        this.totalDevicesRma = serials.length;
    }

    handleSerialConfirm() {
        // Validate not empty
        if (!this.serialNumberInput || !this.serialNumberInput.trim()) {
            this.serialError = 'Please enter at least one serial number.';
            return;
        }

        // Validate format
        const serials = this.serialNumberInput
            .split(',')
            .map(s => s.trim())
            .filter(s => s.length > 0);

        const validPattern = /^[A-Za-z0-9\-_]+$/;
        const invalid = serials.filter(s => !validPattern.test(s));

        if (invalid.length > 0) {
            this.serialError =
                `Invalid format: ${invalid.join(', ')}. ` +
                `Only letters, numbers, hyphens, and underscores allowed.`;
            return;
        }

        this.serialError = '';
        this.lookupOrderDetails(serials);
    }

    handleSerialEdit() {
        this.serialConfirmed = false;
        this.orderDetails = {};
        this.lookupError = '';
        this.underWarrantyFromSystem = false;
        this.showWarrantyOverrideWarn = false;
        this.serialWarrantyDetails = [];
        this.showWarrantyTable = false;
        this.shippingDateValue = null;
        this.warrantyDateValue = null;
    }

    async lookupOrderDetails(serials) {
        this.isLookingUp = true;
        this.lookupError = '';

        try {
            const result = await getOrderDetailsBySerialNumbers({
                serialNumbers: serials,
                caseId: (this.isEditMode ? this.caseId : this.recordId) ?? null,
                underWarrantySelection: this.underWarrantyValue
            });

            if (result) {
                this.orderDetails = result;
                this.serialWarrantyDetails = result.warrantyDetails ?? [];
                this.showWarrantyTable = this.serialWarrantyDetails.length > 0;

                if (result.hasMixedWarranty) {
                    this.serialConfirmed = false;
                    this.lookupError = 'Serial numbers contain a mix of under-warranty and out-of-warranty devices.';
                } else {
                    this.serialConfirmed = true;
                    this.underWarrantyValue = result.underWarranty === true;
                    this.underWarrantyFromSystem = result.underWarranty === true;
                    this.warrantyStatusValue = result.underWarranty === true ? 'Under Warranty' : 'Out of Warranty';
                    this.previousWarrantyStatusValue = this.warrantyStatusValue;
                    this.shippingDateValue = result.shippingDate;
                    this.warrantyDateValue = result.warrantyDate;
                    this.showWarrantyOverrideWarn = false;

                    // ★ THIS IS THE FIX — refetch contact AFTER fields are rendered
                    if (this.selectedContactId) {
                        // Small delay to let the DOM render the contact fields first
                        // eslint-disable-next-line @lwc/lwc/no-async-operation
                        setTimeout(() => {
                            this.fetchContactDetails(this.selectedContactId);
                        }, 300);
                    }
                }
            }
        } catch (error) {
            this.lookupError = error?.body?.message
                ?? 'Error fetching order details. Please verify the serial numbers.';
        } finally {
            this.isLookingUp = false;
        }
    }

    // ── Contact lookup change ─────────────────────────────────────────────────
    // When user changes Contact__c lookup → refetch name/mobile/email
    handleContactChange(event) {
        const newValue = event.detail.value;
        let newContactId = null;

        if (Array.isArray(newValue)) {
            newContactId = newValue.length > 0 ? newValue[0] : null;
        } else {
            newContactId = newValue ?? null;
        }

        this.selectedContactId = newContactId;

        if (newContactId) {
            this.fetchContactDetails(newContactId);
        } else {
            this.contactName = '';
            this.contactMobile = '';
            this.contactEmail = '';
            this.contactErpId = '';
            this.contactFirstName = '';
            this.contactLastName = '';
            this.contactSalutation = '';
            this.contactHonorific = '';
            this.contactInitial = '';
            this.contactPosition = '';
            this.contactPhone = '';
            this.contactPhoneExt = '';
            this.contactFax = '';
            this.formKey++;

            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this.template.querySelectorAll('lightning-input-field').forEach(field => {
                    const name = field.fieldName;
                    if (['Contact_Name__c', 'Contact_Mobile__c', 'Contact_Email__c',
                        'ERP_ContactId__c', 'FirstName__c', 'LastName__c',
                        'Salutation__c', 'Honorific__c', 'Initial__c',
                        'Position__c', 'Phone__c', 'PhoneExt__c', 'Fax__c'].includes(name)) {
                        field.value = '';
                    }
                });
            }, 200);
        }
    }

    // ── Warranty Status Change handler ─────────────────────────────────────────
    async handleWarrantyStatusChange(event) {
        const newValue = event.detail.value;
        const systemStatus = this.underWarrantyFromSystem ? 'Under Warranty' : 'Out of Warranty';

        if (newValue !== systemStatus) {
            const result = await LightningConfirm.open({
                message: `The system records show these devices are ${this.underWarrantyFromSystem ? 'under warranty' : 'out of warranty'}. Are you sure you want to change the warranty status to ${newValue.toLowerCase()}?`,
                variant: 'headerless',
                label: 'Confirm Warranty Status Change',
                theme: 'warning'
            });

            if (result) {
                this.warrantyStatusValue = newValue;
                this.underWarrantyValue = (newValue === 'Under Warranty');
                this.previousWarrantyStatusValue = newValue;
            } else {
                const revertValue = this.previousWarrantyStatusValue || systemStatus;
                this.warrantyStatusValue = revertValue;
                this.underWarrantyValue = (revertValue === 'Under Warranty');

                // Force a hard reset of the input field in the DOM to visually revert
                this.renderWarrantyStatus = false;
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(() => {
                    this.renderWarrantyStatus = true;
                }, 0);
            }
        } else {
            this.warrantyStatusValue = newValue;
            this.underWarrantyValue = (newValue === 'Under Warranty');
            this.previousWarrantyStatusValue = newValue;
        }
    }

    handleFieldChange(event) {
        this[event.target.name] = event.target.value;
    }

    // ── Save flow ─────────────────────────────────────────────────────────────

    handleSave() {
        // ── Validate only required fields: Type, Status, Reason, Warranty_Status, Device_Family, Device_Type, Hardware_Issue ──
        const requiredFieldNames = [
            'Type__c',
            'Status__c',
            'Warranty_Status__c',
            'Device_Family__c',
            'Device_Type__c',
            'Hardware_Issue__c'
        ];
        const missingFields = [];

        this.template.querySelectorAll('lightning-input-field').forEach(field => {
            if (requiredFieldNames.includes(field.fieldName)) {
                const val = field.value;
                const isBlank = (val === null || val === undefined || val === '' || (Array.isArray(val) && val.length === 0));
                if (isBlank) {
                    missingFields.push(field.fieldName.replace('__c', '').replace(/_/g, ' '));
                }
            }
        });

        if (missingFields.length > 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Required Fields Missing',
                message: `Please fill in: ${missingFields.join(', ')}`,
                variant: 'error',
                mode: 'dismissible'
            }));
            return;
        }

        const submitBtn = this.refs.submitBtn;
        if (submitBtn) submitBtn.click();
    }

    handleSubmit(event) {
        event.preventDefault();
        const fields = event.detail.fields;

        if (this.isEditMode) {
            fields.Id = this.recordId;
        }

        // Disabled/hidden fields and auto-computed values
        fields.Device_Serial_Number__c = this.serialNumberInput;
        fields.Original_SO_Number__c = this.orderDetails.erpOrderId;
        fields.Customer_ID__c = this.orderDetails.accountCid;
        fields.Site_ID__c = this.orderDetails.siteId;
        fields.Under_Warranty__c = this.underWarrantyValue;
        fields.of_Devices__c = this.totalDevicesRma;
        fields.Warranty_Status__c = this.warrantyStatusValue;
        fields.Approval_Status__c = 'In Review';
        fields.Shipping_Date__c = this.shippingDateValue;
        fields.Warranty_Date__c = this.warrantyDateValue;

        // Explicitly inject selectedContactId
        fields.Contact__c = this.selectedContactId ?? fields.Contact__c ?? null;

        // Guarantee all auto-populated contact fields are in payload
        fields.Contact_Name__c = fields.Contact_Name__c || this.contactName;
        fields.Contact_Mobile__c = fields.Contact_Mobile__c || this.contactMobile;
        fields.Contact_Email__c = fields.Contact_Email__c || this.contactEmail;
        fields.ERP_ContactId__c = fields.ERP_ContactId__c || this.contactErpId;
        fields.FirstName__c = fields.FirstName__c || this.contactFirstName;
        fields.LastName__c = fields.LastName__c || this.contactLastName;
        fields.Salutation__c = fields.Salutation__c || this.contactSalutation;
        fields.Honorific__c = fields.Honorific__c || this.contactHonorific;
        fields.Initial__c = fields.Initial__c || this.contactInitial;
        fields.Position__c = fields.Position__c || this.contactPosition;
        fields.Phone__c = fields.Phone__c || this.contactPhone;
        fields.PhoneExt__c = fields.PhoneExt__c || this.contactPhoneExt;
        fields.Fax__c = fields.Fax__c || this.contactFax;

        // Set Case lookup field context
        fields.Case__c = this.caseId ?? null;

        console.log('fields ==>' + JSON.stringify(fields));
        this.isSaving = true;
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleSuccess(event) {
        this.isSaving = false;
        this.dispatchEvent(new ShowToastEvent({
            title: 'Success',
            message: this.isEditMode ? 'RMA Device Detail updated successfully.' : 'RMA Device Detail created successfully.',
            variant: 'success'
        }));
        this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(new CustomEvent('close'));
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.detail.id, actionName: 'view' }
        });
    }

    handleError(event) {
        this.isSaving = false;
        this.dispatchEvent(new ShowToastEvent({
            title: 'Validation/Save Error',
            message: event.detail.message || (event.detail.detail ? event.detail.detail : 'An error occurred while saving the record.'),
            variant: 'error'
        }));
    }

    handleCancel() {
        if (this.isSaving) return;
        this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(new CustomEvent('close'));
    }
}