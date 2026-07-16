import deleteFile from '@salesforce/apex/IPQDynamicFieldController.deleteFile';
import getExistingIPQFiles from '@salesforce/apex/IPQDynamicFieldController.getExistingIPQFiles';
import getFieldConfigs from '@salesforce/apex/IPQDynamicFieldController.getFieldConfigs';
import getOpportunityFromQuote from '@salesforce/apex/IPQDynamicFieldController.getOpportunityFromQuote';
import getQuoteFieldValues from '@salesforce/apex/IPQDynamicFieldController.getQuoteFieldValues';
import getReportingToUsers from '@salesforce/apex/IPQDynamicFieldController.getReportingToUsers';
import saveAttachments from '@salesforce/apex/IPQDynamicFieldController.saveAttachments';
import updateQuoteFields from '@salesforce/apex/IPQDynamicFieldController.updateQuoteFields';
// NEW: Apex methods for cloning
import cloneQuoteWithIPQ from '@salesforce/apex/IPQDynamicFieldController.cloneQuoteWithIPQ';
import renameContentDocument from '@salesforce/apex/IPQDynamicFieldController.renameContentDocument';
// NEW: Fetch address details when account changes in Multi SI scenario
import getAccountAddress from '@salesforce/apex/IPQDynamicFieldController.getAccountAddress';

import NAME_FIELD from '@salesforce/schema/User.Name';
import USER_ID from '@salesforce/user/Id';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getFieldValue, getRecord } from 'lightning/uiRecordApi';
import { api, LightningElement, track, wire } from 'lwc';

export default class IpqForm extends LightningElement {
    _recordId;
    _actionType = ''; // NEW: Internal tracker for actionType
    // === NEW: Properties for existing IPQ files ===
    @track existingIPQFiles = [];   // Will hold files already on the Quote with IPQ_ prefix

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        this.maybeLoadQuoteValues();
    }

    // UPDATED: @api actionType with URL fallback
    @api
    get actionType() {
        return this._actionType;
    }
    set actionType(value) {
        this._actionType = value || '';
        if (!this._actionType) {
            // Fallback: Parse from URL query params (assume param 'actionType' or 'c__actionType')
            this.parseActionTypeFromUrl();
        }
    }

        // NEW: Returns BOTH existing IPQ_ files + newly uploaded files (safe for cloning)
    get contentDocumentIdsForClone() {
        const uploadedIds = (this.uploadedFiles || []).map(f => f.documentId);
        const existingIds = (this.existingIPQFiles || []).map(f => f.documentId);
        // Dedupe just in case (harmless)
        return [...new Set([...uploadedIds, ...existingIds])];
    }

    // UPDATED: Parse actionType from URL path (now handles exact length for your URL) + NEW Multi SI support
    parseActionTypeFromUrl() {
        try {
            const pathname = window.location.pathname;
            console.log('DEBUG: Current pathname:', pathname);

            // Salesforce quick action URL format: /lightning/action/quick/{ObjectApiName}.{ActionName}
            const parts = pathname.split('/').filter(part => part.trim() !== ''); // Split and clean empty parts
            console.log('DEBUG: Path parts:', parts);

            if (parts.length >= 4 &&  // FIXED: Changed from >=5 to >=4 (your URL has exactly 4 parts)
                parts[0] === 'lightning' &&
                parts[1] === 'action' &&
                parts[2] === 'quick' &&
                parts[3] && parts[3].includes('.')) { // parts[3] = "Clone_With_IPQ_Re_Initiation" or "Multi_SI_IPQ_Clone"

                const actionSegment = parts[3]; // e.g., "Quote.Clone_With_IPQ_Re_Initiation" or "Quote.Multi_SI_IPQ_Clone"
                if (actionSegment.includes('.')) {
                    // Split by '.' and take the last part as action name (after object like "Quote")
                    const actionName = actionSegment.split('.').pop(); // Extracts "Clone_With_IPQ_Re_Initiation" or "Multi_SI_IPQ_Clone"
                    this._actionType = actionName;
                    console.log('DEBUG: ActionType parsed from pathname (after object):', this._actionType);
                    return; // Success—exit early
                }
            }

            // Fallback: Try query params if path doesn't match (e.g., for other quick actions)
            const urlParams = new URLSearchParams(window.location.search);
            this._actionType = urlParams.get('actionType') ||
                urlParams.get('c__actionType') ||
                urlParams.get('quickAction') ||
                '';

            if (this._actionType) {
                console.log('DEBUG: ActionType parsed from URL params:', this._actionType);
            } else {
                console.log('DEBUG: No actionType found in URL');
            }
        } catch (error) {
            console.error('Error parsing URL for actionType:', error);
        }
    }

    @track fields = [];
    @track formErrors = {};
    @track uploadedFiles = [];
    // NEW: Stores address details from the selected account (used in Multi SI clone even if fields are not visible)
    @track accountAddressData = {};
    currentUserName = '';
    @track opportunityName = '';
    @track systemIntegrator = '';
    @track endUser = '';
    @track accountBillingCountry = '';
    @track opportunityProbability = null;
    @track opportunityRegion = '';

    reportingOptions = [];
    @track isFieldsLoaded = false;

    openDropdownField = null;
    handleOutsideClickBound = null; // To store the bound handler for removal

    // NEW: Step tracking for multi-screen form
    @track currentStep = 'step1'; // step1, step2, step3
    @track showSubmitConfirmation = false;

    // Section -> step mapping driven by metadata Section__c values (keys are lowercase)
    SECTION_STEP_MAP = {
        'customer project details': 'step1',
        'solution requirements': 'step2',
        'opportunity assessment': 'step3'
    };

    // NEW: Call parse on connected
    connectedCallback() {
        if (!this._actionType) {
            this.parseActionTypeFromUrl();
        }
    }

    @wire(getRecord, { recordId: USER_ID, fields: [NAME_FIELD] })
    wiredUser({ error, data }) {
        if (data) {
            this.currentUserName = getFieldValue(data, NAME_FIELD);
            console.log('DEBUG: Fetched current user name:', this.currentUserName);
            this.setRequestedByDefault();
        } else if (error) {
            console.error(error);
        }
    }

    @wire(getOpportunityFromQuote, { quoteId: '$recordId' })
    wiredOpp({ error, data }) {
        if (data) {
            console.log('DEBUG: Fetched opportunity from quote:', JSON.stringify(data));
            this.opportunityName = data.OpportunityId;
            this.systemIntegrator = data.QuoteAccountId;
            this.endUser = data.End_Customer__c;
            // Auto-populate Country from Account.BillingCountry
            this.accountBillingCountry = data.QuoteAccount?.BillingCountry || '';
            console.log('DEBUG: Account BillingCountry:', this.accountBillingCountry);
            // Auto-populate Probability from Opportunity.Probability
            this.opportunityProbability = data.Opportunity?.Probability ?? null;
            console.log('DEBUG: Opportunity Probability:', this.opportunityProbability);
            // Auto-populate Region from Opportunity.Region__c
            this.opportunityRegion = data.Opportunity?.Region__c || '';
            console.log('DEBUG: Opportunity Region:', this.opportunityRegion);
            this.updateOpportunityField();
        } else if (error) {
            console.error(error);
        }
    }

    // Add this getter
    get selectedDisplay() {
        // This will be called for EVERY field — but it's fine for small number of fields
        return this.fields.map(field => {
            if (!field.isMultiSelect || !Array.isArray(this.formData[field.apiName])) {
                return '';
            }
            const labels = this.formData[field.apiName].map(val => {
                const opt = field.options.find(o => o.value === val);
                return opt ? opt.label : val;
            });
            return labels.length > 0 ? labels.join(', ') : '';
        });
    }


    // wiredFieldConfigs({ error, data }) {
    //     if (error) {
    //         console.error('Error loading field configs', error);
    //         return;
    //     }
    //     if (!data) return;

    //     console.log('DEBUG: Fetched field configs:', JSON.stringify(data));

    //     this.fields = data.map(field => {
    //         let enriched = {
    //             ...field,
    //             inputType: this.mapDataType(field.dataType),
    //             errorClass: '',
    //             hasOptions: Array.isArray(field.options) && field.options.length > 0,
    //             isMultiSelect: field.isMultiSelect === true || field.dataType?.toLowerCase() === 'multi picklist',
    //             isSinglePicklist: field.dataType?.toLowerCase() === 'picklist',
    //             isRecordPicker: field.dataType?.toLowerCase() === 'reference',
    //             isTextArea: field.dataType?.toLowerCase() === 'textarea',
    //             textareaRows: field.dataType?.toLowerCase() === 'textarea' ? 6 : 3,
    //             referenceTo: field.referenceTo || '',
    //             dropdownHidden: true,
    //             allSelected: false,
    //             selectedDisplay: field.isMultiSelect ? 'None selected' : '',
    //             value: '',
    //             readOnly: false,
    //             required: field.isRequired === true,
    //             visible: true,
    //             section: this.mapSectionToStep(field.section) // Use section from metadata
    //         };

    //         const apiLower = field.apiName?.toLowerCase() || '';
    //         const labelLower = field.label?.toLowerCase() || '';
    //         const dataType = field.dataType?.toLowerCase() || '';
    //         if (dataType === 'number' || dataType === 'currency' || dataType === 'percent') {
    //             enriched.inputType = 'number';
    //         }
    //         if (dataType === 'textarea') {
    //             enriched.maxLength = 131072;
    //         }
    //         if (apiLower.includes('probability') || labelLower.includes('probability')) {
    //             enriched.inputType = 'number';
    //             enriched.min = 0;
    //             enriched.max = 100;
    //             enriched.minMessage = 'Probability cannot be negative ';
    //             enriched.maxMessage = 'Probability cannot exceed 100';
    //         }
    //         // Your existing default value logic
    //         if (apiLower.includes('projectentrydate') || labelLower.includes('project entry date')) {
    //             enriched.value = new Date().toISOString().split('T')[0];
    //         }
    //         else if (apiLower.includes('requestedby') || labelLower.includes('requested by')) {
    //             if (enriched.isRecordPicker || field.dataType?.toLowerCase() === 'reference') {
    //                 enriched.value = USER_ID;
    //             } else {
    //                 enriched.value = this.currentUserName;
    //             }
    //         }

    //         if (enriched.isMultiSelect) {
    //             enriched.options = (field.options || []).map(opt => ({ ...opt, checked: false }));
    //         }
    //         // NEW: Add negative value validation for specific fields
    //         const nonNegativeFields = [
    //             'no_of_mobile_app_licenses__c',
    //             'no_of_employees__c',
    //             'no_of_devices_required__c',
    //             'customer_budget_price_expectation_usd__c',
    //             'project_estimated_value_usd__c'
    //         ];

    //         if (nonNegativeFields.includes(apiLower)) {
    //             enriched.min = 0;
    //             enriched.minMessage = 'Value cannot be negative';
    //         }

    //         return enriched;
    //     }).sort((a, b) => (a.sequence || 999999) - (b.sequence || 999999));

    //     console.log('DEBUG: Enriched fields after mapping:', JSON.stringify(this.fields));

    //     this.updateOpportunityField();

    //     // NEW: Load reporting options
    //     this.loadReportingOptions().then(() => {
    //         this.isFieldsLoaded = true;
    //         this.maybeLoadQuoteValues();
    //     });
    // }

    @wire(getFieldConfigs)
    wiredFieldConfigs({ error, data }) {
        if (error) {
            console.error('Error loading field configs', error);
            return;
        }
        if (!data) return;

        console.log('DEBUG: Fetched field configs:', JSON.stringify(data));

        this.fields = data.map(field => {
            let enriched = {
                ...field,
                inputType: this.mapDataType(field.dataType),
                errorClass: '',
                formElementClass: 'slds-form-element',  // ✅ ADD THIS
                inputClass: 'slds-input',
                hasOptions: Array.isArray(field.options) && field.options.length > 0,
                isMultiSelect: field.isMultiSelect === true || field.dataType?.toLowerCase() === 'multi picklist',
                isSinglePicklist: field.dataType?.toLowerCase() === 'picklist',
                isRecordPicker: field.dataType?.toLowerCase() === 'reference',
                isTextArea: field.dataType?.toLowerCase() === 'textarea',
                isDate: field.dataType?.toLowerCase() === 'date', // ✅ ADD THIS LINE
                textareaRows: field.dataType?.toLowerCase() === 'textarea' ? 6 : 3,
                referenceTo: field.referenceTo || '',
                dropdownHidden: true,
                allSelected: false,
                selectedDisplay: '', // Will be set below for multi-select
                value: '', // Will be initialized properly below
                readOnly: false,
                required: field.isRequired === true,
                visible: true,
                section: this.mapSectionToStep(field.section, field.apiName)
            };

            const apiLower = field.apiName?.toLowerCase() || '';
            const labelLower = field.label?.toLowerCase() || '';
            const dataType = field.dataType?.toLowerCase() || '';

            if (dataType === 'number' || dataType === 'currency' || dataType === 'percent') {
                enriched.inputType = 'number';
            }
            if (dataType === 'textarea') {
                enriched.maxLength = 131072;
            }
            if (apiLower.includes('probability') || labelLower.includes('probability')) {
                enriched.inputType = 'number';
                enriched.min = 0;
                enriched.max = 100;
                enriched.minMessage = 'Probability cannot be negative ';
                enriched.maxMessage = 'Probability cannot exceed 100';
            }

            // Set default values BEFORE multi-select initialization
            if (apiLower.includes('projectentrydate') || labelLower.includes('project entry date')) {
                enriched.value = new Date().toISOString().split('T')[0];
            }
            else if (apiLower.includes('requestedby') || labelLower.includes('requested by')) {
                if (enriched.isRecordPicker || field.dataType?.toLowerCase() === 'reference') {
                    enriched.value = USER_ID;
                } else {
                    enriched.value = this.currentUserName;
                }
            }

            // ✅ Initialize multi-select fields properly with empty array
            if (enriched.isMultiSelect) {
                enriched.options = (field.options || []).map(opt => ({ ...opt, checked: false }));
                enriched.value = []; // Initialize as empty array
                enriched.selectedDisplay = ''; // Set default display
            }

            // Add negative value validation for specific fields
            const nonNegativeFields = [
                'no_of_mobile_app_licenses__c',
                'no_of_employees__c',
                'no_of_devices_required__c',
                'customer_budget_price_expectation_usd__c',
                'project_estimated_value_usd__c'
            ];

            if (nonNegativeFields.includes(apiLower)) {
                enriched.min = 0;
                enriched.minMessage = 'Value cannot be negative';
            }

            return enriched;
        }).sort((a, b) => (a.sequence || 999999) - (b.sequence || 999999));

        console.log('DEBUG: Enriched fields after mapping:', JSON.stringify(this.fields));

        this.updateOpportunityField();

        this.loadReportingOptions().then(() => {
            this.isFieldsLoaded = true;
            this.maybeLoadQuoteValues();
        });
    }

    maybeLoadQuoteValues() {
        if (this.isFieldsLoaded && this.recordId) {
            this.loadQuoteValues();
            this.loadExistingIPQFiles();
        }
    }

    async loadReportingOptions() {
        try {
            const reportingUsers = await getReportingToUsers();
            console.log('DEBUG: Fetched reporting users:', JSON.stringify(reportingUsers));
            this.reportingOptions = reportingUsers.map(user => ({
                label: user.label,
                value: user.value
            }));

            this.fields = this.fields.map(field => {
                const labelLower = (field.label || '').toLowerCase();
                if (labelLower.includes('reporting to')) {
                    return {
                        ...field,
                        hasOptions: true,
                        isSinglePicklist: true,
                        isRecordPicker: false,
                        isMultiSelect: false,
                        options: this.reportingOptions,
                        readOnly: true,
                        value: this.reportingOptions.length > 0 ? this.reportingOptions[0].value : ''
                    };
                }
                return field;
            });

            console.log('DEBUG: Fields after updating reporting options:', JSON.stringify(this.fields));

            this.updateFieldVisibilities();
        } catch (error) {
            console.error('Error loading reporting users:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Failed to load reporting users.',
                    variant: 'error'
                })
            );
        }
    }

    async loadQuoteValues() {
        console.log('record id in loadQuoteValues ==>' + this.recordId);
        if (!this.recordId) return;

        const apiNames = this.fields.map(f => f.apiName).filter(api => api);

        if (apiNames.length === 0) return;

        try {
            const quoteValues = await getQuoteFieldValues({
                quoteId: this.recordId,
                fieldApiNames: apiNames
            });

            console.log('DEBUG: Fetched Quote values:', JSON.stringify(quoteValues));

            this.fields = this.fields.map(field => {
                let value = quoteValues[field.apiName];

                if (value !== undefined && value !== null) {
                    let newField = { ...field };

                    if (field.isMultiSelect && typeof value === 'string') {
                        // Split the semicolon-separated values
                        value = value.split(';').filter(v => v.trim());
                        newField.value = value;

                        console.log(`DEBUG: Multi-select field ${field.apiName} loaded with values:`, value); // ← Add this

                        newField.options = field.options.map(opt => ({
                            ...opt,
                            checked: value.includes(opt.value)
                        }));

                        newField.allSelected = value.length === field.options.length && field.options.length > 0;

                        newField.selectedDisplay = value.length > 0 ?
                            newField.options.filter(o => o.checked).map(o => o.label).join(', ') :
                            '';
                    } else {
                        newField.value = value;
                    }

                    if (field.dataType?.toLowerCase() === 'date') {
                        newField.displayValue = this.formatDateForDisplay(value);
                    }

                    return newField;
                }
                return field;
            });

            console.log('DEBUG: Fields after loading Quote values:', JSON.stringify(this.fields));

            this.updateFieldVisibilities();

        } catch (err) {
            console.error('Error loading Quote values', err);
        }
    }

    async loadExistingIPQFiles() {
    if (!this.recordId) return;

    try {
        const result = await getExistingIPQFiles({ quoteId: this.recordId });

        this.existingIPQFiles = result.map(file => ({
            documentId: file.ContentDocumentId,
            displayName: file.Title,
            isExisting: true   // flag to differentiate if needed later
        }));

        console.log('DEBUG: Loaded existing IPQ_ files:', this.existingIPQFiles);

    } catch (error) {
        console.error('Error loading existing IPQ files:', error);
        // Do not block the form – just log
    }
}

    // ──────────────────────────────────────────────
    // DEPENDENT FIELDS LOGIC – improved version
    // ──────────────────────────────────────────────
    updateFieldVisibilities() {
        console.log('DEBUG: Updating field visibilities. Current fields:', JSON.stringify(this.fields));

        this.fields = this.fields.map(field => {
            const labelLower = (field.label || '').toLowerCase().trim();
            let visible = true;
            let required = field.isRequired === true;

            const appField = this.fields.find(f =>
                (f.label || '').toLowerCase().includes('application')
            );

            let appValue = appField?.value || '';
            let appValues = Array.isArray(appValue) ? appValue : [appValue];
            let appLower = appValues
                .filter(v => v)
                .map(v => String(v).toLowerCase().trim());

            console.log('DEBUG: Dependent app values for visibility check:', JSON.stringify(appLower));

            if (labelLower.includes('smart home contoller')) {
                visible = appLower.some(val =>
                    val === 'smart home automation' ||
                    val.includes('smart home automation')
                );
                required = visible && (field.isRequired === true);
            } else if (labelLower.includes('acp integration - ixm link required')) {
                visible = appLower.some(val =>
                    val === 'access control' ||
                    val === 'time attendance + access control' ||
                    val === 'integration with panel' ||
                    val.includes('access control') ||
                    val.includes('time attendance + access control') ||
                    val.includes('integration with panel')
                );
                required = visible && (field.isRequired === true);
            } else if (labelLower.includes('acp name') || labelLower.includes('specify exact panel details-model')
            ) {
                const isacpinte = appLower.some(val =>
                    val === 'access control' ||
                    val === 'time attendance + access control' ||
                    val === 'integration with panel' ||
                    val.includes('access control') ||
                    val.includes('time attendance + access control') ||
                    val.includes('integration with panel')
                );
                const ixmField = this.fields.find(f =>
                    (f.label || '').toLowerCase().includes('acp integration - ixm link required')
                );
                const ixmValue = (ixmField?.value || '').toLowerCase().trim();
                console.log('DEBUG: Dependent IXM value for visibility:', ixmValue);
                console.log('DEBUG: Dependent IXM value for visibility isacpinte:', isacpinte);
                visible = ixmValue === 'yes' && isacpinte == true;
                required = visible && (field.isRequired === true);
            } else if (labelLower.includes('brief the customization requirement')) {
                const cust = this.getFieldByLabel('customization opportunity');
                const custValue = (cust?.value || '').toLowerCase().trim();
                console.log('DEBUG: Dependent customization value for visibility:', custValue);
                visible = custValue === 'yes';
                required = visible && field.isRequired;
            } else if (labelLower.includes('issues in current system')) {
                const install = this.getFieldByLabel('type of installation');
                const vals = this.normalizeValueToArray(install?.value);
                console.log('DEBUG: Dependent installation values for visibility:', JSON.stringify(vals));
                visible = vals.some(v =>
                    (v || '').toLowerCase().trim().includes('replacement of existing system')
                );
                required = visible && field.isRequired;
            } else if (
                labelLower.includes('competitor name') ||
                labelLower.includes('any advantages with competitor') ||
                labelLower.includes('existing fingerprint database templates available')
            ) {
                const comp = this.getFieldByLabel('competitors involved');
                const compValue = (comp?.value || '').toLowerCase().trim();
                console.log('DEBUG: Dependent competitors value for visibility:', compValue);
                visible = compValue === 'yes';
                required = visible && field.isRequired;
            } else if (labelLower.includes('fingerprint template format')) {
                const fp = this.getFieldByLabel('existing fingerprint database templates available');
                const fpValue = (fp?.value || '').toLowerCase().trim();
                console.log('DEBUG: Dependent fingerprint value for visibility:', fpValue);
                visible = fpValue === 'yes';
                required = visible && field.isRequired;
            } else if (labelLower.includes('reason for urgency')) {
                const fp = this.getFieldByLabel('ipq urgent');

                const fpValue = fp?.value; 

                console.log('DEBUG: IPQ Urgent value:', fpValue);
                console.log('DEBUG: IPQ Urgent  visible value:', (fpValue == 'Yes'));
                visible = fpValue == 'Yes';
                required = visible && field.isRequired;
            }

            if (!visible) {
                required = false;
            }

            console.log(`DEBUG: Field "${field.label}" visibility updated to: ${visible}, required: ${required}`);

            return { ...field, visible, required };
        });

        console.log('DEBUG: Fields after visibility update:', JSON.stringify(this.fields));
    }

    getFieldByLabel(partial) {
        return this.fields.find(f => (f.label || '').toLowerCase().includes(partial.toLowerCase()));
    }

    normalizeValueToArray(val) {
        if (Array.isArray(val)) return val;
        if (typeof val === 'string' && val) return [val];
        return [];
    }

    handleChange(event) {
        const apiName = event.target.name || event.target.dataset.field;
        if (!apiName) return;

        // Close any open multi-select dropdown when interacting with another field
        this.closeAllDropdowns();

        let value;
        const tag = event.target.tagName.toLowerCase();

        if (tag === 'lightning-input') {
            value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;
        } else if (tag === 'lightning-textarea') {
            value = event.target.value;
        } else if (tag === 'lightning-combobox') {
            value = event.detail.value;
        } else {
            return;
        }

        console.log(`DEBUG: Field "${apiName}" changed to:`, value);

        this.fields = this.fields.map(f =>
            f.apiName === apiName ? { ...f, value } : f
        );

        this.updateFieldVisibilities();

        // Validate the specific input field on change/blur
        const field = this.fields.find(f => f.apiName === apiName);
        if (field) {
            const input = event.target;
            if (input && typeof input.setCustomValidity === 'function') {
                input.setCustomValidity('');
                const isValueEmpty = !value || (typeof value === 'string' && String(value).trim() === '');
                
                let hasError = false;
                if (input.validity && input.validity.badInput) {
                    input.setCustomValidity('Please enter a numeric value');
                    hasError = true;
                } else if (field.required && isValueEmpty) {
                    input.setCustomValidity('This field is required');
                    hasError = true;
                }

                if (typeof input.reportValidity === 'function') {
                    input.reportValidity();
                }

                // Update styling classes in state
                this.fields = this.fields.map(f => {
                    if (f.apiName === apiName) {
                        return {
                            ...f,
                            errorClass: hasError ? 'slds-has-error' : '',
                            formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                            inputClass: hasError ? 'slds-input slds-has-error' : 'slds-input'
                        };
                    }
                    return f;
                });
            }
        }
    }

    handleRecordPickerChange(event) {
        const apiName = event.target.dataset.field || event.target.fieldName || event.target.name;
        const value = event.detail.recordId;

        this.closeAllDropdowns();

        console.log(`DEBUG: Record picker field "${apiName}" changed to:`, value);

        if (!apiName) {
            console.warn('WARNING: Record picker event had no apiName – check data-field attribute');
            return;
        }

        this.fields = this.fields.map(f =>
            f.apiName === apiName ? { ...f, value } : f
        );

        this.updateFieldVisibilities();

        // Validate the record picker input on change
        const field = this.fields.find(f => f.apiName === apiName);
        if (field) {
            const input = event.target;
            if (input && typeof input.setCustomValidity === 'function') {
                input.setCustomValidity('');
                const isValueEmpty = !value || (typeof value === 'string' && String(value).trim() === '');

                let hasError = false;
                if (field.required && isValueEmpty) {
                    input.setCustomValidity('This field is required');
                    hasError = true;
                }

                if (typeof input.reportValidity === 'function') {
                    input.reportValidity();
                }

                this.fields = this.fields.map(f => {
                    if (f.apiName === apiName) {
                        return {
                            ...f,
                            errorClass: hasError ? 'slds-has-error' : '',
                            formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                            inputClass: hasError ? 'slds-input slds-has-error' : 'slds-input'
                        };
                    }
                    return f;
                });
            }
        }

        // Multi SI: When System Integrator account changes, fetch its address
        if (this._actionType === 'Multi_SI_IPQ_Clone' &&
            apiName.toLowerCase() === 'quoteaccountid') {

            if (value) {
                this.populateAddressFromAccount(value);
            } else {
                this.accountAddressData = {};
            }
        }
    }

    // NEW METHOD: Fetch address from selected account and populate form fields (if visible) + store for save
    async populateAddressFromAccount(accountId) {
        try {
            console.log('DEBUG: Fetching address details for account Id:', accountId);

            const addressData = await getAccountAddress({ accountId });
            console.log('DEBUG: Received account address data:', JSON.stringify(addressData));

            // 1. Update any address fields that exist in the form (so user sees the values)
            this.fields = this.fields.map(field => {
                const apiLower = field.apiName?.toLowerCase() || '';
                let newValue = null;

                switch (apiLower) {
                    case 'billingname': newValue = addressData.BillingName; break;
                    case 'billingstreet': newValue = addressData.BillingStreet; break;
                    case 'billingcity': newValue = addressData.BillingCity; break;
                    case 'billingstate': newValue = addressData.BillingState; break;
                    case 'billingpostalcode': newValue = addressData.BillingPostalCode; break;
                    case 'billingcountry': newValue = addressData.BillingCountry; break;
                    case 'shippingname': newValue = addressData.ShippingName; break;
                    case 'shippingstreet': newValue = addressData.ShippingStreet; break;
                    case 'shippingcity': newValue = addressData.ShippingCity; break;
                    case 'shippingstate': newValue = addressData.ShippingState; break;
                    case 'shippingpostalcode': newValue = addressData.ShippingPostalCode; break;
                    case 'shippingcountry': newValue = addressData.ShippingCountry; break;
                }

                if (newValue !== null && newValue !== undefined) {
                    console.log(`DEBUG: Auto-populated visible field ${field.apiName} = ${newValue}`);
                    return { ...field, value: newValue };
                }
                return field;
            });

            // 2. Store full address data so it is guaranteed to be added to the new Quote (even if fields are not in mdt)
            this.accountAddressData = { ...addressData };

            this.updateFieldVisibilities();

        } catch (error) {
            console.error('Error fetching account address:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Failed to load address details for the selected account.',
                    variant: 'error'
                })
            );
        }
    }

    closeAllDropdowns() {
        if (this.openDropdownField) {
            this.fields = this.fields.map(f => ({ ...f, dropdownHidden: true }));
            this.openDropdownField = null;
            this.removeOutsideClickListener();
        }
    }

    toggleMultiSelectDropdown(event) {
        event.stopPropagation();
        const apiName = event.currentTarget.dataset.field;
        const field = this.fields.find(f => f.apiName === apiName);
        const wasHidden = field.dropdownHidden;
        // Calculate dropdown position
        let dropdownPosition = 'below';
        if (wasHidden) {
            const triggerElement = event.currentTarget;
            const rect = triggerElement.getBoundingClientRect();
            const dropdownHeight = 320; // Approximate height from CSS
            const viewportHeight = window.innerHeight;
            const spaceBelow = viewportHeight - rect.bottom;
            const spaceAbove = rect.top;

            if (spaceBelow < dropdownHeight && spaceAbove > spaceBelow) {
                dropdownPosition = 'above';
            }
        }

        this.fields = this.fields.map(f => {
            if (f.apiName === apiName) {
                return { ...f, dropdownHidden: !f.dropdownHidden, dropdownPosition };
            }
            return { ...f, dropdownHidden: true };
        });

        if (wasHidden) {
            this.openDropdownField = apiName;
            this.addOutsideClickListener();
        } else {
            this.openDropdownField = null;
            this.removeOutsideClickListener();
        }
    }

    handleSelectAll(event) {
        const apiName = event.currentTarget.dataset.field;
        const checked = event.currentTarget.checked;

        console.log(`DEBUG: Select all for "${apiName}" toggled to: ${checked}`);

        this.fields = this.fields.map(f => {
            if (f.apiName !== apiName) return f;

            const options = f.options.map(opt => ({ ...opt, checked }));
            const values = checked ? options.map(o => o.value) : [];
            const display = checked ? options.map(o => o.label).join(', ') : '';

            const isValueEmpty = values.length === 0;
            const hasError = f.required && isValueEmpty;

            return {
                ...f,
                options,
                allSelected: checked,
                selectedDisplay: display,
                value: values,
                errorClass: hasError ? 'slds-has-error' : '',
                formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                inputClass: hasError ? 'slds-input slds-has-error' : 'slds-input'
            };
        });

        this.updateFieldVisibilities();
    }

    handleMultiCheckboxChange(event) {
        const apiName = event.currentTarget.dataset.field;
        const value = event.currentTarget.value;
        const checked = event.currentTarget.checked;

        console.log(`DEBUG: Multi-checkbox "${apiName}" item "${value}" changed to: ${checked}`);

        this.fields = this.fields.map(f => {
            if (f.apiName !== apiName) return f;

            const options = f.options.map(opt =>
                opt.value === value ? { ...opt, checked } : opt
            );

            const selectedValues = options.filter(o => o.checked).map(o => o.value);
            const allSelected = selectedValues.length === options.length;
            const display = selectedValues.length > 0
                ? options.filter(o => o.checked).map(o => o.label).join(', ')
                : '';

            const isValueEmpty = selectedValues.length === 0;
            const hasError = f.required && isValueEmpty;

            return {
                ...f,
                options,
                allSelected,
                selectedDisplay: display,
                value: selectedValues,
                errorClass: hasError ? 'slds-has-error' : '',
                formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                inputClass: hasError ? 'slds-input slds-has-error' : 'slds-input'
            };
        });

        this.updateFieldVisibilities();
    }

    // UPDATED: Getter for dynamic button label (uses this._actionType) + NEW Multi SI support
    get submitButtonLabel() {
        if (this._actionType === 'Multi_SI_IPQ_Clone') {
            //return 'Clone Multi SI Quote with IPQ';
            return 'Submit Multi SI Quote';
        } else if (this._actionType === 'Clone_With_IPQ_Re_Initiation') {
            return 'Submit Updated Form';
        }
        return 'Submit';
    }

    // UPDATED: Draft button visibility – now shown for normal Submit AND Clone_With_IPQ_Re_Initiation
    get showDraftButton() {
        return this._actionType !== 'Multi_SI_IPQ_Clone';
    }

    // NEW: Reusable form validation
    validateInputs() {
        const inputs = this.template.querySelectorAll('lightning-input, lightning-combobox, lightning-textarea');
        let allValid = true;

        inputs.forEach(input => {
            input.setCustomValidity('');
            const value = input.value;
            const isValueEmpty = !value || (typeof value === 'string' && value.trim() === '');

        // 2. CHECK FOR BAD INPUT FIRST (e.g., letters in a number field)
        // This prevents the "Required" error from showing when the input is just invalid
        console.log('value--'+value);
        console.log('input.validity '+input.validity);
            if (input.validity && input.validity.badInput) {
                input.setCustomValidity('Please enter a numeric value');
            } 
            // 3. Check for Required Field Error
            else if (input.required && isValueEmpty) {
                input.setCustomValidity('This field is required');
            }
            if (!input.checkValidity()) {
                allValid = false;
            }
            input.reportValidity();
        });
        return allValid;
    }

    // UPDATED: handleSave (now uses validateInputs + original logic untouched)
    async handleSave() {
        if (!this.validateInputs()) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Invalid input',
                    message: 'Please enter a valid value in the highlighted fields.',
                    variant: 'error'
                })
            );
            return;
        }

        const fieldValues = {};
        this.fields.forEach(f => {
            if (f.value !== undefined && f.value !== null && f.value !== '') {
                if (f.isMultiSelect && Array.isArray(f.value)) {
                    fieldValues[f.apiName] = f.value.join(';');
                } else {
                    fieldValues[f.apiName] = f.value;
                }
            }
        });
       // fieldValues.IPQ_Submitted__c = true;

        // 🔥 NEW – EXACT REQUIREMENT
        if (this._actionType !== 'Multi_SI_IPQ_Clone') {
            fieldValues.IPQ_Sub_Stage__c = 'IPQ Submitted';
        }

        // NEW: In Multi SI scenario, ensure the address details of the SELECTED account are added to the new quote
        if (this._actionType === 'Multi_SI_IPQ_Clone' && Object.keys(this.accountAddressData || {}).length > 0) {
            console.log('DEBUG: Merging account address data into fieldValues for new quote');
            Object.keys(this.accountAddressData).forEach(key => {
                if (this.accountAddressData[key] !== undefined && this.accountAddressData[key] !== null) {
                    fieldValues[key] = this.accountAddressData[key];
                }
            });
        }

        if (Object.keys(fieldValues).length === 0 && this.uploadedFiles.length === 0) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Info',
                    message: 'No changes to save.',
                    variant: 'info'
                })
            );
            return;
        }

        try {
            console.log('actionType == >' + this._actionType);
            if (this._actionType === 'Clone_With_IPQ_Re_Initiation') {
                // NEW: Clone Mode Logic
                console.log('DEBUG: Entering clone mode with fieldValues:', JSON.stringify(fieldValues));

                // Fetch base Quote fields for cloning (only in clone mode)
                const quoteFieldsToCopy = [
                    'Name', 'OpportunityId', 'QuoteAccountId', 'Status', 'ExpirationDate',
                    'Review_Requested_for__c', 'Additional__c', 'ContactId', 'BillingName',
                    'BillingCountry', 'BillingStreet', 'BillingCity', 'BillingState',
                    'BillingPostalCode', 'ShippingName', 'ShippingCountry', 'ShippingStreet',
                    'ShippingCity', 'ShippingState', 'ShippingPostalCode', 'Pricebook2Id',
                    'CurrencyIsoCode'
                ];
                const baseQuoteValues = await getQuoteFieldValues({ quoteId: this.recordId, fieldApiNames: quoteFieldsToCopy });
                console.log('DEBUG: Sending to cloneQuoteWithIPQ → contentDocumentIds:', this.contentDocumentIdsForClone);
                console.log('DEBUG: existingIPQFiles count:', this.existingIPQFiles.length);
                console.log('DEBUG: uploadedFiles count:', this.uploadedFiles.length);
                // UPDATED: Pass isDraft: false so original gets updated to "Proposal Revision"
                const newQuoteId = await cloneQuoteWithIPQ({
                    originalQuoteId: this.recordId,
                    baseQuoteFields: baseQuoteValues,
                    ipqFields: fieldValues,
                    contentDocumentIds: this.uploadedFiles.map(file => file.documentId),
                    isMultiSI: false,
                    isDraft: false
                });

                // Clear uploaded files after clone
                this.uploadedFiles = [];

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote cloned successfully with IPQ. Redirecting...',
                        variant: 'success'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());

                // Redirect to NEW quote (safer with setTimeout)
                setTimeout(() => {
                    window.location.href = `/lightning/r/Quote/${newQuoteId}/view`;
                }, 500);
            }
            else if (this._actionType === 'Multi_SI_IPQ_Clone') {
                // UPDATED: Enhanced Clone Mode Logic + NEW Multi SI support + Billing validation + Sub-stage copy
                console.log('DEBUG: Entering clone mode with fieldValues:', JSON.stringify(fieldValues));

                // Fetch base Quote fields for cloning (only in clone mode)
                const quoteFieldsToCopy = [
                    'Name', 'OpportunityId', 'QuoteAccountId', 'Status', 'ExpirationDate',
                    'Review_Requested_for__c', 'Additional__c', 'ContactId', 'BillingName',
                    'BillingCountry', 'BillingStreet', 'BillingCity', 'BillingState',
                    'BillingPostalCode', 'ShippingName', 'ShippingCountry', 'ShippingStreet',
                    'ShippingCity', 'ShippingState', 'ShippingPostalCode', 'Pricebook2Id',
                    'CurrencyIsoCode', 'IPQ_Sub_Stage__c'
                ];
                const baseQuoteValues = await getQuoteFieldValues({ quoteId: this.recordId, fieldApiNames: quoteFieldsToCopy });

                // NEW: Validation for Billing Account Name (must be different from original)
                console.log('DEBUG: Original Billing Name:', baseQuoteValues['QuoteAccountId']);
                console.log('DEBUG: New Billing Name:', fieldValues['QuoteAccountId']);
                const originalBillingName = baseQuoteValues['QuoteAccountId'];
                const newBillingName = fieldValues['QuoteAccountId'] || '';
                if (newBillingName === originalBillingName && originalBillingName && newBillingName.trim() !== '') {
                    this.dispatchEvent(
                        new ShowToastEvent({
                            title: 'Validation Error',
                            message: 'Billing Account Name must be different from the original quote.',
                            variant: 'error'
                        })
                    );
                    return;
                }
                console.log('DEBUG: Sending to cloneQuoteWithIPQ → contentDocumentIds:', this.contentDocumentIdsForClone);
                console.log('DEBUG: existingIPQFiles count:', this.existingIPQFiles.length);
                console.log('DEBUG: uploadedFiles count:', this.uploadedFiles.length);
                // UPDATED: Pass isDraft: false (submit mode)
                const isMultiSI = this._actionType === 'Multi_SI_IPQ_Clone';
                const newQuoteId = await cloneQuoteWithIPQ({
                    originalQuoteId: this.recordId,
                    baseQuoteFields: baseQuoteValues,
                    ipqFields: fieldValues,
                    contentDocumentIds: this.uploadedFiles.map(file => file.documentId),
                    isMultiSI: isMultiSI,
                    isDraft: false
                });

                this.uploadedFiles = [];

                const successMessage = isMultiSI
                    ? 'Multi SI Quote cloned successfully with IPQ. Redirecting...'
                    : 'Quote cloned successfully with IPQ. Redirecting...';

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: successMessage,
                        variant: 'success'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());

                setTimeout(() => {
                    window.location.href = `/lightning/r/Quote/${newQuoteId}/view`;
                }, 500);

            } else {
                // EXISTING: Normal Update Mode (unchanged)
                if (Object.keys(fieldValues).length > 0) {
                    await updateQuoteFields({
                        quoteId: this.recordId,
                        fieldValues: fieldValues
                    });
                }

                if (this.uploadedFiles.length > 0) {
                    const contentDocumentIds = this.uploadedFiles.map(file => file.documentId);
                    await saveAttachments({
                        quoteId: this.recordId,
                        contentDocumentIds: contentDocumentIds
                    });
                    this.uploadedFiles = []; // Clear after save
                }

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote updated successfully',
                        variant: 'success'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());

                this.fields = this.fields.map(f => ({ ...f, errorClass: '' }));

                // FIXED: Safe refresh after modal is fully closed (prevents modal re-opening)
                setTimeout(() => {
                    window.location.href = `/lightning/r/${this.recordId}/view`;
                }, 500);
            }

            // Common: Reset form errors
            this.fields = this.fields.map(f => ({ ...f, errorClass: '' }));

        } catch (error) {
            console.error('Save failed', error);
            const message = error.body?.message || 'An error occurred while saving.';

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error saving Quote',
                    message: message,
                    variant: 'error'
                })
            );
        }
    }

    // UPDATED: Save as Draft handler – now supports Clone_With_IPQ_Re_Initiation (full clone logic but as draft)
    async handleSaveAsDraft() {
        // if (!this.validateInputs()) {
        //     this.dispatchEvent(
        //         new ShowToastEvent({
        //             title: 'Invalid input',
        //             message: 'Please enter a valid value in the highlighted fields.',
        //             variant: 'error'
        //         })
        //     );
        //     return;
        // }

        const fieldValues = {};
        this.fields.forEach(f => {
            if (f.value !== undefined && f.value !== null && f.value !== '') {
                if (f.isMultiSelect && Array.isArray(f.value)) {
                    fieldValues[f.apiName] = f.value.join(';');
                } else {
                    fieldValues[f.apiName] = f.value;
                }
            }
        });
        fieldValues.IPQ_Sub_Stage__c = 'IPQ Draft';

        if (Object.keys(fieldValues).length === 0 && this.uploadedFiles.length === 0) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Info',
                    message: 'No changes to save.',
                    variant: 'info'
                })
            );
            return;
        }

        try {
                        if (this._actionType === 'Clone_With_IPQ_Re_Initiation') {
                // Draft Clone Mode
                console.log('DEBUG: Entering draft clone mode with fieldValues:', JSON.stringify(fieldValues));

                const quoteFieldsToCopy = [
                    'Name', 'OpportunityId', 'QuoteAccountId', 'Status', 'ExpirationDate',
                    'Review_Requested_for__c', 'Additional__c', 'ContactId', 'BillingName',
                    'BillingCountry', 'BillingStreet', 'BillingCity', 'BillingState',
                    'BillingPostalCode', 'ShippingName', 'ShippingCountry', 'ShippingStreet',
                    'ShippingCity', 'ShippingState', 'ShippingPostalCode', 'Pricebook2Id',
                    'CurrencyIsoCode'
                ];

                const baseQuoteValues = await getQuoteFieldValues({ 
                    quoteId: this.recordId, 
                    fieldApiNames: quoteFieldsToCopy 
                });

                console.log('DEBUG: Sending to cloneQuoteWithIPQ (Draft) → contentDocumentIds:', this.contentDocumentIdsForClone);
                console.log('DEBUG: existingIPQFiles count:', this.existingIPQFiles.length);
                console.log('DEBUG: uploadedFiles count:', this.uploadedFiles.length);

                const newQuoteId = await cloneQuoteWithIPQ({
                    originalQuoteId: this.recordId,
                    baseQuoteFields: baseQuoteValues,
                    ipqFields: fieldValues,
                    contentDocumentIds: this.uploadedFiles.map(file => file.documentId),
                    isMultiSI: false,
                    isDraft: true
                });

                this.uploadedFiles = [];

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote cloned successfully as draft with IPQ. Redirecting...',
                        variant: 'success'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());

                setTimeout(() => {
                    window.location.href = `/lightning/r/Quote/${newQuoteId}/view`;
                }, 500);
            } else {
                // EXISTING: Normal Update Mode (draft on current quote)
                if (Object.keys(fieldValues).length > 0) {
                    await updateQuoteFields({
                        quoteId: this.recordId,
                        fieldValues: fieldValues
                    });
                }
                if (this.uploadedFiles.length > 0) {
                    const contentDocumentIds = this.uploadedFiles.map(file => file.documentId);
                    await saveAttachments({
                        quoteId: this.recordId,
                        contentDocumentIds: contentDocumentIds
                    });
                    this.uploadedFiles = [];
                }

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote saved as draft successfully',
                        variant: 'success'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());
                this.fields = this.fields.map(f => ({ ...f, errorClass: '' }));

                setTimeout(() => {
                    window.location.href = `/lightning/r/${this.recordId}/view`;
                }, 500);
            }

        } catch (error) {
            console.error('Save as Draft failed', error);
            const message = error.body?.message || 'An error occurred while saving as draft.';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error saving as Draft',
                    message: message,
                    variant: 'error'
                })
            );
        }
    }

    // NEW: Show confirmation popup when Submit button is clicked
    handleSubmitClick() {
        if (!this.validateCurrentStep()) {
            return; // Stop navigation if validation fails
        }
        this.showSubmitConfirmation = true;
    }

    // NEW: Confirm -> run original submit logic
    handleConfirmSubmit() {

        this.showSubmitConfirmation = false;
        this.handleSave();
    }

    // NEW: Cancel -> just close popup and return to form
    handleCancelSubmit() {
        this.showSubmitConfirmation = false;
    }

    handleReset() {
        console.log('DEBUG: Resetting form fields'); // Added log for reset (potential cancel action)
        this.fields = this.fields.map(f => ({
            ...f,
            value: f.isMultiSelect ? [] : '',
            errorClass: '',
            selectedDisplay: f.isMultiSelect ? '' : '',
            allSelected: false,
            options: f.options ? f.options.map(o => ({ ...o, checked: false })) : f.options,
            dropdownHidden: true
        }));
        this.formErrors = {};
        this.uploadedFiles = [];
        this.accountAddressData = {};   // NEW: clear stored address data on reset
        // restore default values
        this.setRequestedByDefault();
        this.updateOpportunityField();
        this.updateFieldVisibilities();
        this.fields = this.fields.map(f => {
            const labelLower = (f.label || '').toLowerCase();
            if (labelLower.includes('reporting to') && this.reportingOptions.length > 0) {
                return { ...f, value: this.reportingOptions[0].value };
            }
            return f;
        }
        );
        // restore Project Entry Date
        this.fields = this.fields.map(f => {
            const apiLower = f.apiName?.toLowerCase() || '';
            const labelLower = f.label?.toLowerCase() || '';

            if (apiLower.includes('projectentrydate') || labelLower.includes('project entry date')) {
                return { ...f, value: new Date().toISOString().split('T')[0] };
            }

            return f;
        });
    }

        handleUploadFinished(event) {
        const uploaded = event.detail.files;
        
        let newFiles = uploaded.map(file => {
            let name = file.name;
            let dotIndex = name.lastIndexOf('.');
            let baseName = dotIndex > -1 ? name.substring(0, dotIndex) : name;
            let extension = dotIndex > -1 ? name.substring(dotIndex) : '';
            let displayName = baseName + '_IPQ' + extension;
            return {
                originalName: name,
                displayName: displayName,
                documentId: file.documentId
            };
        });
        this.uploadedFiles = [...this.uploadedFiles, ...newFiles];
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: uploaded.length + ' file(s) uploaded. They will be attached on save.',
                variant: 'success'
            })
        );
    }

    // handleUploadFinished(event) {
    //     const uploaded = event.detail.files;
    //     let newFiles = uploaded.map(file => {
    //         let name = file.name;
    //         let dotIndex = name.lastIndexOf('.');
    //         let baseName = dotIndex > -1 ? name.substring(0, dotIndex) : name;
    //         let extension = dotIndex > -1 ? name.substring(dotIndex) : '';
    //         let displayName = baseName + '_IPQ' + extension;
    //         return {
    //             originalName: name,
    //             displayName: displayName,
    //             documentId: file.documentId
    //         };
    //     });
    //     this.uploadedFiles = [...this.uploadedFiles, ...newFiles];
    //     this.dispatchEvent(
    //         new ShowToastEvent({
    //             title: 'Success',
    //             message: uploaded.length + ' file(s) uploaded. They will be attached on save.',
    //             variant: 'success'
    //         })
    //     );
    // }

    handleUploadFinished(event) {
        const uploaded = event.detail.files;
        let newFiles = uploaded.map(file => {
            let originalName = file.name;
            let prefixedName = originalName.startsWith('IPQ_')
                ? originalName
                : 'IPQ_' + originalName;
            return {
                originalName: originalName,
                displayName: prefixedName,
                documentId: file.documentId
            };
        });
        this.uploadedFiles = [...this.uploadedFiles, ...newFiles];

        // Rename the actual ContentDocument title in Salesforce
        const renamePromises = newFiles.map(file =>
            renameContentDocument({
                contentDocumentId: file.documentId,
                newTitle: file.displayName
            })
        );

        Promise.all(renamePromises)
            .then(() => {
                console.log('DEBUG: All files renamed with IPQ_ prefix successfully');
            })
            .catch(error => {
                console.error('Error renaming files:', error);
            });

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: uploaded.length + ' file(s) uploaded with IPQ_ prefix.',
                variant: 'success'
            })
        );
    }

    async handleRemoveFile(event) {
    const documentId = event.currentTarget.dataset.id;
    try {
        await deleteFile({ contentDocumentId: documentId });

        // Remove from both arrays
        this.uploadedFiles = this.uploadedFiles.filter(f => f.documentId !== documentId);
        this.existingIPQFiles = this.existingIPQFiles.filter(f => f.documentId !== documentId);

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'File removed successfully.',
                variant: 'success'
            })
        );
    } catch (error) {
        console.error('Error removing file', error);
        this.dispatchEvent(
                new ShowToastEvent({ title: 'Error', message: 'Failed to remove file.', variant: 'error' })
        );
    }
}

    // === UPDATED: Combined getter for displayed files ===
    get allUploadedFiles() {
        return [...this.existingIPQFiles, ...this.uploadedFiles];
    }

    get hasUploadedFiles() {
        return this.allUploadedFiles.length > 0;
    }

    updateOpportunityField() {
        if (!this.opportunityName) return;

        this.fields = this.fields.map(f => {
            const apiLower = f.apiName?.toLowerCase() || '';
            const labelLower = f.label?.toLowerCase() || '';

            if (apiLower.includes('opportunityid') ||
                labelLower.includes('project (opportunity) name') ) {
                return { ...f, value: this.opportunityName };
            }
            if (apiLower.includes('quoteaccountid') ||
                labelLower.includes('system integrator / distributor')) {
                return { ...f, value: this.systemIntegrator };
            }
            if (apiLower.includes('end_customer__c') ||
                labelLower.includes('end user name')) {
                return { ...f, value: this.endUser };
            }
            // Auto-populate Country from Account BillingCountry
            if (apiLower === 'billingcountry' || labelLower === 'country') {
                if (this.accountBillingCountry) {
                    return { ...f, value: this.accountBillingCountry };
                }
            }
            // Auto-populate Probability from Opportunity.Probability
            if (apiLower.includes('probability') || labelLower.includes('probability')) {
                if (this.opportunityProbability !== null && this.opportunityProbability !== undefined) {
                    return { ...f, value: String(this.opportunityProbability) };
                }
            }
            console.log('DEBUG: Opportunity field not found:', apiLower, labelLower);
            // Auto-populate Region from Opportunity.Region__c
            if (apiLower.includes('region__c') || labelLower.includes('region')) {

                console.log('DEBUG: Opportunity Region:', this.opportunityRegion);
                if (this.opportunityRegion) {
                    return { ...f, value: this.opportunityRegion };
                }
            }

            return f;
        });

        console.log('DEBUG: Fields after updating opportunity-related values:', JSON.stringify(this.fields));
    }

    setRequestedByDefault() {
        this.fields = this.fields.map(f => {
            const apiLower = f.apiName?.toLowerCase() || '';
            const labelLower = f.label?.toLowerCase() || '';
            if ((apiLower.includes('requestedby') || labelLower.includes('requested by')) &&
                !f.isRecordPicker && f.dataType?.toLowerCase() !== 'reference') {
                return { ...f, value: this.currentUserName };
            }
            return f;
        });

        console.log('DEBUG: Fields after setting requested by default:', JSON.stringify(this.fields));
    }

    formatDateForDisplay(isoDate) {
        if (!isoDate) return '';
        // isoDate can be '2025-04-10' or full ISO with time
        const date = new Date(isoDate);
        if (isNaN(date.getTime())) return isoDate; // fallback

        const month = String(date.getMonth() + 1).padStart(2, '0');
        const day = String(date.getDate()).padStart(2, '0');
        const year = date.getFullYear();

        return `${month}/${day}/${year}`;
    }

    handleDropdownClick(event) {
        event.stopPropagation();
    }

    mapSectionToStep(sectionName) {
        const normalized = (sectionName || '').toLowerCase().trim();
        if (this.SECTION_STEP_MAP[normalized]) {
            return this.SECTION_STEP_MAP[normalized];
        }

        // Normalize by collapsing non-letters to spaces and retry (e.g., "Customer-Project Details")
        const condensed = normalized.replace(/[^a-z]+/g, ' ').trim();
        if (this.SECTION_STEP_MAP[condensed]) {
            return this.SECTION_STEP_MAP[condensed];
        }

        // Fallback: contains match for slight wording differences
        for (const key of Object.keys(this.SECTION_STEP_MAP)) {
            if (normalized.includes(key) || condensed.includes(key)) {
                return this.SECTION_STEP_MAP[key];
            }
        }

        // Default to first step to keep field visible
        return 'step1';
    }

    mapDataType(type) {
        const t = type?.toLowerCase() || '';
        if (t === 'date') return 'date';
        if (t === 'number' || t === 'currency' || t === 'percent') return t;
        if (t === 'checkbox') return 'checkbox';
        if (t === 'textarea' || t === 'long text area') return 'textarea';
        return 'text';
    }

    // ──────────────────────────────────────────────
    // MULTI-STEP NAVIGATION LOGIC
    // ──────────────────────────────────────────────

    get currentStepValue() {
        return this.currentStep;
    }

    get isStep1() { return this.currentStep === 'step1'; }
    get isStep2() { return this.currentStep === 'step2'; }
    get isStep3() { return this.currentStep === 'step3'; }

    get step1Fields() {
        return this.fields.filter(f => f.section === 'step1');
    }
    get step2Fields() {
        return this.fields.filter(f => f.section === 'step2');
    }
    get step3Fields() {
        return this.fields.filter(f => f.section === 'step3');
    }

    handleStepClick(event) {
        this.currentStep = event.target.value;
    }

    goToStep1() { this.currentStep = 'step1'; }
    goToStep2() { this.currentStep = 'step2'; }
    goToStep3() { this.currentStep = 'step3'; }


    // Add this method to validate current step's required fields
    validateCurrentStep() {
        let currentStepFields;

        // Get fields for current step
        if (this.currentStep === 'step1') {
            currentStepFields = this.step1Fields;
        } else if (this.currentStep === 'step2') {
            currentStepFields = this.step2Fields;
        } else if (this.currentStep === 'step3') {
            currentStepFields = this.step3Fields;
        }

        let allValid = true;
        const errors = [];

        // ── PASS 1: Validate field DATA (works for all field types including multi-select) ──
        currentStepFields.forEach(field => {
            if (!field.visible || !field.required) return;

            let isEmpty = false;

            if (field.isMultiSelect) {
                    // For multi-select, check if array is empty
                isEmpty = !Array.isArray(field.value) || field.value.length === 0;
                }
                 else {
                    // For other fields, check if value is empty
                isEmpty = !field.value || (typeof field.value === 'string' && field.value.trim() === '');
            }

            if (isEmpty) {
                allValid = false;
                errors.push(field.label);
            }
        });

        // ── PASS 2: Validate DOM inputs (catches badInput like letters in number fields) ──
        const inputs = this.template.querySelectorAll(
            'lightning-input, lightning-textarea, lightning-combobox, lightning-record-picker'
        );
        inputs.forEach(input => {
            const fieldApiName = input.name || input.dataset?.field;
            const field = currentStepFields.find(f => f.apiName === fieldApiName);

            if (!field || !field.visible) return;

            input.setCustomValidity('');

            if (input.validity && input.validity.badInput) {
                input.setCustomValidity('Please enter a numeric value');
                allValid = false;
                if (!errors.includes(field.label)) errors.push(field.label);
            } else if (field.required && (!input.value || (typeof input.value === 'string' && input.value.trim() === ''))) {
                input.setCustomValidity('This field is required');
                allValid = false;
                if (!errors.includes(field.label)) errors.push(field.label);
            }

            input.reportValidity();
        });

        // ── PASS 3: Apply error styling ONLY if invalid, then fire toast ──
        if (!allValid) {
            // Build a set of field apiNames that have errors (from data validation in Pass 1)
            const errorApiNames = new Set();
            currentStepFields.forEach(field => {
                if (!field.visible || !field.required) return;

                let isEmpty = false;
                if (field.isMultiSelect) {
                    isEmpty = !Array.isArray(field.value) || field.value.length === 0;
                } else {
                    isEmpty = !field.value || (typeof field.value === 'string' && field.value.trim() === '');
                }

                // Also check DOM validity for non-multiselect fields
                if (!field.isMultiSelect) {
                    const inputEl = this.template.querySelector(
                        `lightning-input[name="${field.apiName}"], lightning-combobox[name="${field.apiName}"], lightning-textarea[name="${field.apiName}"]`
                    );
                    if (inputEl && inputEl.validity && inputEl.validity.badInput) {
                        isEmpty = true;
                    }
                }

                if (isEmpty) {
                    errorApiNames.add(field.apiName);
                }
            });

            // Apply error classes based on errorApiNames set (not DOM checkValidity)
            this.fields = this.fields.map(f => {
                const isInCurrentStep = currentStepFields.some(csf => csf.apiName === f.apiName);
                if (!isInCurrentStep || !f.visible) return f;

                const hasError = errorApiNames.has(f.apiName);
                return {
                    ...f,
                    errorClass: hasError ? 'slds-has-error' : '',
                    formElementClass: hasError ? 'slds-form-element slds-has-error' : 'slds-form-element',
                    inputClass: hasError ? 'slds-input slds-has-error' : 'slds-input'
                };
            });

            // Fire toast AFTER fields update (use setTimeout to ensure re-render doesn't swallow it)
            setTimeout(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Validation Error',
                        message: `Please fill in all required fields before proceeding.${errors.length > 0 ? ' Missing: ' + errors.join(', ') : ''}`,
                        variant: 'error'
                    })
                );
            }, 0);
        }

        return allValid;
    }

    // Getter for form element class (includes error state)
    get formElementClass() {
        return this.fields.map(field => {
            let classes = 'slds-form-element';
            if (field.errorClass) {
                classes += ' ' + field.errorClass;
            }
            return classes;
        });
    }

    // Getter for input class (includes error state for the input itself)
    get inputClass() {
        return this.fields.map(field => {
            let classes = 'slds-input';
            if (field.errorClass) {
                classes += ' slds-has-error';
            }
            return classes;
        });
    }


    handleNext() {
        // Validate current step before allowing navigation
        if (!this.validateCurrentStep()) {
            return; // Stop navigation if validation fails
        }

        // Clear any error classes from fields
        this.fields = this.fields.map(f => ({ ...f, errorClass: '' }));

        // Proceed to next step
        if (this.currentStep === 'step1') {
            this.currentStep = 'step2';
        } else if (this.currentStep === 'step2') {
            this.currentStep = 'step3';
        }

        // Keep the form scrolled to top for the new step
        this.scrollToTop();
    }

    handlePrev() {
        if (this.currentStep === 'step2') this.currentStep = 'step1';
        else if (this.currentStep === 'step3') this.currentStep = 'step2';

        // Keep the form scrolled to top for the previous step as well
        this.scrollToTop();
    }

    // Utility to ensure the main scroll container starts at top on step changes
    scrollToTop() {
        const mainContainer = this.template.querySelector('.main-container');
        if (mainContainer) {
            mainContainer.scrollTop = 0;
        }

        // Also ensure the page scroll position is reset inside modal area
        const modalContent = this.template.querySelector('.slds-modal__content');
        if (modalContent) {
            modalContent.scrollTop = 0;
        }
    }

    renderedCallback() {
        if (!this.isLoaded) {
            const style = document.createElement('style');
            style.textContent = `
            /* ================================================
               MODAL CONTAINER - MATCH 94VW LAYOUT
               ================================================ */
            
            .slds-modal__container {
                // height: auto !important;
                overflow: hidden !important;
            }
            
            .slds-modal_small .slds-modal__container {
        width: 60% !important;
        max-width: 52.0625rem !important;
        min-width: 40rem !important;
        }
            
            .slds-modal_medium .slds-modal__container,
            .uiModal--medium .modal-container {
                width: 94vw !important;
                max-width: 94vw !important;
            }
           
            /* ================================================
               MODAL CONTENT - FLEXBOX LAYOUT
               ================================================ */
            
            .slds-modal__content {
              display: flex !important;
                height: auto !important;        
                 flex-direction: column !important;   
                overflow: visible !important;            
            }

            /* Ensure dropdown lists inside modal can scroll without parent clipping */
            .slds-dropdown,
            .slds-dropdown_length-with-icon-5 {
                // max-height: 40vh !important;
                overflow-y: auto !important;
                overscroll-behavior: contain !important;
                max-width: 100% !important;
            }

            .slds-dropdown .slds-listbox,
            .slds-dropdown_length-with-icon-5 .slds-listbox {
                max-height: 100% !important;
                overflow-y: auto !important;
            }

            /* ================================================
               STICKY HEADER CONTAINER
               ================================================ */
            
            .sticky-container {
                flex: 0 0 auto !important;
                position: sticky !important;
                top: 0 !important;
                z-index: 500 !important;
                background: #fff !important;
                border-bottom: 1px solid #d8dde6 !important;
                width: 100% !important;
            }
           


            /* ================================================
               MAIN SCROLLABLE CONTAINER
               ================================================ */
            
            .main-container {
                flex: 1 1 auto !important;
                overflow-y: auto !important;
                overflow-x: hidden !important;
                background-color: #ffffff;
                width: 100% !important;
                max-width: 100% !important;
                max-height: calc(95vh - 350px) !important;
                // padding-bottom: 50px !important;
            }
           
            /* ================================================
               TABLE LAYOUT
               ================================================ */
            
            

            .field {
            width: 320px !important;
            }

            .col-value-input {
                width: auto;
                padding-top: 0.25rem !important;
                padding-bottom: 0.25rem !important;
            }

            /* ================================================
               LABEL & ASTERISK CONTROL
               ================================================ */
            
            .slds-form-element__label {
                white-space: normal !important;
                word-wrap: break-word !important;
                display: block !important;
                margin-bottom: 0;
                font-size: 0.95rem;
            }

            /* Show labels in FIELD column (left) */
            td:first-child label.slds-form-element__label,
            td:first-child .slds-form-element__label {
                display: inline-block !important;
                visibility: visible !important;
                height: auto !important;
                color: initial !important;
            }

            td:first-child label.slds-form-element__label abbr.slds-required {
                display: inline !important;
                visibility: visible !important;
                color: #ea001e !important;
            }
           
           

            /* Hide labels and asterisk in VALUE column input fields (but NOT in dropdowns) */
td.col-value-input > * > .slds-form-element__label,
td.col-value-input > lightning-input .slds-form-element__label,
td.col-value-input > lightning-textarea .slds-form-element__label,
td.col-value-input > lightning-combobox .slds-form-element__label,
td.col-value-input > lightning-record-picker .slds-form-element__label,
td.col-value-input > .multi-select-wrapper > .slds-combobox_container > .slds-combobox > .slds-combobox__form-element > .slds-form-element__label,
td.col-value-input .slds-required:not(.slds-dropdown .slds-required),
td.col-value-input abbr.slds-required:not(.slds-dropdown abbr.slds-required) {
    display: none !important;
    visibility: hidden !important;
    height: 0 !important;
            }

/* But keep labels visible in file upload cell */
td.file-upload-cell .slds-form-element__label {
    display: block !important;
    visibility: visible !important;
    height: auto !important;
}

/* Explicitly show labels and asterisks INSIDE dropdowns */
.slds-dropdown .slds-form-element__label,
.slds-dropdown .slds-required,
.slds-dropdown abbr.slds-required,
.slds-listbox .slds-form-element__label,
.slds-listbox .slds-required,
.slds-listbox abbr.slds-required {
    display: inline-block !important;
    visibility: visible !important;
    height: auto !important;
}

.slds-m-top_xx-small, .slds-m-top--xx-small{
display: none !important;
}

            /* ================================================
               INPUT STYLING
               ================================================ */
            
            .custom-table lightning-input,
            .custom-table lightning-combobox,
            .custom-table lightning-textarea,
            .custom-table lightning-record-picker {
                --slds-c-input-spacing-vertical-start: 0.25rem;
                --slds-c-input-spacing-vertical-end: 0.25rem;
                margin-bottom: 0 !important;
            }

            .custom-table .slds-form-element {
                margin-bottom: 0 !important;
            }

           
            

            .slds-form-element__help {
                display: none !important;
            }

            .uploaded-files {
                margin-top: 0.75rem;
            }

            .file-item {
                display: flex;
                align-items: center;
                margin-top: -1rem;
                justify-content: space-between;
                padding: 0.6rem 1rem;
                border: 1px solid #d8dde6;
                border-radius: 4px;
                margin-bottom: 0.5rem;
                background-color: #f8f9fa;
            }

            /* ================================================
               MULTI-SELECT DROPDOWN
               ================================================ */
            
                lightning-combobox_container,
                .slds-combobox_container {
                    position: relative !important;
                    width: 100%;
                }

                // .slds-dropdown {
                //     position: absolute !important;
                //     top: calc(100% + 4px) !important;
                //     left: 0 !important;
                //     right: auto !important;
                //     transform: none !important;
                //     width: 100% !important;
                //     max-width: 500px !important;
                //     min-width: 220px !important;
                //     z-index: 10000 !important;
                //     background: white !important;
                //     border: 1px solid #d8dde6 !important;
                //     border-radius: 4px !important;
                //     box-shadow: 0 4px 12px rgba(0,0,0,0.18) !important;
                //     max-height: 320px !important;
                //     overflow-y: auto !important;
                // }

                .slds-dropdown_length-with-icon-5 {
                    width: 100% !important;
                    left: 0 !important;
                    transform: none !important;
                }

                .slds-listbox-item {
                    padding: 0.5rem 1rem !important;
                    display: flex !important;
                    align-items: center !important;
                }

            .slds-listbox-item lightning-input {
                flex: 1;
            }

                .slds-input[readonly] {
                            cursor: pointer;
                            padding-right: 2.5rem;
                        }

            /* ================================================
               FIXED FOOTER
               ================================================ */
            
            .slds-modal__footer {
                flex: 0 0 auto !important;
                position: sticky !important;
                bottom: 0 !important;
                z-index: 500 !important;
                background: #fff !important;
                border-top: 1px solid #d8dde6 !important;
                padding: 1rem 2rem !important;
            }

            /* ================================================
               CONFIRMATION MODAL
               ================================================ */
            
            .ipq-confirmation-modal .slds-modal__content {
                display: flex !important;
                flex-direction: column !important;
                height: auto !important;
                max-height: 90vh !important;
                overflow: hidden !important;
            }

            .ipq-confirmation-modal .slds-modal__container {
                max-width: 40rem !important;
                height: auto !important;
            }

     

            // Add this to your style.textContent in renderedCallback, inside the existing style tag:

/* ================================================
   ERROR STATE STYLING
   ================================================ */

.slds-has-error .slds-input,
.slds-has-error .slds-textarea,
.slds-has-error .slds-combobox__input {
    border-color: #ea001e !important;
    box-shadow: 0 0 3px #ea001e !important;
}

.custom-table tr.slds-has-error td:first-child {
    border-left: 3px solid #ea001e !important;
}

.slds-form-element__help {
    color: #ea001e !important;
    font-size: 0.875rem !important;
    margin-top: 0.25rem !important;
                }


.ipq-confirmation-modal .slds-modal__container {
display: flex !important;
   height: stretch !important;
}


            `;

            document.head.appendChild(style);
            this.isLoaded = true;
        }
    }

    addOutsideClickListener() {
        this.handleOutsideClickBound = this.handleOutsideClick.bind(this);
        setTimeout(() => {
            window.addEventListener('click', this.handleOutsideClickBound);
        }, 0);
    }

    removeOutsideClickListener() {
        if (this.handleOutsideClickBound) {
            window.removeEventListener('click', this.handleOutsideClickBound);
            this.handleOutsideClickBound = null;
        }
    }

    handleOutsideClick(event) {
        if (!this.openDropdownField) return;

        this.fields = this.fields.map(f =>
            f.apiName === this.openDropdownField ? { ...f, dropdownHidden: true } : f
        );
        this.openDropdownField = null;
        this.removeOutsideClickListener();
    }

    disconnectedCallback() {
        this.removeOutsideClickListener();
        console.log('disconnectedCallback');
    }
}